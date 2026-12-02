// Hardware validation test firmware for the Pico Link custom board.
// A menu on the USB serial port. See ../README.md.

#include <stdio.h>

#include "hardware/gpio.h"
#include "hardware/sync.h"
#include "pico/stdlib.h"
#include "tusb.h"

#include "board_pins.h"
#include "console.h"
#include "recovery.h"
#include "tests.h"

static void print_menu(void) {
    printf("\n=== Pico Link hardware test (%s) ===\n",
           PICO_NO_FLASH ? "running from RAM" : "running from flash");
    recovery_print_reset_cause();
    if (!recovery_watchdog_armed()) {
        printf("WARNING: watchdog fallback is NOT armed.\n");
    }
    printf(
        "  i  chip, clocks, reset cause     f  flash\n"
        "  p  PSRAM (full 8 MB)             a  USB-C CC voltages, temperature\n"
        "  d  display and backlight         k  buttons and encoder, live\n"
        "  s  BOOTSEL button SW101, live\n"
        "  e  ESP32 normal boot log         E  ESP32 download mode + sync\n"
        "  h  ESP32 HCI_Reset check         u  ESP32 USB-UART bridge\n"
        "  U  bridge, ESP32 already in download mode\n"
        "  n  Bluetooth scan for nearby devices (radio + antenna)\n"
        "  W  self-test: hang -> bootloader X  self-test: hard fault -> bootloader\n"
        "  r  reboot this firmware          B  USB bootloader (any time)\n"
        "  ?  this menu\n> ");
    stdio_flush();
}

static void watchdog_self_test(void) {
    if (!console_confirm("Hang with interrupts off? The board should reappear as the "
                         "RP2350 drive within about 8 s.")) {
        return;
    }
    recovery_set_activity(ACT_WATCHDOG_TEST);
    printf("Hanging now.\n");
    stdio_flush();
    sleep_ms(200);
    (void)save_and_disable_interrupts();
    while (true) tight_loop_contents();
}

static void fault_self_test(void) {
    if (!console_confirm("Execute an undefined instruction? The board should reappear as "
                         "the RP2350 drive at once.")) {
        return;
    }
    recovery_set_activity(ACT_FAULT_TEST);
    printf("Faulting now.\n");
    stdio_flush();
    sleep_ms(200);
    __asm volatile("udf #0");
}

static void run_command(int c) {
    switch (c) {
        case 'i': recovery_set_activity(ACT_SYSINFO); test_system_info(); break;
        case 'f': recovery_set_activity(ACT_FLASH); test_flash(); break;
        case 'p': recovery_set_activity(ACT_PSRAM); test_psram(); break;
        case 'a': recovery_set_activity(ACT_ADC); test_adc(); break;
        case 'd': recovery_set_activity(ACT_DISPLAY); test_display(); break;
        case 'k': recovery_set_activity(ACT_INPUT); test_inputs(); break;
        case 's': recovery_set_activity(ACT_BOOTSEL_BUTTON); test_bootsel_button(); break;
        case 'e': recovery_set_activity(ACT_ESP_BOOT); test_esp32_boot(false); break;
        case 'E': recovery_set_activity(ACT_ESP_BOOT); test_esp32_boot(true); break;
        case 'h': recovery_set_activity(ACT_HCI); test_esp32_hci(); break;
        case 'n': recovery_set_activity(ACT_BT_SCAN); test_bt_scan(); break;
        case 'u': recovery_set_activity(ACT_BRIDGE); test_esp32_bridge(false); break;
        case 'U': recovery_set_activity(ACT_BRIDGE); test_esp32_bridge(true); break;
        case 'W': watchdog_self_test(); break;
        case 'X': fault_self_test(); break;
        case 'r':
            printf("Rebooting.\n");
            stdio_flush();
            sleep_ms(100);
            recovery_reboot_app();
        case '?': break;
        default: return;
    }
    recovery_set_activity(ACT_IDLE);
    console_drain();
    if (c == '?') {
        print_menu();
    } else {
        printf("(? for the menu)\n> ");
        stdio_flush();
    }
}

int main(void) {
    // The watchdog is already armed (recovery.c). Bring up USB before any
    // board peripheral so a hang in a driver still leaves the reset interface.
    recovery_init();
    stdio_usb_init();
    recovery_set_activity(ACT_IDLE);

    // Safe states: backlight off, ESP32 straps released.
    gpio_init(PIN_LCD_BACKLIGHT);
    gpio_put(PIN_LCD_BACKLIGHT, 0);
    gpio_set_dir(PIN_LCD_BACKLIGHT, GPIO_OUT);
    esp32_init_pins();

    bool terminal_open = false;
    while (true) {
        // Print the banner when a terminal opens the port (DTR rises).
        bool dtr = tud_cdc_connected();
        if (dtr && !terminal_open) {
            console_sleep_ms(200);
            print_menu();
        }
        terminal_open = dtr;

        int c = console_getkey(20);
        if (c >= 0) run_command(c);
    }
}
