// Bluetooth scan through the ESP32's HCI UART controller firmware: a classic
// inquiry, then an LE active scan. Anything heard shows the radio receives; an
// inquiry reply or LE scan response also shows it transmits. Signal strength is
// only meaningful as a comparison (same spot, antenna on and off).
// Every wait is bounded.

#include <stdio.h>
#include <string.h>

#include "hardware/uart.h"
#include "pico/stdlib.h"

#include "board_pins.h"
#include "console.h"
#include "recovery.h"
#include "tests.h"

#define HCI_UART uart1

#define OP_RESET 0x0c03
#define OP_SET_EVENT_MASK 0x0c01
#define OP_WRITE_INQUIRY_MODE 0x0c45
#define OP_READ_BD_ADDR 0x1009
#define OP_INQUIRY 0x0401
#define OP_LE_SET_SCAN_PARAMS 0x200b
#define OP_LE_SET_SCAN_ENABLE 0x200c

#define EVT_INQUIRY_COMPLETE 0x01
#define EVT_INQUIRY_RESULT 0x02
#define EVT_COMMAND_COMPLETE 0x0e
#define EVT_COMMAND_STATUS 0x0f
#define EVT_INQUIRY_RESULT_RSSI 0x22
#define EVT_EXTENDED_INQUIRY_RESULT 0x2f
#define EVT_LE_META 0x3e

#define INQUIRY_UNITS 8 // x 1.28 s
#define LE_SCAN_MS 6000
#define NO_RSSI (-128)
#define MAX_DEVICES 48

typedef struct {
    uint8_t addr[6]; // little endian, as on the wire
    bool le;
    int rssi; // strongest seen
    char name[32];
} device_t;

static device_t devices[MAX_DEVICES];
static int device_count, devices_dropped, scan_responses;

static uint8_t event[2 + 255]; // code, length, parameters

// ---------------------------------------------------------------------------
// H4 transport

static int read_byte(absolute_time_t until) {
    while (!uart_is_readable(HCI_UART)) {
        recovery_poll();
        if (time_reached(until)) return -1;
    }
    return (uint8_t)uart_getc(HCI_UART);
}

// Reads one event into event[]. Bytes before an event indicator are skipped.
static bool read_event(uint32_t timeout_ms) {
    absolute_time_t until = make_timeout_time_ms(timeout_ms);
    int b;
    do {
        recovery_poll();
        b = read_byte(until);
        if (b < 0) return false;
    } while (b != 0x04 && !time_reached(until));
    if (b != 0x04) return false;
    // The rest of a started packet gets its own deadline.
    until = make_timeout_time_ms(100);
    for (int i = 0; i < 2; i++) {
        if ((b = read_byte(until)) < 0) return false;
        event[i] = (uint8_t)b;
    }
    for (int i = 0; i < event[1]; i++) {
        if ((b = read_byte(until)) < 0) return false;
        event[2 + i] = (uint8_t)b;
    }
    return true;
}

static bool send_command(uint16_t opcode, const uint8_t *params, uint8_t len) {
    uint8_t packet[4 + 32];
    if (len > sizeof(packet) - 4) return false;
    packet[0] = 0x01;
    packet[1] = (uint8_t)opcode;
    packet[2] = (uint8_t)(opcode >> 8);
    packet[3] = len;
    if (len) memcpy(packet + 4, params, len);
    absolute_time_t until = make_timeout_time_ms(500);
    for (int i = 0; i < 4 + len; i++) {
        while (!uart_is_writable(HCI_UART)) { // CTS may hold us off
            recovery_poll();
            if (time_reached(until)) return false;
        }
        uart_get_hw(HCI_UART)->dr = packet[i];
    }
    return true;
}

// Sends a command and waits for its Command Complete or Command Status.
// On success event[] holds that event.
static bool command(uint16_t opcode, const uint8_t *params, uint8_t len) {
    if (send_command(opcode, params, len)) {
        absolute_time_t until = make_timeout_time_ms(1000);
        while (!time_reached(until)) {
            if (!read_event(200)) continue;
            const uint8_t *p = event + 2;
            if (event[0] == EVT_COMMAND_COMPLETE && event[1] >= 4 &&
                (p[1] | p[2] << 8) == opcode) {
                if (p[3] == 0) return true;
                printf("Command 0x%04x failed, status 0x%02x\n", opcode, p[3]);
                return false;
            }
            if (event[0] == EVT_COMMAND_STATUS && event[1] >= 4 && (p[2] | p[3] << 8) == opcode) {
                if (p[0] == 0) return true;
                printf("Command 0x%04x failed, status 0x%02x\n", opcode, p[0]);
                return false;
            }
        }
    }
    printf("Command 0x%04x: no answer\n", opcode);
    return false;
}

