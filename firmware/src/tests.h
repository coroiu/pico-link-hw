// Entry points of the individual hardware tests.
#ifndef TESTS_H
#define TESTS_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// test_system.c
void test_system_info(void);
void test_adc(void);
void test_bootsel_button(void);

// test_memory.c
void test_flash(void);
void test_psram(void);

// test_display.c
void test_display(void);

// test_input.c
void test_inputs(void);

// test_esp32.c
void esp32_init_pins(void);
void test_esp32_boot(bool download_mode);
void test_esp32_hci(void);
void test_esp32_bridge(bool start_in_download_mode);
// Resets the ESP32 and opens its HCI UART. Returns true if the boot log shows
// Espressif's controller example. Always pair with esp32_hci_close().
bool esp32_hci_open(void);
void esp32_hci_close(void);

// test_bt_scan.c
void test_bt_scan(void);

#endif
