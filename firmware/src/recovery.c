// Recovery into the USB bootloader (BOOTSEL).
//
// Layers, earliest first:
//  1. An init hook that runs before the clocks, USB and any peripheral are
//     set up. It arms the watchdog so that a timeout makes the boot ROM
//     enter BOOTSEL (rom_reboot() with the BOOTSEL type and a delay), so no
//     code of ours has to run after the hang.
//  2. The same hook enters BOOTSEL if the encoder knob is held down.
//  3. The watchdog is fed only from recovery_poll(), i.e. from loops that are
//     making progress, and only while timer interrupts still arrive.
//  4. Hard fault and panic() go to BOOTSEL.
//  5. No USB host for USB_HOST_TIMEOUT_US goes to BOOTSEL.
//  6. picotool's reset interface and the 1200 baud touch (pico_stdio_usb).
//  7. The 'B' command in the serial menu.

#include "recovery.h"

#include <stdarg.h>
#include <stdio.h>

#include "pico.h"
#include "boot/picoboot_constants.h"
#include "hardware/gpio.h"
#include "hardware/structs/powman.h"
#include "hardware/structs/watchdog.h"
#include "hardware/sync.h"
#include "hardware/watchdog.h"
#include "pico/bootrom.h"
#include "pico/runtime_init.h"
#include "pico/stdlib.h"
#include "tusb.h"

#include "board_pins.h"

// Watchdog period. The 24-bit counter allows up to about 16.7 s.
#define WATCHDOG_MS 8000u
// Interrupts are considered dead if the 10 ms timer stops for this long.
#define HEARTBEAT_TIMEOUT_US (2u * 1000 * 1000)
// Long enough to click through a host's "allow accessory" prompt.
#define USB_HOST_TIMEOUT_US (60u * 1000 * 1000)

// scratch[4] value the boot ROM looks for (VECTORED_BOOT_MAGIC in the ROM
// sources; the SDK's watchdog_reboot() uses the same number).
#define ROM_VECTOR_MAGIC 0xb007c0d3u

// Breadcrumb in scratch[0]: 'PL', an event, an activity. scratch[1] holds the
// faulting PC. The boot ROM uses scratch[2..7] only. Scratch registers
// survive watchdog resets and are cleared by power-on and RUN resets.
#define CRUMB_MAGIC 0x504c0000u
#define CRUMB_MAGIC_MASK 0xffff0000u

enum { EVENT_NONE = 0, EVENT_HARDFAULT, EVENT_PANIC, EVENT_MENU_REBOOT };

static const char *const ACTIVITY_NAMES[ACT_COUNT] = {
    "idle menu",       "system info",    "flash test",   "PSRAM test",
    "ADC test",        "display test",   "input test",   "BOOTSEL button test",
    "ESP32 boot test", "ESP32 HCI test", "ESP32 bridge", "watchdog self-test",
    "hard fault self-test", "Bluetooth scan",
};

static struct {
    uint32_t chip_reset;
    uint32_t wd_reason;
    uint32_t crumb;
    uint32_t crumb_pc;
    int arm_rc;
} boot_info;

static activity_t current_activity = ACT_IDLE;
static volatile uint32_t heartbeat;
static repeating_timer_t heartbeat_timer;

static void set_crumb(uint32_t event, uint32_t pc) {
    watchdog_hw->scratch[0] = CRUMB_MAGIC | (event << 8) | (uint32_t)current_activity;
    watchdog_hw->scratch[1] = pc;
}

