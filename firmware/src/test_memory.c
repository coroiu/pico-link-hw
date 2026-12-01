// QSPI NOR flash (U102, chip select 0) and QSPI PSRAM (U103, chip select 1).
// The flash test only reads. The PSRAM is volatile, so it is written freely.

#include <stdio.h>
#include <string.h>

#include "hardware/clocks.h"
#include "hardware/flash.h"
#include "hardware/gpio.h"
#include "hardware/regs/addressmap.h"
#include "hardware/structs/qmi.h"
#include "hardware/structs/xip_ctrl.h"
#include "hardware/sync.h"
#include "pico/bootrom.h"
#include "pico/stdlib.h"

#include "board_pins.h"
#include "console.h"
#include "tests.h"

#define PSRAM_BYTES (8u * 1024 * 1024)
// Chip select 1 window, uncached, so every access reaches the chip.
#define PSRAM_UNCACHED ((volatile uint32_t *)(XIP_NOCACHE_NOALLOC_BASE + 0x01000000u))
#define PSRAM_MAX_HZ (75u * 1000 * 1000)

// ---------------------------------------------------------------------------
// QMI direct mode. Memory-mapped flash access is unavailable while it is on,
// so everything here runs from RAM, with interrupts off, and touches only RAM
// and registers. All waits are bounded.

#define QMI_SPIN_LIMIT 1000000u

static bool __no_inline_not_in_flash_func(qmi_wait_idle)(void) {
    for (uint32_t i = 0; i < QMI_SPIN_LIMIT; i++) {
        if (!(qmi_hw->direct_csr & QMI_DIRECT_CSR_BUSY_BITS)) return true;
    }
    return false;
}

static void __no_inline_not_in_flash_func(qmi_pause)(void) {
    for (volatile int i = 0; i < 200; i++) {
    }
}

// One chip-select-framed transfer of single-bit SPI bytes.
static bool __no_inline_not_in_flash_func(qmi_transfer)(uint32_t cs_bits, const uint8_t *tx,
                                                       uint8_t *rx, size_t count) {
    bool ok = true;
    hw_set_bits(&qmi_hw->direct_csr, cs_bits);
    for (size_t i = 0; i < count && ok; i++) {
        qmi_hw->direct_tx = tx[i];
        uint32_t spins = 0;
        while ((qmi_hw->direct_csr & QMI_DIRECT_CSR_RXEMPTY_BITS) && ++spins < QMI_SPIN_LIMIT) {
        }
        ok = spins < QMI_SPIN_LIMIT;
        if (ok) rx[i] = (uint8_t)qmi_hw->direct_rx;
    }
    ok = qmi_wait_idle() && ok;
    hw_clear_bits(&qmi_hw->direct_csr, cs_bits);
    qmi_pause();
    return ok;
}

// ---------------------------------------------------------------------------
// Flash

#if PICO_NO_FLASH
// A RAM binary has no XIP setup to preserve, and flash_do_cmd() is not built.
static void __no_inline_not_in_flash_func(flash_command)(const uint8_t *tx, uint8_t *rx, size_t count) {
    rom_connect_internal_flash_fn connect =
        (rom_connect_internal_flash_fn)rom_func_lookup_inline(ROM_FUNC_CONNECT_INTERNAL_FLASH);
    rom_flash_exit_xip_fn exit_xip =
        (rom_flash_exit_xip_fn)rom_func_lookup_inline(ROM_FUNC_FLASH_EXIT_XIP);
    uint32_t irq = save_and_disable_interrupts();
    connect();
    exit_xip();
    hw_set_bits(&qmi_hw->direct_csr, QMI_DIRECT_CSR_EN_BITS);
    qmi_wait_idle();
    qmi_transfer(QMI_DIRECT_CSR_ASSERT_CS0N_BITS, tx, rx, count);
    hw_clear_bits(&qmi_hw->direct_csr, QMI_DIRECT_CSR_EN_BITS);
    restore_interrupts(irq);
}
#else
static void flash_command(const uint8_t *tx, uint8_t *rx, size_t count) {
    uint32_t irq = save_and_disable_interrupts();
    flash_do_cmd(tx, rx, count);
    restore_interrupts(irq);
}
#endif