// ---------------------------------------------------------------------------
// Results

static void print_device(const device_t *d) {
    printf("  %-3s %02X:%02X:%02X:%02X:%02X:%02X ", d->le ? "LE" : "BR", d->addr[5], d->addr[4],
           d->addr[3], d->addr[2], d->addr[1], d->addr[0]);
    if (d->rssi == NO_RSSI) {
        printf("    ? dBm");
    } else {
        printf("%5d dBm", d->rssi);
    }
    printf("  %s\n", d->name);
}

// AD structures: length, type, data. Types 8 and 9 are the local name.
static void parse_name(device_t *d, const uint8_t *data, size_t len) {
    for (size_t i = 0; i + 1 < len && data[i] != 0; i += (size_t)data[i] + 1) {
        size_t field = data[i];
        if (i + 1 + field > len) break;
        if (data[i + 1] != 0x08 && data[i + 1] != 0x09) continue;
        size_t n = field - 1;
        if (n >= sizeof(d->name)) n = sizeof(d->name) - 1;
        // Names come from strangers: keep terminal escapes out. UTF-8 becomes '?'.
        for (size_t k = 0; k < n; k++) {
            uint8_t c = data[i + 2 + k];
            d->name[k] = (c >= 0x20 && c < 0x7f) ? (char)c : '?';
        }
        d->name[n] = '\0';
    }
}

static void found(const uint8_t *addr, bool le, int rssi, const uint8_t *ad, size_t ad_len) {
    if (rssi == 127) rssi = NO_RSSI; // "not available"
    device_t *d = NULL;
    for (int i = 0; i < device_count; i++) {
        if (devices[i].le == le && memcmp(devices[i].addr, addr, 6) == 0) d = &devices[i];
    }
    if (!d) {
        if (device_count == MAX_DEVICES) {
            devices_dropped++;
            return;
        }
        d = &devices[device_count++];
        memcpy(d->addr, addr, 6);
        d->le = le;
        d->rssi = NO_RSSI;
        d->name[0] = '\0';
    }
    if (rssi > d->rssi) d->rssi = rssi;
    if (ad) parse_name(d, ad, ad_len);
}

// Handles one classic inquiry result event. Multi-response events are laid out
// field by field (all addresses first, and so on).
static void handle_inquiry_event(void) {
    const uint8_t *p = event + 2;
    unsigned len = event[1], n = len ? p[0] : 0;
    if (event[0] == EVT_EXTENDED_INQUIRY_RESULT && len >= 15) {
        found(p + 1, false, (int8_t)p[14], p + 15, len - 15);
    } else if (event[0] == EVT_INQUIRY_RESULT_RSSI && len >= 1 + 14 * n) {
        for (unsigned i = 0; i < n; i++) {
            found(p + 1 + 6 * i, false, (int8_t)p[1 + 13 * n + i], NULL, 0);
        }
    } else if (event[0] == EVT_INQUIRY_RESULT && len >= 1 + 14 * n) {
        for (unsigned i = 0; i < n; i++) found(p + 1 + 6 * i, false, NO_RSSI, NULL, 0);
    }
}

// LE Advertising Report: reports follow one another, each with its own RSSI.
static void handle_le_event(void) {
    const uint8_t *p = event + 2;
    size_t len = event[1];
    if (event[0] != EVT_LE_META || len < 2 || p[0] != 0x02) return;
    size_t at = 2;
    for (unsigned i = 0; i < p[1]; i++) {
        if (at + 9 > len) break;
        size_t data_len = p[at + 8];
        if (at + 9 + data_len + 1 > len) break;
        if (p[at] == 0x04) scan_responses++;
        found(p + at + 2, true, (int8_t)p[at + 9 + data_len], p + at + 9, data_len);
        at += 10 + data_len;
    }
}

