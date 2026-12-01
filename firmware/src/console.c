#include "console.h"

#include <stdio.h>

#include "pico/stdlib.h"

#include "recovery.h"

int console_getkey(uint32_t timeout_ms) {
    absolute_time_t until = make_timeout_time_ms(timeout_ms);
    do {
        recovery_poll();
        int c = getchar_timeout_us(1000);
        if (c >= 0) {
            if (c == 'B') {
                printf("\nEntering the USB bootloader.\n");
                stdio_flush();
                sleep_ms(100);
                recovery_enter_bootsel();
            }
            return c;
        }
    } while (!time_reached(until));
    return -1;
}

void console_drain(void) {
    for (int i = 0; i < 2048; i++) {
        if (getchar_timeout_us(0) < 0) break;
    }
}

bool console_confirm(const char *question) {
    console_drain();
    printf("%s [y/N] ", question);
    stdio_flush();
    int c = console_getkey(30000);
    bool yes = (c == 'y' || c == 'Y');
    printf("%s\n", yes ? "yes" : "no");
    return yes;
}

void console_sleep_ms(uint32_t ms) {
    absolute_time_t until = make_timeout_time_ms(ms);
    while (!time_reached(until)) {
        recovery_poll();
        sleep_ms(1);
    }
    recovery_poll();
}

void console_verdict(bool pass, const char *what) {
    printf("[%s] %s\n", pass ? "PASS" : "FAIL", what);
}
