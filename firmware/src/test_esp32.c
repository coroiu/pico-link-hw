// ESP32-WROOM-32UE (U201): reset and boot straps, boot log, download mode,
// a USB-to-UART bridge for esptool, an HCI_Reset check and the HCI session
// used by the Bluetooth scan. Nothing in this file needs the antenna. Every wait is bounded, so an absent or dead module only
// produces a FAIL.

#include <stdio.h>
#include <string.h>

#include "hardware/gpio.h"
#include "hardware/irq.h"
#include "hardware/uart.h"
#include "pico/stdlib.h"
#include "tusb.h"

#include "board_pins.h"
#include "console.h"
#include "recovery.h"
#include "tests.h"

#define FLASH_UART uart0
#define HCI_UART uart1
#define ROM_BAUD 115200u
#define HCI_BAUD 921600u // default of ESP-IDF's controller_hci_uart_esp32
#define BAUD_EXIT_BRIDGE 300u

// ---------------------------------------------------------------------------
// Straps. Open drain: drive low, or release and let the board pull up.

static void strap_set(uint pin, bool assert_low) {
    gpio_set_dir(pin, assert_low ? GPIO_OUT : GPIO_IN);
}

void esp32_init_pins(void) {
    const uint straps[] = {PIN_ESP_EN, PIN_ESP_BOOT0};
    for (int i = 0; i < 2; i++) {
        gpio_init(straps[i]); // input
        gpio_put(straps[i], 0);
        gpio_disable_pulls(straps[i]);
    }
}

// ---------------------------------------------------------------------------
// uart0 receive ring, filled by interrupt.

#define RING_SIZE 16384u // power of two
static uint8_t ring[RING_SIZE];
static volatile uint32_t ring_head, ring_tail;
static volatile uint32_t ring_dropped, uart_overruns;

static void flash_uart_irq(void) {
    while (uart_is_readable(FLASH_UART)) {
        uint32_t data = uart_get_hw(FLASH_UART)->dr;
        if (data & UART_UARTDR_OE_BITS) uart_overruns++;
        if (ring_head - ring_tail < RING_SIZE) {
            ring[ring_head % RING_SIZE] = (uint8_t)data;
            ring_head++;
        } else {
            ring_dropped++;
        }
    }
}

static size_t ring_read(uint8_t *out, size_t max) {
    size_t n = 0;
    while (n < max && ring_tail != ring_head) {
        out[n++] = ring[ring_tail % RING_SIZE];
        ring_tail++;
    }
    return n;
}

static void flash_uart_start(uint32_t baud) {
    uart_init(FLASH_UART, baud);
    gpio_set_function(PIN_ESP_FLASH_TX, UART_FUNCSEL_NUM(FLASH_UART, PIN_ESP_FLASH_TX));
    gpio_set_function(PIN_ESP_FLASH_RX, UART_FUNCSEL_NUM(FLASH_UART, PIN_ESP_FLASH_RX));
    gpio_pull_up(PIN_ESP_FLASH_RX); // idle level if nothing drives the line
    ring_head = ring_tail = 0;
    ring_dropped = uart_overruns = 0;
    irq_set_exclusive_handler(UART0_IRQ, flash_uart_irq);
    irq_set_enabled(UART0_IRQ, true);
    uart_set_irq_enables(FLASH_UART, true, false);
}

static void flash_uart_stop(void) {
    uart_set_irq_enables(FLASH_UART, false, false);
    irq_set_enabled(UART0_IRQ, false);
    irq_remove_handler(UART0_IRQ, flash_uart_irq);
    uart_deinit(FLASH_UART);
    gpio_init(PIN_ESP_FLASH_TX);
    gpio_pull_up(PIN_ESP_FLASH_TX);
    gpio_init(PIN_ESP_FLASH_RX);
}

// Resets the ESP32 with BOOT0 low (download mode) or released (normal boot).
// Input received before EN is released is discarded.
static void esp32_reset(bool download_mode) {
    strap_set(PIN_ESP_BOOT0, download_mode);
    strap_set(PIN_ESP_EN, true);
    console_sleep_ms(100);
    ring_tail = ring_head;
    strap_set(PIN_ESP_EN, false);
}

// ---------------------------------------------------------------------------
// Boot log and download mode

static char capture[4096];

static size_t capture_for(uint32_t ms) {
    size_t len = 0;
    absolute_time_t until = make_timeout_time_ms(ms);
    while (!time_reached(until)) {
        recovery_poll();
        len += ring_read((uint8_t *)capture + len, sizeof(capture) - 1 - len);
        sleep_ms(1);
    }
    capture[len] = '\0';
    return len;
}