void test_flash(void) {
    uint8_t tx[16], rx[16];

    printf("\n-- QSPI flash U102 (read-only test) --\n");
    memset(tx, 0, sizeof(tx));
    memset(rx, 0, sizeof(rx));
    tx[0] = 0x9f; // JEDEC ID
    flash_command(tx, rx, 4);
    printf("JEDEC ID: %02x %02x %02x (W25Q128JV: ef 40 18, or ef 70 18)\n", rx[1], rx[2], rx[3]);
    console_verdict(rx[1] == 0xef && (rx[2] == 0x40 || rx[2] == 0x70) && rx[3] == 0x18,
                    "Winbond 128 Mbit flash");

    memset(tx, 0, sizeof(tx));
    tx[0] = 0x4b; // unique ID: 4 dummy bytes, then 8 bytes
    flash_command(tx, rx, 13);
    printf("Unique ID: ");
    for (int i = 5; i < 13; i++) printf("%02x", rx[i]);
    printf("\n");

    // SFDP: header at 0, first parameter header points at the basic table;
    // its second word is the density in bits, minus one.
    memset(tx, 0, sizeof(tx));
    tx[0] = 0x5a; // address 0, one dummy byte
    flash_command(tx, rx, 5 + 8 + 4);
    bool sfdp = memcmp(&rx[5], "SFDP", 4) == 0;
    uint32_t table = 0;
    if (sfdp) {
        memset(tx, 0, sizeof(tx));
        tx[0] = 0x5a;
        tx[3] = 0x0c; // parameter table pointer, 3 bytes
        flash_command(tx, rx, 5 + 3);
        table = rx[5] | (uint32_t)rx[6] << 8 | (uint32_t)rx[7] << 16;
        uint32_t addr = table + 4;
        memset(tx, 0, sizeof(tx));
        tx[0] = 0x5a;
        tx[1] = (uint8_t)(addr >> 16);
        tx[2] = (uint8_t)(addr >> 8);
        tx[3] = (uint8_t)addr;
        flash_command(tx, rx, 5 + 4);
        uint32_t density = rx[5] | (uint32_t)rx[6] << 8 | (uint32_t)rx[7] << 16 | (uint32_t)rx[8] << 24;
        if (!(density & 0x80000000u)) {
            uint32_t bytes = (density + 1u) / 8u;
            printf("SFDP size: %lu MB\n", (unsigned long)(bytes >> 20));
            console_verdict(bytes == PICO_FLASH_SIZE_BYTES, "SFDP size matches the 16 MB build setting");
        } else {
            console_verdict(false, "SFDP density field in an unexpected format");
        }
    } else {
        console_verdict(false, "SFDP signature not found");
    }
    if (!PICO_NO_FLASH) {
        printf("This firmware is executing from this flash, so reads work.\n");
    }
    printf("Not tested: erase and program (flashing this firmware exercises them).\n");
}

// ---------------------------------------------------------------------------
// PSRAM (APS6404L)

