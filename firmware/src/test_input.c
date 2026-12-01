// Buttons SW305-SW308 and rotary encoder SW303, live.

#include <stdio.h>

#include "hardware/gpio.h"
#include "pico/stdlib.h"

#include "board_pins.h"
#include "console.h"
#include "tests.h"

#define SAMPLE_US 250
#define DEBOUNCE_SAMPLES 20 // 5 ms

enum { SW_A, SW_B, SW_X, SW_Y, SW_KNOB, SW_COUNT };
static const uint SWITCH_PINS[SW_COUNT] = {PIN_BTN_A, PIN_BTN_B, PIN_BTN_X, PIN_BTN_Y, PIN_ENC_SW};
static const char *const SWITCH_NAMES[SW_COUNT] = {"A", "B", "X", "Y", "knob"};

static volatile struct {
    bool down[SW_COUNT];
    uint32_t presses[SW_COUNT];
    int32_t steps;    // quadrature transitions, signed
    uint32_t invalid; // both channels changed between two samples
    uint32_t changes; // bumps on any change, to trigger a print
    uint8_t ab;
} in;
static uint8_t debounce[SW_COUNT];

static uint8_t read_ab(void) {
    return (uint8_t)(gpio_get(PIN_ENC_A) << 1 | gpio_get(PIN_ENC_B));
}

static bool sample(repeating_timer_t *timer) {
    (void)timer;
    static const int8_t TABLE[16] = {0, -1, 1, 0, 1, 0, 0, -1, -1, 0, 0, 1, 0, 1, -1, 0};
    uint8_t ab = read_ab();
    if (ab != in.ab) {
        if ((ab ^ in.ab) == 3) {
            in.invalid++;
        } else {
            in.steps += TABLE[in.ab << 2 | ab];
        }
        in.ab = ab;
        in.changes++;
    }
    for (int i = 0; i < SW_COUNT; i++) {
        bool down = !gpio_get(SWITCH_PINS[i]);
        if (down == in.down[i]) {
            debounce[i] = 0;
        } else if (++debounce[i] >= DEBOUNCE_SAMPLES) {
            debounce[i] = 0;
            in.down[i] = down;
            if (down) in.presses[i]++;
            in.changes++;
        }
    }
    return true;
}

static void print_state(void) {
    for (int i = 0; i < SW_COUNT; i++) {
        printf("%s:%c(%lu) ", SWITCH_NAMES[i], in.down[i] ? '#' : '.', (unsigned long)in.presses[i]);
    }
    printf("| enc A=%d B=%d steps %ld detents %ld invalid %lu\n", in.ab >> 1, in.ab & 1,
           (long)in.steps, (long)(in.steps / 2), (unsigned long)in.invalid);
}

void test_inputs(void) {
    // External pull-ups only (R303-R309), so a missing resistor shows up as an
    // unstable input rather than being hidden by an internal pull.
    for (uint pin = PIN_ENC_A; pin <= PIN_ENC_SW; pin++) {
        gpio_init(pin);
        gpio_disable_pulls(pin);
    }
    sleep_ms(5);

    printf("\n-- Buttons and encoder --\n"
           "'#' = pressed, '.' = released, (n) = press count. The encoder has 36 detents\n"
           "and 18 pulses per turn: expect 2 steps per detent, 72 per turn.\n"
           "'z' zeroes the counters, 'q' quits.\n");

    bool idle_high = true;
    for (int i = 0; i < SW_COUNT; i++) {
        bool high = gpio_get(SWITCH_PINS[i]);
        printf("idle %s (GPIO%u): %s\n", SWITCH_NAMES[i], SWITCH_PINS[i], high ? "high" : "LOW");
        idle_high = idle_high && high;
    }
    console_verdict(idle_high, "all switch inputs idle high (assuming nothing is pressed)");

    in.steps = 0;
    in.invalid = 0;
    in.changes = 0;
    in.ab = read_ab();
    for (int i = 0; i < SW_COUNT; i++) {
        in.down[i] = false;
        in.presses[i] = 0;
        debounce[i] = 0;
    }

    repeating_timer_t timer;
    if (!add_repeating_timer_us(-SAMPLE_US, sample, NULL, &timer)) {
        console_verdict(false, "could not start the sampling timer");
        return;
    }
    print_state();
    uint32_t shown = in.changes;
    while (true) {
        int c = console_getkey(40);
        if (c == 'q') break;
        if (c == 'z') {
            in.steps = 0;
            in.invalid = 0;
            for (int i = 0; i < SW_COUNT; i++) in.presses[i] = 0;
            in.changes++;
        }
        if (in.changes != shown) {
            shown = in.changes;
            print_state();
        }
    }
    cancel_repeating_timer(&timer);

    bool all = true;
    for (int i = 0; i < SW_COUNT; i++) {
        if (!in.presses[i]) {
            printf("never pressed: %s\n", SWITCH_NAMES[i]);
            all = false;
        }
    }
    console_verdict(all, "every switch registered at least one press");
}