// Runs from the SDK's init array before the clocks are configured. Only the
// GPIO block and the boot ROM are usable here.
static void early_recovery_init(void) {
    // The SDK runs its per-core initialisers after all the others, whatever
    // their numbers say. Do the two this hook depends on now (both may run
    // twice): the ROM state reset, and the coprocessor enable without which
    // every GPIO call below faults.
    runtime_init_per_core_bootrom_reset();
    runtime_init_per_core_enable_coprocessors();
    __dsb();
    __isb();

    // PSRAM chip select high. The pad's reset pull-down fights the 100k R105,
    // so do not leave the pin floating any longer than necessary.
    gpio_init(PIN_PSRAM_CS);
    gpio_put(PIN_PSRAM_CS, 1);
    gpio_set_dir(PIN_PSRAM_CS, GPIO_OUT);

    // Capture the reset evidence before anything changes it.
    boot_info.wd_reason = watchdog_hw->reason;
    boot_info.chip_reset = powman_hw->chip_reset;
    boot_info.crumb = watchdog_hw->scratch[0];
    boot_info.crumb_pc = watchdog_hw->scratch[1];
    watchdog_hw->scratch[0] = 0;

    // Arm: if the watchdog is not fed, the ROM boots into BOOTSEL. Without the
    // NO_RETURN flag this call returns and the countdown runs on.
    boot_info.arm_rc = rom_reboot(REBOOT2_FLAG_REBOOT_TYPE_BOOTSEL, WATCHDOG_MS, 0, 0);

    // Encoder knob held at boot: go to BOOTSEL now. The pin must read low for
    // every sample, a few milliseconds in total.
    gpio_init(PIN_ENC_SW);
    gpio_pull_up(PIN_ENC_SW); // in case R309 is missing or open
    busy_wait_at_least_cycles(20000);
    bool held = true;
    for (int i = 0; i < 200 && held; i++) {
        held = !gpio_get(PIN_ENC_SW);
        busy_wait_at_least_cycles(200);
    }
    if (held) {
        rom_reset_usb_boot(0, 0);
    }
}
// After the peripheral resets (00100), before the clocks (00500).
PICO_RUNTIME_INIT_FUNC_HW(early_recovery_init, "00360");

bool recovery_watchdog_armed(void) {
    return boot_info.arm_rc >= 0 && watchdog_hw->scratch[4] == ROM_VECTOR_MAGIC &&
           (watchdog_hw->ctrl & WATCHDOG_CTRL_ENABLE_BITS);
}

static bool heartbeat_cb(repeating_timer_t *timer) {
    (void)timer;
    heartbeat++;
    return true;
}

void recovery_init(void) {
    // A failure here leaves the heartbeat static, so the watchdog is no longer
    // fed and the board ends up in BOOTSEL.
    add_repeating_timer_ms(-10, heartbeat_cb, NULL, &heartbeat_timer);
}

static void feed_watchdog(void) {
    uint32_t irq = save_and_disable_interrupts();
    // Feed only our own BOOTSEL countdown. A reboot requested over the USB
    // reset interface rewrites scratch[4] and sets a short delay, which must
    // not be extended.
    if (watchdog_hw->scratch[4] == ROM_VECTOR_MAGIC) {
        watchdog_hw->load = WATCHDOG_MS * 1000u;
    }
    restore_interrupts(irq);
}

void recovery_poll(void) {
    static uint32_t last_beat;
    static uint64_t last_beat_us;
    static uint64_t last_host_us; // 0 = boot
    uint64_t now = time_us_64();

    if (tud_mounted()) {
        last_host_us = now;
    } else if (now - last_host_us > USB_HOST_TIMEOUT_US) {
        recovery_enter_bootsel();
    }

    uint32_t beat = heartbeat;
    if (beat != last_beat) {
        last_beat = beat;
        last_beat_us = now;
    }
    if (now - last_beat_us < HEARTBEAT_TIMEOUT_US) {
        feed_watchdog();
    }
}

void recovery_set_activity(activity_t activity) {
    current_activity = activity;
    set_crumb(EVENT_NONE, 0);
}

void recovery_enter_bootsel(void) {
    watchdog_hw->scratch[0] = 0;
    rom_reset_usb_boot(0, 0);
    while (true) tight_loop_contents();
}

void recovery_reboot_app(void) {
    set_crumb(EVENT_MENU_REBOOT, 0);
    watchdog_reboot(0, 0, 10);
    while (true) tight_loop_contents();
}