// The capture may contain zero bytes, which would cut strstr() short.
static bool capture_has(size_t len, const char *needle) {
    size_t n = strlen(needle);
    for (size_t i = 0; i + n <= len; i++) {
        if (memcmp(capture + i, needle, n) == 0) return true;
    }
    return false;
}

static void capture_print(size_t len) {
    printf("---- ESP32 UART0, %u bytes%s ----\n", (unsigned)len,
           len >= sizeof(capture) - 1 ? " (truncated)" : "");
    for (size_t i = 0; i < len; i++) {
        unsigned char ch = (unsigned char)capture[i];
        if (ch == '\n' || ch == '\t' || (ch >= 0x20 && ch < 0x7f)) {
            putchar(ch);
        } else if (ch != '\r') {
            printf("\\x%02x", ch);
        }
        if ((i & 255) == 255) recovery_poll();
    }
    printf("\n---- end ----\n");
}

static void check_straps_released(void) {
    bool en = gpio_get(PIN_ESP_EN);
    bool boot0 = gpio_get(PIN_ESP_BOOT0);
    printf("Released lines read: EN %s, BOOT0 %s\n", en ? "high" : "LOW", boot0 ? "high" : "LOW");
    console_verdict(en && boot0, "EN (TP205) and BOOT0 (TP206) are pulled high when released");
}

// The ROM loader's SYNC command, SLIP framed. A reply proves that bytes also
// travel from the RP2350 to the ESP32.
static bool rom_sync(void) {
    uint8_t packet[46];
    size_t n = 0;
    const uint8_t header[] = {0xc0, 0x00, 0x08, 0x24, 0x00, 0x00, 0x00, 0x00, 0x00,
                              0x07, 0x07, 0x12, 0x20};
    memcpy(packet, header, sizeof(header));
    n = sizeof(header);
    memset(packet + n, 0x55, 32);
    n += 32;
    packet[n++] = 0xc0;

    for (int attempt = 0; attempt < 8; attempt++) {
        ring_tail = ring_head;
        uart_write_blocking(FLASH_UART, packet, n); // no flow control: cannot stall
        size_t len = capture_for(150);
        if (capture_has(len, "\xc0\x01\x08")) {
            printf("SYNC answered on attempt %d\n", attempt + 1);
            return true;
        }
    }
    return false;
}

void test_esp32_boot(bool download_mode) {
    flash_uart_start(ROM_BAUD);
    if (!download_mode) {
        printf("\n-- ESP32 normal boot (BOOT0 released, EN pulsed) --\n");
        esp32_reset(false);
        size_t len = capture_for(2500);
        capture_print(len);
        check_straps_released();
        if (len == 0) {
            console_verdict(false, "nothing received: check U201 power, EN, and the UART0 RX path (TP203)");
        } else if (capture_has(len, "waiting for download")) {
            console_verdict(false, "entered download mode although BOOT0 was released");
        } else if (capture_has(len, "rst:0x")) {
            console_verdict(true, "ESP32 ROM boot log received");
            printf("What follows the ROM lines is whatever is in the module's flash.\n");
        } else {
            console_verdict(false, "bytes received but no ROM boot banner (noise or wrong baud rate)");
        }
    } else {
        printf("\n-- ESP32 download mode (BOOT0 held low, EN pulsed) --\n");
        esp32_reset(true);
        size_t len = capture_for(700);
        capture_print(len);
        console_verdict(capture_has(len, "waiting for download"),
                        "ROM reports 'waiting for download' (EN, BOOT0 and ESP32 -> RP2350 work)");
        console_verdict(rom_sync(), "ROM answers SYNC (RP2350 -> ESP32 works)");
        printf("Returning the ESP32 to normal boot.\n");
        esp32_reset(false);
        console_sleep_ms(100);
        check_straps_released();
    }
    flash_uart_stop();
}

// ---------------------------------------------------------------------------
// HCI_Reset

static const uint8_t HCI_RESET[] = {0x01, 0x03, 0x0c, 0x00};