// ---------------------------------------------------------------------------

static bool classic_inquiry(void) {
    // General inquiry access code 0x9E8B33, no limit on the number of replies.
    const uint8_t params[] = {0x33, 0x8b, 0x9e, INQUIRY_UNITS, 0x00};
    if (!command(OP_INQUIRY, params, sizeof(params))) return false;
    printf("Classic inquiry, about 10 s ('q' skips)...\n");
    absolute_time_t until = make_timeout_time_ms(INQUIRY_UNITS * 1280 + 3000);
    while (!time_reached(until)) {
        if (console_getkey(0) == 'q') return true; // closing resets the ESP32
        if (!read_event(50)) continue;
        if (event[0] == EVT_INQUIRY_COMPLETE) return true;
        handle_inquiry_event();
    }
    printf("No Inquiry Complete event.\n");
    return false;
}

static bool le_scan(void) {
    // Active scan, continuous (interval = window = 60 ms), public own address.
    const uint8_t params[] = {0x01, 0x60, 0x00, 0x60, 0x00, 0x00, 0x00};
    const uint8_t on[] = {0x01, 0x00}, off[] = {0x00, 0x00};
    if (!command(OP_LE_SET_SCAN_PARAMS, params, sizeof(params)) ||
        !command(OP_LE_SET_SCAN_ENABLE, on, sizeof(on))) {
        return false;
    }
    printf("LE scan, %d s ('q' skips)...\n", LE_SCAN_MS / 1000);
    absolute_time_t until = make_timeout_time_ms(LE_SCAN_MS);
    while (!time_reached(until)) {
        if (console_getkey(0) == 'q') break;
        if (read_event(50)) handle_le_event();
    }
    return command(OP_LE_SET_SCAN_ENABLE, off, sizeof(off));
}

static bool configure(void) {
    // Adds Extended Inquiry Result and LE Meta to the default event mask.
    const uint8_t mask[] = {0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x3f};
    const uint8_t mode = 0x02; // extended results, with RSSI
    if (!command(OP_RESET, NULL, 0) || !command(OP_SET_EVENT_MASK, mask, sizeof(mask)) ||
        !command(OP_READ_BD_ADDR, NULL, 0)) {
        return false;
    }
    if (event[1] >= 10) {
        const uint8_t *a = event + 6;
        printf("Our address:    %02X:%02X:%02X:%02X:%02X:%02X\n", a[5], a[4], a[3], a[2], a[1], a[0]);
    }
    return command(OP_WRITE_INQUIRY_MODE, &mode, 1);
}

void test_bt_scan(void) {
    printf("\n-- Bluetooth scan (needs the HCI controller firmware and the antenna) --\n"
           "Put headphones in pairing mode to see them in the classic inquiry.\n"
           "Resetting the ESP32 and waiting for it to boot.\n");
    device_count = devices_dropped = scan_responses = 0;
    if (!esp32_hci_open()) {
        printf("Note: no CONTROLLER_UART_HCI line in the boot log.\n");
    }

    bool ran = configure();
    bool classic_ok = ran && classic_inquiry();
    bool le_ok = ran && le_scan();
    esp32_hci_close();

    int classic = 0, best = NO_RSSI;
    for (int i = 0; i < device_count; i++) {
        recovery_poll();
        print_device(&devices[i]);
        if (!devices[i].le) classic++;
        if (devices[i].rssi > best) best = devices[i].rssi;
    }
    printf("%d classic and %d LE devices, %d LE scan responses", classic, device_count - classic,
           scan_responses);
    if (best != NO_RSSI) printf(", strongest %d dBm", best);
    if (devices_dropped) printf(" (%d more reports not listed)", devices_dropped);
    printf(".\n");

    if (!classic_ok || !le_ok) {
        console_verdict(false, "the controller did not complete the scan (run 'h' first)");
    } else if (device_count == 0) {
        console_verdict(false, "nothing heard: check the antenna plug, put a device in pairing "
                               "mode nearby and retry");
    } else {
        console_verdict(true, "radio receives");
        console_verdict(classic > 0 || scan_responses > 0,
                        "radio transmits (a device answered our inquiry or scan request)");
    }
}
