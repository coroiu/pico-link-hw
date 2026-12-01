// Chip identity, clocks, USB-C CC sense, temperature and the BOOTSEL button.

#include <stdio.h>

#include "hardware/adc.h"
#include "hardware/clocks.h"
#include "hardware/gpio.h"
#include "hardware/structs/ioqspi.h"
#include "hardware/structs/sio.h"
#include "hardware/structs/sysinfo.h"
#include "hardware/structs/usb.h"
#include "hardware/sync.h"
#include "pico/bootrom.h"
#include "pico/stdlib.h"
#include "pico/unique_id.h"

#include "board_pins.h"
#include "console.h"
#include "recovery.h"
#include "tests.h"

#define ADC_REF_VOLTS 3.3f

static float adc_volts(uint input) {
    adc_select_input(input);
    sleep_us(20);
    (void)adc_read(); // first sample after switching inputs
    uint32_t sum = 0;
    for (int i = 0; i < 64; i++) sum += adc_read();
    return (float)sum / 64.0f * ADC_REF_VOLTS / 4096.0f;
}

static float chip_temperature(void) {
    adc_init();
    adc_set_temp_sensor_enabled(true);
    sleep_ms(2);
    float v = adc_volts(ADC_TEMPERATURE_CHANNEL_NUM);
    adc_set_temp_sensor_enabled(false);
    return 27.0f - (v - 0.706f) / 0.001721f; // RP2350 datasheet formula
}

// Counts the host's 1 ms USB frames against the chip's own timer, which runs
// from the crystal. This catches a wrong or badly off crystal; a PLL
// frequency counter cannot, because it uses the crystal as its reference.
static void check_crystal_against_usb(void) {
    uint32_t start_frame = usb_hw->sof_rd & 0x7ff;
    uint64_t t0 = time_us_64();
    console_sleep_ms(1500);
    uint32_t end_frame = usb_hw->sof_rd & 0x7ff;
    uint32_t elapsed_us = (uint32_t)(time_us_64() - t0);
    uint32_t frames = (end_frame - start_frame) & 0x7ff;
    uint32_t expected = (elapsed_us + 500) / 1000;
    printf("Crystal vs USB host: %lu host frames in %lu us of chip time (expect %lu)\n",
           (unsigned long)frames, (unsigned long)elapsed_us, (unsigned long)expected);
    int diff = (int)frames - (int)expected;
    console_verdict(frames != 0 && diff >= -3 && diff <= 3,
                    "12 MHz crystal agrees with the host within about 0.2% (gross check)");
}

void test_system_info(void) {
    char id[2 * PICO_UNIQUE_BOARD_ID_SIZE_BYTES + 1];
    pico_get_unique_board_id_string(id, sizeof(id));

    bool qfn80 = !(sysinfo_hw->package_sel & 1u);
    printf("\n-- Chip --\n");
    printf("Unique ID:      %s\n", id);
    printf("CHIP_ID:        0x%08lx (revision %u)\n",
           (unsigned long)sysinfo_hw->chip_id, rp2350_chip_version());
    printf("Package:        %s\n", qfn80 ? "QFN-80 (RP2350B)" : "QFN-60 (RP2350A)");
    console_verdict(qfn80, "package is RP2350B");
    printf("Built for:      %s, flash size %u MB\n", PICO_BOARD, PICO_FLASH_SIZE_BYTES >> 20);

    printf("\n-- Clocks (measured against the crystal) --\n");
    uint32_t sys = frequency_count_khz(CLOCKS_FC0_SRC_VALUE_CLK_SYS);
    uint32_t usb = frequency_count_khz(CLOCKS_FC0_SRC_VALUE_CLK_USB);
    uint32_t rosc = frequency_count_khz(CLOCKS_FC0_SRC_VALUE_ROSC_CLKSRC);
    printf("clk_sys %lu kHz, clk_usb %lu kHz, ROSC %lu kHz\n",
           (unsigned long)sys, (unsigned long)usb, (unsigned long)rosc);
    check_crystal_against_usb();

    printf("\n-- Temperature (uncalibrated) --\n");
    printf("RP2350 die: %.1f C\n", chip_temperature());

    printf("\n-- Reset --\n");
    recovery_print_reset_cause();
    printf("Watchdog fallback armed: %s\n", recovery_watchdog_armed() ? "yes" : "NO");
}