// Resets the chip, reads its ID and, if it is an APS6404L, switches it to
// quad mode and maps it at chip select 1. Returns false on a QMI timeout.
static bool __no_inline_not_in_flash_func(psram_setup)(uint8_t *id, uint32_t timing) {
    uint8_t tx[12];
    uint8_t rx[12];
    for (int i = 0; i < 12; i++) {
        ((volatile uint8_t *)tx)[i] = 0;
        ((volatile uint8_t *)rx)[i] = 0;
    }

    uint32_t irq = save_and_disable_interrupts();
    uint32_t saved_csr = qmi_hw->direct_csr;
    // 30 = a slow clock for the serial commands.
    qmi_hw->direct_csr = 30u << QMI_DIRECT_CSR_CLKDIV_LSB | QMI_DIRECT_CSR_EN_BITS;
    bool ok = qmi_wait_idle();

    // The chip may still be in quad mode from an earlier run (it is not reset
    // with the RP2350): send "exit quad mode" as a quad transfer.
    hw_set_bits(&qmi_hw->direct_csr, QMI_DIRECT_CSR_ASSERT_CS1N_BITS);
    qmi_hw->direct_tx = QMI_DIRECT_TX_OE_BITS | QMI_DIRECT_TX_NOPUSH_BITS |
                        (QMI_DIRECT_TX_IWIDTH_VALUE_Q << QMI_DIRECT_TX_IWIDTH_LSB) | 0xf5u;
    ok = qmi_wait_idle() && ok;
    hw_clear_bits(&qmi_hw->direct_csr, QMI_DIRECT_CSR_ASSERT_CS1N_BITS);
    qmi_pause();

    tx[0] = 0x66; // reset enable
    ok = qmi_transfer(QMI_DIRECT_CSR_ASSERT_CS1N_BITS, tx, rx, 1) && ok;
    tx[0] = 0x99; // reset
    ok = qmi_transfer(QMI_DIRECT_CSR_ASSERT_CS1N_BITS, tx, rx, 1) && ok;
    for (volatile int i = 0; i < 20000; i++) {
    }
    tx[0] = 0x9f; // read ID: 3 address bytes, then MF ID, KGD, EID
    ok = qmi_transfer(QMI_DIRECT_CSR_ASSERT_CS1N_BITS, tx, rx, 12) && ok;
    for (int i = 0; i < 8; i++) ((volatile uint8_t *)id)[i] = rx[4 + i];

    bool present = ok && rx[4] == 0x0d && rx[5] == 0x5d;
    if (present) {
        tx[0] = 0x35; // enter quad mode
        ok = qmi_transfer(QMI_DIRECT_CSR_ASSERT_CS1N_BITS, tx, rx, 1);
    }
    qmi_hw->direct_csr = saved_csr; // direct mode off again

    if (present && ok) {
        qmi_hw->m[1].timing = timing;
        // Fast read quad (0xEB), 6 dummy clocks; quad write (0x38).
        qmi_hw->m[1].rfmt =
            QMI_M1_RFMT_PREFIX_WIDTH_VALUE_Q << QMI_M1_RFMT_PREFIX_WIDTH_LSB |
            QMI_M1_RFMT_ADDR_WIDTH_VALUE_Q << QMI_M1_RFMT_ADDR_WIDTH_LSB |
            QMI_M1_RFMT_SUFFIX_WIDTH_VALUE_Q << QMI_M1_RFMT_SUFFIX_WIDTH_LSB |
            QMI_M1_RFMT_DUMMY_WIDTH_VALUE_Q << QMI_M1_RFMT_DUMMY_WIDTH_LSB |
            QMI_M1_RFMT_DATA_WIDTH_VALUE_Q << QMI_M1_RFMT_DATA_WIDTH_LSB |
            QMI_M1_RFMT_PREFIX_LEN_VALUE_8 << QMI_M1_RFMT_PREFIX_LEN_LSB |
            QMI_M1_RFMT_DUMMY_LEN_VALUE_24 << QMI_M1_RFMT_DUMMY_LEN_LSB;
        qmi_hw->m[1].rcmd = 0xeb;
        qmi_hw->m[1].wfmt =
            QMI_M1_WFMT_PREFIX_WIDTH_VALUE_Q << QMI_M1_WFMT_PREFIX_WIDTH_LSB |
            QMI_M1_WFMT_ADDR_WIDTH_VALUE_Q << QMI_M1_WFMT_ADDR_WIDTH_LSB |
            QMI_M1_WFMT_SUFFIX_WIDTH_VALUE_Q << QMI_M1_WFMT_SUFFIX_WIDTH_LSB |
            QMI_M1_WFMT_DUMMY_WIDTH_VALUE_Q << QMI_M1_WFMT_DUMMY_WIDTH_LSB |
            QMI_M1_WFMT_DATA_WIDTH_VALUE_Q << QMI_M1_WFMT_DATA_WIDTH_LSB |
            QMI_M1_WFMT_PREFIX_LEN_VALUE_8 << QMI_M1_WFMT_PREFIX_LEN_LSB;
        qmi_hw->m[1].wcmd = 0x38;
        hw_set_bits(&xip_ctrl_hw->ctrl, XIP_CTRL_WRITABLE_M1_BITS);
    }
    restore_interrupts(irq);
    return ok;
}

// QMI timing for the current system clock.
static uint32_t psram_timing(uint32_t *sck_hz) {
    uint32_t sys = clock_get_hz(clk_sys);
    uint32_t div = (sys + PSRAM_MAX_HZ - 1) / PSRAM_MAX_HZ;
    if (div < 2) div = 2;
    *sck_hz = sys / div;
    uint32_t mhz = sys / 1000000;
    // Chip select may stay low 8 us at most (units of 64 system clocks) and
    // must stay high 50 ns between accesses.
    uint32_t max_select = 8 * mhz / 64;
    uint32_t min_deselect = (50 * mhz + 999) / 1000;
    min_deselect = min_deselect > (div + 1) / 2 ? min_deselect - (div + 1) / 2 : 0;
    return 1u << QMI_M1_TIMING_COOLDOWN_LSB |
           QMI_M1_TIMING_PAGEBREAK_VALUE_1024 << QMI_M1_TIMING_PAGEBREAK_LSB |
           max_select << QMI_M1_TIMING_MAX_SELECT_LSB |
           min_deselect << QMI_M1_TIMING_MIN_DESELECT_LSB |
           div << QMI_M1_TIMING_RXDELAY_LSB |
           div << QMI_M1_TIMING_CLKDIV_LSB;
}