// Returns true on a Command Complete event for HCI_Reset with status 0.
static bool hci_attempt(uint32_t baud, bool flow_control) {
    uart_init(HCI_UART, baud); // also empties the FIFOs
    uart_set_hw_flow(HCI_UART, flow_control, true);
    while (uart_is_readable(HCI_UART)) (void)uart_getc(HCI_UART);

    // Four bytes fit in the transmit FIFO, so this cannot block even if the
    // ESP32 never raises its flow control line.
    for (size_t i = 0; i < sizeof(HCI_RESET) && uart_is_writable(HCI_UART); i++) {
        uart_get_hw(HCI_UART)->dr = HCI_RESET[i];
    }

    uint8_t reply[32];
    size_t len = 0;
    absolute_time_t until = make_timeout_time_ms(500);
    while (!time_reached(until)) {
        recovery_poll();
        while (uart_is_readable(HCI_UART) && len < sizeof(reply)) reply[len++] = (uint8_t)uart_getc(HCI_UART);
        sleep_us(50);
    }
    bool sent = !(uart_get_hw(HCI_UART)->fr & UART_UARTFR_BUSY_BITS);

    printf("  %lu baud, flow control %s: %s, reply (%u):", (unsigned long)baud,
           flow_control ? "on" : "off",
           sent ? "command sent" : "command NOT sent (held off by CTS)", (unsigned)len);
    for (size_t i = 0; i < len; i++) printf(" %02x", reply[i]);
    printf("\n");
    uart_deinit(HCI_UART);

    // 04 0e 04 <num packets> 03 0c <status>
    for (size_t i = 0; i + 7 <= len; i++) {
        if (reply[i] == 0x04 && reply[i + 1] == 0x0e && reply[i + 2] == 0x04 &&
            reply[i + 4] == 0x03 && reply[i + 5] == 0x0c && reply[i + 6] == 0x00) {
            return true;
        }
    }
    return false;
}

void test_esp32_hci(void) {
    printf("\n-- ESP32 HCI_Reset (needs Espressif's HCI UART controller firmware) --\n");
    flash_uart_start(ROM_BAUD);
    const uint hci_pins[] = {PIN_ESP_HCI_TX, PIN_ESP_HCI_RX, PIN_ESP_HCI_CTS, PIN_ESP_HCI_RTS};
    // Function F2 on all four pins: TX, RX, CTS, RTS. (UART_FUNCSEL_NUM() only
    // covers TX/RX and would pick the alternate TX/RX function on GPIO6/7.)
    for (int i = 0; i < 4; i++) gpio_set_function(hci_pins[i], GPIO_FUNC_UART);
    gpio_pull_up(PIN_ESP_HCI_RX);
    gpio_pull_up(PIN_ESP_HCI_CTS); // undriven reads "not ready"

    printf("Resetting the ESP32 and waiting for it to boot.\n");
    esp32_reset(false);
    size_t log_len = capture_for(3000);
    bool rom_seen = capture_has(log_len, "rst:0x");
    bool example_seen = capture_has(log_len, "CONTROLLER_UART_HCI");
    capture_print(log_len);

    bool cts_ready = !gpio_get(PIN_ESP_HCI_CTS);
    printf("CTS from ESP32 (GPIO%d): %s\n", PIN_ESP_HCI_CTS,
           cts_ready ? "low (ready to receive)" : "high (not ready, or not driven)");

    const uint32_t bauds[] = {HCI_BAUD, ROM_BAUD};
    bool with_flow = false, without_flow = false;
    for (int i = 0; i < 2 && !with_flow; i++) with_flow = hci_attempt(bauds[i], true);
    for (int i = 0; i < 2 && !with_flow && !without_flow; i++) {
        // Diagnosis only: separates a flow control fault from silence.
        without_flow = hci_attempt(bauds[i], false);
    }

    if (with_flow) {
        console_verdict(true, "HCI_Reset round trip with hardware flow control");
    } else if (without_flow) {
        console_verdict(false, "controller answers only with flow control off: check GPIO6/7 and the "
                               "firmware's CTS/RTS pins (IO23/IO19)");
    } else if (!example_seen) {
        console_verdict(false, "HCI CONTROLLER FIRMWARE NOT DETECTED: no reply, and no "
                               "CONTROLLER_UART_HCI line in the boot log. Flash it (see "
                               "firmware/README.md).");
    } else {
        console_verdict(false, "the controller example boots but does not answer: check its UART "
                               "pins (TX5 RX18 CTS23 RTS19) and baud rate");
    }
    if (!rom_seen) {
        printf("No ROM boot log on UART0 either: run 'e' first.\n");
    }

    for (int i = 0; i < 4; i++) gpio_init(hci_pins[i]);
    flash_uart_stop();
}

// ---------------------------------------------------------------------------
// HCI session for other tests (test_bt_scan.c)

bool esp32_hci_open(void) {
    flash_uart_start(ROM_BAUD);
    const uint hci_pins[] = {PIN_ESP_HCI_TX, PIN_ESP_HCI_RX, PIN_ESP_HCI_CTS, PIN_ESP_HCI_RTS};
    for (int i = 0; i < 4; i++) gpio_set_function(hci_pins[i], GPIO_FUNC_UART);
    gpio_pull_up(PIN_ESP_HCI_RX);
    gpio_pull_up(PIN_ESP_HCI_CTS);

    esp32_reset(false);
    size_t log_len = capture_for(3000);
    bool example_seen = capture_has(log_len, "CONTROLLER_UART_HCI");

    uart_init(HCI_UART, HCI_BAUD);
    uart_set_hw_flow(HCI_UART, true, true);
    while (uart_is_readable(HCI_UART)) (void)uart_getc(HCI_UART);
    return example_seen;
}