// USB Type-C sink-side CC voltage bands (vRd).
static const char *cc_band(float v) {
    if (v < 0.20f) return "open / not the connected CC line";
    if (v >= 0.25f && v <= 0.61f) return "default USB power";
    if (v >= 0.70f && v <= 1.16f) return "source advertises 1.5 A";
    if (v >= 1.31f && v <= 2.04f) return "source advertises 3.0 A";
    return "OUTSIDE the Type-C bands";
}

void test_adc(void) {
    adc_init();
    adc_gpio_init(PIN_CC1_SENSE);
    adc_gpio_init(PIN_CC2_SENSE);

    printf("\n-- USB-C CC sense --\n");
    float cc1 = adc_volts(PIN_CC1_SENSE - ADC_BASE_PIN);
    float cc2 = adc_volts(PIN_CC2_SENSE - ADC_BASE_PIN);
    printf("CC1 (GPIO%d): %.3f V  %s\n", PIN_CC1_SENSE, cc1, cc_band(cc1));
    printf("CC2 (GPIO%d): %.3f V  %s\n", PIN_CC2_SENSE, cc2, cc_band(cc2));
    bool one = (cc1 >= 0.25f) != (cc2 >= 0.25f);
    console_verdict(one, "exactly one CC line sees the source's pull-up");
    printf("Flip the USB-C plug and run again: the other line should take over.\n");

    printf("\nRP2350 die temperature (uncalibrated): %.1f C\n", chip_temperature());
    printf("There are no other analog sense lines (no VBUS or rail monitoring).\n");
}

// SW101 pulls the flash chip select low through R102. Reading it means
// releasing that pin for a moment, so this runs from RAM with interrupts off.
//
// Adapted from pico-examples picoboard/button/button.c:
// Copyright (c) 2020 Raspberry Pi (Trading) Ltd.
// SPDX-License-Identifier: BSD-3-Clause
static bool __no_inline_not_in_flash_func(read_bootsel_button)(void) {
    const uint cs_index = 1; // QSPI_SS
    uint32_t flags = save_and_disable_interrupts();

    hw_write_masked(&ioqspi_hw->io[cs_index].ctrl,
                    GPIO_OVERRIDE_LOW << IO_QSPI_GPIO_QSPI_SS_CTRL_OEOVER_LSB,
                    IO_QSPI_GPIO_QSPI_SS_CTRL_OEOVER_BITS);
    for (volatile int i = 0; i < 1000; ++i) {
    }
    bool pressed = !(sio_hw->gpio_hi_in & SIO_GPIO_HI_IN_QSPI_CSN_BITS);
    hw_write_masked(&ioqspi_hw->io[cs_index].ctrl,
                    GPIO_OVERRIDE_NORMAL << IO_QSPI_GPIO_QSPI_SS_CTRL_OEOVER_LSB,
                    IO_QSPI_GPIO_QSPI_SS_CTRL_OEOVER_BITS);

    restore_interrupts(flags);
    return pressed;
}

void test_bootsel_button(void) {
#if PICO_NO_FLASH
    // Nothing has set up the flash pads for a RAM binary.
    rom_connect_internal_flash_fn connect =
        (rom_connect_internal_flash_fn)rom_func_lookup(ROM_FUNC_CONNECT_INTERNAL_FLASH);
    connect();
#endif
    printf("\nBOOTSEL button SW101, live. Press and release it. 'q' quits.\n");
    bool last = read_bootsel_button();
    printf("now: %s%s\n", last ? "PRESSED" : "released",
           last ? " (should be released if you are not touching it)" : "");
    unsigned presses = 0, releases = 0;
    uint stable = 0;
    while (true) {
        int c = console_getkey(5);
        if (c == 'q') break;
        bool now = read_bootsel_button();
        if (now == last) {
            stable = 0;
        } else if (++stable >= 4) {
            last = now;
            stable = 0;
            if (now) presses++; else releases++;
            printf("SW101 %s (presses %u)\n", now ? "PRESSED" : "released", presses);
        }
    }
    console_verdict(presses > 0 && releases > 0, "SW101 was seen both pressed and released");
}