static uint32_t pattern(uint32_t index, uint32_t invert) {
    // Different for every address, so aliased or stuck address lines show up.
    return ((index * 0x9e3779b1u) ^ (index >> 7)) ^ invert;
}

static bool poll_abort(void) {
    return console_getkey(0) == 'q';
}

// Returns the number of bad words, or -1 if aborted.
static int32_t psram_pass(uint32_t invert) {
    const uint32_t words = PSRAM_BYTES / 4;
    const uint32_t chunk = 16 * 1024;
    for (uint32_t base = 0; base < words; base += chunk) {
        for (uint32_t i = base; i < base + chunk; i++) PSRAM_UNCACHED[i] = pattern(i, invert);
        if (poll_abort()) return -1;
    }
    int32_t errors = 0;
    for (uint32_t base = 0; base < words; base += chunk) {
        for (uint32_t i = base; i < base + chunk; i++) {
            uint32_t got = PSRAM_UNCACHED[i];
            if (got != pattern(i, invert)) {
                if (errors < 5) {
                    printf("  offset 0x%06lx: wrote 0x%08lx, read 0x%08lx\n", (unsigned long)(i * 4),
                           (unsigned long)pattern(i, invert), (unsigned long)got);
                }
                errors++;
            }
        }
        if (poll_abort()) return -1;
    }
    return errors;
}

static void psram_run(void) {
    uint32_t sck_hz;
    uint32_t timing = psram_timing(&sck_hz);
    uint8_t id[8];

    gpio_set_function(PIN_PSRAM_CS, GPIO_FUNC_XIP_CS1);
    if (!psram_setup(id, timing)) {
        console_verdict(false, "QMI direct mode timed out");
        return;
    }
    printf("ID: ");
    for (int i = 0; i < 8; i++) printf("%02x ", id[i]);
    printf("(APS6404L starts 0d 5d)\n");
    if (id[0] != 0x0d || id[1] != 0x5d) {
        console_verdict(false, "no APS6404L answered on chip select 1 (GPIO47)");
        return;
    }
    // Density code in the top bits of the first EID byte; some APS6404L parts
    // report 0x26 for 64 Mbit.
    console_verdict((id[2] >> 5) == 2 || id[2] == 0x26, "PSRAM identifies as 8 MB");
    printf("Testing all 8 MB twice at %lu MHz, a few seconds. 'q' aborts.\n",
           (unsigned long)(sck_hz / 1000000));

    // Data bus: walk a single one through one word.
    int walk_errors = 0;
    for (int bit = 0; bit < 32; bit++) {
        PSRAM_UNCACHED[0] = 1u << bit;
        PSRAM_UNCACHED[1] = ~(1u << bit);
        if (PSRAM_UNCACHED[0] != 1u << bit) walk_errors++;
    }
    console_verdict(walk_errors == 0, "walking-ones data pattern");

    for (int pass = 0; pass < 2; pass++) {
        uint64_t t0 = time_us_64();
        int32_t errors = psram_pass(pass ? 0xffffffffu : 0);
        if (errors < 0) {
            printf("Aborted.\n");
            return;
        }
        printf("pass %d: %ld bad words, %lu ms\n", pass + 1, (long)errors,
               (unsigned long)((time_us_64() - t0) / 1000));
        console_verdict(errors == 0, pass ? "inverted pattern over 8 MB" : "address pattern over 8 MB");
    }
}

void test_psram(void) {
    printf("\n-- QSPI PSRAM U103 --\n");
    psram_run();
    // Park the chip select high again.
    gpio_put(PIN_PSRAM_CS, 1);
    gpio_set_dir(PIN_PSRAM_CS, GPIO_OUT);
    gpio_set_function(PIN_PSRAM_CS, GPIO_FUNC_SIO);
}
