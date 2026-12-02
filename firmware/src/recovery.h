// Keeping a way back into the USB bootloader. SW101/SW102 are hard to reach
// on the first boards, so this must work without them. See recovery.c.
#ifndef RECOVERY_H
#define RECOVERY_H

#include <stdbool.h>

// What the firmware is doing, kept in a watchdog scratch register so that the
// next run can say where the previous one ended.
typedef enum {
    ACT_IDLE = 0,
    ACT_SYSINFO,
    ACT_FLASH,
    ACT_PSRAM,
    ACT_ADC,
    ACT_DISPLAY,
    ACT_INPUT,
    ACT_BOOTSEL_BUTTON,
    ACT_ESP_BOOT,
    ACT_HCI,
    ACT_BRIDGE,
    ACT_WATCHDOG_TEST,
    ACT_FAULT_TEST,
    ACT_BT_SCAN,
    ACT_COUNT
} activity_t;

// Starts the interrupt heartbeat. The watchdog itself is already armed by an
// init hook that runs before main().
void recovery_init(void);

// Call at least every few hundred milliseconds from any loop. Feeds the
// watchdog only while interrupts are being serviced, and enters the
// bootloader if no USB host has configured the device for too long.
void recovery_poll(void);

void recovery_set_activity(activity_t activity);

void __attribute__((noreturn)) recovery_enter_bootsel(void);
void __attribute__((noreturn)) recovery_reboot_app(void);

// Why the chip last reset, and how the previous run ended.
void recovery_print_reset_cause(void);

bool recovery_watchdog_armed(void);

#endif