void esp32_hci_close(void) {
    uart_deinit(HCI_UART);
    const uint hci_pins[] = {PIN_ESP_HCI_TX, PIN_ESP_HCI_RX, PIN_ESP_HCI_CTS, PIN_ESP_HCI_RTS};
    for (int i = 0; i < 4; i++) gpio_init(hci_pins[i]);
    flash_uart_stop();
    // Reset so the radio does not carry on scanning.
    esp32_reset(false);
}

// ---------------------------------------------------------------------------
// USB <-> UART0 bridge, with esptool's DTR/RTS auto reset.

static volatile bool bridge_active;

// TinyUSB callback, called when the host changes DTR/RTS. Same truth table as
// the usual two-transistor circuit: RTS alone holds EN low, DTR alone holds
// BOOT0 low, both or neither release both.
void tud_cdc_line_state_cb(uint8_t itf, bool dtr, bool rts) {
    (void)itf;
    if (!bridge_active) return;
    strap_set(PIN_ESP_BOOT0, dtr && !rts);
    strap_set(PIN_ESP_EN, rts && !dtr);
}

static uint32_t host_baud(void) {
    cdc_line_coding_t coding;
    tud_cdc_get_line_coding(&coding);
    return coding.bit_rate;
}

static bool usable_baud(uint32_t baud) {
    return baud >= 4800 && baud <= 3000000;
}

void test_esp32_bridge(bool start_in_download_mode) {
    printf("\n-- ESP32 USB-UART bridge (uart0, 8N1, follows the host's baud rate) --\n"
           "DTR/RTS drive BOOT0/EN, so esptool and idf.py flash work with default reset.\n");
    if (start_in_download_mode) {
        printf("The ESP32 is put in download mode now; use esptool --before no_reset.\n");
    }
    printf("Close this terminal and start your tool on the same port.\n"
           "To leave the bridge: press the encoder knob, or open the port at 300 baud.\n"
           "While bridging, 'B' is passed to the ESP32; picotool reboot still works.\n");
    stdio_flush();

    gpio_init(PIN_ENC_SW);
    gpio_pull_up(PIN_ENC_SW);

    uint32_t baud = host_baud();
    if (!usable_baud(baud)) baud = ROM_BAUD;
    flash_uart_start(baud);
    if (start_in_download_mode) {
        esp32_reset(true);
        console_sleep_ms(200);
        strap_set(PIN_ESP_BOOT0, false); // sampled at reset, so release it
    }
    console_sleep_ms(300);
    console_drain(); // the rest of the menu keystroke
    bridge_active = true;

    uint32_t to_esp = 0, from_esp = 0;
    absolute_time_t knob_since = at_the_end_of_time;
    while (true) {
        recovery_poll();

        uint32_t wanted = host_baud();
        if (wanted == BAUD_EXIT_BRIDGE) break;
        if (wanted != baud && usable_baud(wanted)) {
            uart_tx_wait_blocking(FLASH_UART);
            uart_set_baudrate(FLASH_UART, wanted);
            baud = wanted;
        }

        char buf[128];
        int n = stdio_get_until(buf, sizeof(buf), get_absolute_time());
        if (n > 0) {
            uart_write_blocking(FLASH_UART, (const uint8_t *)buf, (size_t)n);
            to_esp += (uint32_t)n;
        }
        size_t m = ring_read((uint8_t *)buf, sizeof(buf));
        if (m) {
            stdio_put_string(buf, (int)m, false, false); // raw, no CR/LF translation
            from_esp += (uint32_t)m;
        }

        if (gpio_get(PIN_ENC_SW)) {
            knob_since = at_the_end_of_time;
        } else if (is_at_the_end_of_time(knob_since)) {
            knob_since = make_timeout_time_ms(50);
        } else if (time_reached(knob_since)) {
            break;
        }
    }

    bridge_active = false;
    flash_uart_stop();
    esp32_reset(false);

    // Wait for the knob to be released and for a terminal at a normal rate.
    absolute_time_t until = make_timeout_time_ms(15000);
    while ((!gpio_get(PIN_ENC_SW) || host_baud() == BAUD_EXIT_BRIDGE) && !time_reached(until)) {
        console_sleep_ms(10);
    }
    console_sleep_ms(200);
    console_drain();
    printf("\nBridge closed: %lu bytes to the ESP32, %lu from it, %lu dropped, %lu overruns.\n"
           "The ESP32 has been reset into normal boot.\n",
           (unsigned long)to_esp, (unsigned long)from_esp, (unsigned long)ring_dropped,
           (unsigned long)uart_overruns);
}