static void __attribute__((noreturn)) __no_inline_not_in_flash_func(die_into_bootsel)(void) {
    rom_reboot(REBOOT2_FLAG_REBOOT_TYPE_BOOTSEL | REBOOT2_FLAG_NO_RETURN_ON_SUCCESS, 1, 0, 0);
    // If that returned or faults again, the armed watchdog finishes the job.
    while (true) tight_loop_contents();
}

static void __attribute__((used, noreturn)) __not_in_flash_func(hardfault_report)(const uint32_t *frame) {
    set_crumb(EVENT_HARDFAULT, frame[6]);
    die_into_bootsel();
}

// Replaces the SDK's weak handler. Other fault types escalate to this one.
void __attribute__((naked)) __not_in_flash_func(isr_hardfault)(void) {
    __asm volatile(
        "tst lr, #4\n"
        "ite eq\n"
        "mrseq r0, msp\n"
        "mrsne r0, psp\n"
        "ldr r1, =hardfault_report\n"
        "bx r1\n");
}

// panic() calls this (PICO_PANIC_FUNCTION).
void __attribute__((noreturn)) recovery_panic(const char *fmt, ...) {
    set_crumb(EVENT_PANIC, (uint32_t)__builtin_return_address(0));
    if (fmt) {
        va_list args;
        va_start(args, fmt);
        printf("\n*** PANIC: ");
        vprintf(fmt, args);
        printf("\nEntering the bootloader.\n");
        va_end(args);
        busy_wait_ms(200);
    }
    die_into_bootsel();
}

void recovery_print_reset_cause(void) {
    uint32_t cr = boot_info.chip_reset;
    uint32_t reason = boot_info.wd_reason;

    printf("Last reset: ");
    if (reason) {
        // Watchdog block reset: any software reboot, including the ones the
        // bootloader and picotool issue after flashing.
        printf("software / watchdog mechanism (menu reboot, picotool, or the bootloader)\n");
    } else if (cr & POWMAN_CHIP_RESET_HAD_RUN_LOW_BITS) {
        printf("RUN pin (SW102 RESET)\n");
    } else if (cr & POWMAN_CHIP_RESET_HAD_BOR_BITS) {
        printf("brown-out detector\n");
    } else if (cr & POWMAN_CHIP_RESET_HAD_POR_BITS) {
        printf("power-on\n");
    } else if (cr & (POWMAN_CHIP_RESET_HAD_DP_RESET_REQ_BITS | POWMAN_CHIP_RESET_HAD_RESCUE_BITS |
                     POWMAN_CHIP_RESET_HAD_HZD_SYS_RESET_REQ_BITS)) {
        printf("debugger\n");
    } else {
        printf("other (see raw value)\n");
    }
    printf("  raw: WATCHDOG_REASON=0x%08lx POWMAN_CHIP_RESET=0x%08lx\n",
           (unsigned long)reason, (unsigned long)cr);

    uint32_t crumb = boot_info.crumb;
    if (reason && (crumb & CRUMB_MAGIC_MASK) == CRUMB_MAGIC) {
        uint32_t activity = crumb & 0xff;
        uint32_t event = (crumb >> 8) & 0xff;
        const char *name = activity < ACT_COUNT ? ACTIVITY_NAMES[activity] : "?";
        if (event == EVENT_HARDFAULT) {
            printf("  previous run: HARD FAULT at PC 0x%08lx during %s\n",
                   (unsigned long)boot_info.crumb_pc, name);
        } else if (event == EVENT_PANIC) {
            printf("  previous run: PANIC (caller 0x%08lx) during %s\n",
                   (unsigned long)boot_info.crumb_pc, name);
        } else if (event == EVENT_MENU_REBOOT) {
            printf("  previous run: reboot requested from the menu\n");
        } else if (activity != ACT_IDLE) {
            printf("  previous run: ended during %s (watchdog fallback, or a reboot from the host)\n",
                   name);
        }
    }
}
