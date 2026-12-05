// Display (Crystalfontz CFAF240320A0-024SN, ST7789V, 4-wire SPI) and the
// AP3031 backlight. The panel is write-only here (SDO is not connected), so
// nothing can be detected automatically: the result is what you see.

#include <stdio.h>

#include "hardware/clocks.h"
#include "hardware/gpio.h"
#include "hardware/pwm.h"
#include "hardware/spi.h"
#include "pico/stdlib.h"

#include "board_pins.h"
#include "console.h"
#include "tests.h"

#define LCD_SPI spi1
#define LCD_BAUD (20u * 1000 * 1000)
#define LCD_W 320
#define LCD_H 240

// Backlight PWM frequencies, the default first. On one board 25 kHz at 50%
// whined audibly and 500 Hz was silent at 50% and 20%.
static const uint32_t PWM_CHOICES_HZ[] = {500, 1000, 2000, 5000, 10000, 20000, 25000, 50000, 100000, 200};
#define PWM_CHOICE_COUNT ((int)(sizeof(PWM_CHOICES_HZ) / sizeof(PWM_CHOICES_HZ[0])))

#define RGB565(r, g, b) ((uint16_t)((((r) & 0xf8) << 8) | (((g) & 0xfc) << 3) | ((b) >> 3)))
#define BLACK RGB565(0, 0, 0)
#define WHITE RGB565(255, 255, 255)
#define RED RGB565(255, 0, 0)
#define GREEN RGB565(0, 255, 0)
#define BLUE RGB565(0, 0, 255)
#define YELLOW RGB565(255, 255, 0)
#define CYAN RGB565(0, 255, 255)
#define MAGENTA RGB565(255, 0, 255)

// Initialisation values from Crystalfontz's demo for this panel
// (github.com/crystalfontz/CFAF240320A0-024SN, public domain / Unlicense).
// Changed here: 16-bit colour instead of 18-bit, landscape orientation.
typedef struct {
    uint8_t cmd;
    uint8_t len;
    uint8_t data[14];
} lcd_init_step_t;

static const lcd_init_step_t LCD_INIT[] = {
    {0x3a, 1, {0x55}},                               // COLMOD: RGB565
    {0xb2, 5, {0x0c, 0x0c, 0x00, 0x33, 0x33}},       // PORCTRL
    {0xb7, 1, {0x35}},                               // GCTRL
    {0xbb, 1, {0x2b}},                               // VCOMS
    {0xc0, 1, {0x2c}},                               // LCMCTRL
    {0xc2, 2, {0x01, 0xff}},                         // VDVVRHEN
    {0xc3, 1, {0x20}},                               // VRHS
    {0xc4, 1, {0x20}},                               // VDVS
    {0xc6, 1, {0x0f}},                               // FRCTRL2
    {0xd0, 2, {0xa4, 0xa1}},                         // PWCTRL1
    {0xe0, 14, {0xd0, 0xca, 0x0e, 0x08, 0x09, 0x07, 0x2d, 0x3b, 0x3d, 0x34, 0x0a, 0x0a, 0x1b, 0x28}},
    {0xe1, 14, {0xd0, 0xca, 0x0f, 0x08, 0x08, 0x07, 0x2e, 0x5c, 0x40, 0x34, 0x09, 0x0b, 0x1b, 0x28}},
};

// Landscape values of MADCTL (MV set, RGB order: with the BGR bit set this
// panel shows red and blue swapped). Which one is upright and not mirrored
// depends on how the panel is mounted. The first suits a panel turned 180
// degrees, with its ribbon leaving the knob side; the second is the 180 degree
// opposite.
static const uint8_t MADCTL_CHOICES[] = {0xa0, 0x60, 0x20, 0xe0};

static const char *const PATTERN_NAMES[] = {
    "orientation card: white 1 px border; red top-left, green top-right, blue bottom-left, "
    "yellow bottom-right; a white F in the middle",
    "solid red", "solid green", "solid blue", "solid white", "solid black",
    "colour bars: white yellow cyan green magenta red blue black",
    "ramps: grey, red, green, blue (dark on the left)",
};
#define PATTERN_COUNT ((int)(sizeof(PATTERN_NAMES) / sizeof(PATTERN_NAMES[0])))

static void lcd_write(uint8_t cmd, const uint8_t *data, size_t len) {
    gpio_put(PIN_LCD_CS, 0);
    gpio_put(PIN_LCD_DC, 0);
    spi_write_blocking(LCD_SPI, &cmd, 1);
    gpio_put(PIN_LCD_DC, 1);
    if (len) spi_write_blocking(LCD_SPI, data, len);
    gpio_put(PIN_LCD_CS, 1);
}

static void fill_rect(int x, int y, int w, int h, uint16_t colour) {
    static uint8_t line[LCD_W * 2];
    int x1 = x + w - 1, y1 = y + h - 1;
    uint8_t col[4] = {(uint8_t)(x >> 8), (uint8_t)x, (uint8_t)(x1 >> 8), (uint8_t)x1};
    uint8_t row[4] = {(uint8_t)(y >> 8), (uint8_t)y, (uint8_t)(y1 >> 8), (uint8_t)y1};
    for (int i = 0; i < w; i++) {
        line[2 * i] = (uint8_t)(colour >> 8);
        line[2 * i + 1] = (uint8_t)colour;
    }
    lcd_write(0x2a, col, 4); // CASET
    lcd_write(0x2b, row, 4); // RASET
    uint8_t ramwr = 0x2c;
    gpio_put(PIN_LCD_CS, 0);
    gpio_put(PIN_LCD_DC, 0);
    spi_write_blocking(LCD_SPI, &ramwr, 1);
    gpio_put(PIN_LCD_DC, 1);
    for (int i = 0; i < h; i++) spi_write_blocking(LCD_SPI, line, (size_t)w * 2);
    gpio_put(PIN_LCD_CS, 1);
}

static void draw_pattern(int which) {
    switch (which) {
        case 0:
            fill_rect(0, 0, LCD_W, LCD_H, BLACK);
            fill_rect(0, 0, LCD_W, 1, WHITE);
            fill_rect(0, LCD_H - 1, LCD_W, 1, WHITE);
            fill_rect(0, 0, 1, LCD_H, WHITE);
            fill_rect(LCD_W - 1, 0, 1, LCD_H, WHITE);
            fill_rect(4, 4, 40, 40, RED);
            fill_rect(LCD_W - 44, 4, 40, 40, GREEN);
            fill_rect(4, LCD_H - 44, 40, 40, BLUE);
            fill_rect(LCD_W - 44, LCD_H - 44, 40, 40, YELLOW);
            fill_rect(125, 60, 20, 120, WHITE); // F: stem
            fill_rect(145, 60, 55, 20, WHITE);  //    top arm
            fill_rect(145, 108, 35, 20, WHITE); //    middle arm
            break;
        case 1: fill_rect(0, 0, LCD_W, LCD_H, RED); break;
        case 2: fill_rect(0, 0, LCD_W, LCD_H, GREEN); break;
        case 3: fill_rect(0, 0, LCD_W, LCD_H, BLUE); break;
        case 4: fill_rect(0, 0, LCD_W, LCD_H, WHITE); break;
        case 5: fill_rect(0, 0, LCD_W, LCD_H, BLACK); break;
        case 6: {
            const uint16_t bars[8] = {WHITE, YELLOW, CYAN, GREEN, MAGENTA, RED, BLUE, BLACK};
            for (int i = 0; i < 8; i++) fill_rect(i * LCD_W / 8, 0, LCD_W / 8, LCD_H, bars[i]);
            break;
        }
        default:
            for (int i = 0; i < 32; i++) {
                int v = i * 255 / 31;
                fill_rect(i * 10, 0, 10, 60, RGB565(v, v, v));
                fill_rect(i * 10, 60, 10, 60, RGB565(v, 0, 0));
                fill_rect(i * 10, 120, 10, 60, RGB565(0, v, 0));
                fill_rect(i * 10, 180, 10, 60, RGB565(0, 0, v));
            }
            break;
    }
}

static void lcd_init(uint8_t madctl, bool inverted) {
    gpio_put(PIN_LCD_RESET, 1);
    console_sleep_ms(5);
    gpio_put(PIN_LCD_RESET, 0);
    console_sleep_ms(1);
    gpio_put(PIN_LCD_RESET, 1);
    console_sleep_ms(150);
    lcd_write(0x11, NULL, 0); // SLPOUT
    console_sleep_ms(120);
    lcd_write(0x36, &madctl, 1);
    for (size_t i = 0; i < sizeof(LCD_INIT) / sizeof(LCD_INIT[0]); i++) {
        lcd_write(LCD_INIT[i].cmd, LCD_INIT[i].data, LCD_INIT[i].len);
    }
    lcd_write(inverted ? 0x21 : 0x20, NULL, 0); // INVON / INVOFF
    lcd_write(0x13, NULL, 0);                   // NORON
    draw_pattern(0);
    lcd_write(0x29, NULL, 0);                   // DISPON
}

static uint32_t backlight_period = 1; // PWM counts per cycle

static void backlight_set(int percent) {
    pwm_set_gpio_level(PIN_LCD_BACKLIGHT, (uint16_t)(backlight_period * (uint32_t)percent / 100));
}

static void backlight_set_frequency(uint slice, uint32_t hz) {
    uint32_t sys = clock_get_hz(clk_sys);
    // Smallest whole divider that keeps the period below 16 bits, so that a
    // 100% level (period itself) still fits in the compare register.
    uint32_t div = (uint32_t)(sys / ((uint64_t)hz * 65535u)) + 1;
    backlight_period = sys / (div * hz);
    pwm_set_clkdiv_int_frac(slice, (uint8_t)div, 0);
    pwm_set_wrap(slice, (uint16_t)(backlight_period - 1));
}

static void output_pin(uint pin, bool value) {
    gpio_init(pin);
    gpio_put(pin, value);
    gpio_set_dir(pin, GPIO_OUT);
}

void test_display(void) {
    printf("\n-- Display and backlight --\n"
           "The panel cannot be read back: judge by eye. Without a panel the backlight\n"
           "boost runs open-circuit and U501 clamps its output (15.5-19.5 V on C502).\n"
           "Connect or remove the panel only with the board unpowered.\n");

    output_pin(PIN_LCD_CS, 1);
    output_pin(PIN_LCD_DC, 1);
    output_pin(PIN_LCD_RESET, 1);
    spi_init(LCD_SPI, LCD_BAUD);
    gpio_set_function(PIN_LCD_SCK, GPIO_FUNC_SPI);
    gpio_set_function(PIN_LCD_MOSI, GPIO_FUNC_SPI);

    uint slice = pwm_gpio_to_slice_num(PIN_LCD_BACKLIGHT);
    pwm_config cfg = pwm_get_default_config();
    pwm_init(slice, &cfg, false);
    backlight_set_frequency(slice, PWM_CHOICES_HZ[0]);
    pwm_set_enabled(slice, true);
    pwm_set_gpio_level(PIN_LCD_BACKLIGHT, 0);
    gpio_set_function(PIN_LCD_BACKLIGHT, GPIO_FUNC_PWM);

    int pattern = 0, rotation = 0, brightness = 50, frequency = 0;
    bool inverted = true, backlight = false;
    lcd_init(MADCTL_CHOICES[rotation], inverted);

    printf("n next pattern, o orientation, v inversion, b backlight on/off,\n"
           "+/- brightness, f backlight PWM frequency, x reset and re-initialise the panel,\n"
           "q quit\n"
           "Backlight is OFF; press b.\n");
    printf("pattern: %s\n", PATTERN_NAMES[pattern]);

    while (true) {
        int c = console_getkey(100);
        if (c == 'q') break;
        switch (c) {
            case 'n':
                pattern = (pattern + 1) % PATTERN_COUNT;
                draw_pattern(pattern);
                printf("pattern: %s\n", PATTERN_NAMES[pattern]);
                break;
            case 'o':
                rotation = (rotation + 1) % (int)sizeof(MADCTL_CHOICES);
                lcd_write(0x36, &MADCTL_CHOICES[rotation], 1);
                draw_pattern(pattern);
                printf("MADCTL 0x%02x\n", MADCTL_CHOICES[rotation]);
                break;
            case 'v':
                inverted = !inverted;
                lcd_write(inverted ? 0x21 : 0x20, NULL, 0);
                printf("inversion %s (on is the Crystalfontz setting)\n", inverted ? "on" : "off");
                break;
            case 'b':
                backlight = !backlight;
                backlight_set(backlight ? brightness : 0);
                printf("backlight %s, %d%%\n", backlight ? "on" : "off", brightness);
                break;
            case '+':
            case '-':
                brightness += c == '+' ? 10 : -10;
                if (brightness > 100) brightness = 100;
                if (brightness < 10) brightness = 10;
                if (backlight) backlight_set(brightness);
                printf("brightness %d%%%s\n", brightness, backlight ? "" : " (backlight off)");
                break;
            case 'f':
                frequency = (frequency + 1) % PWM_CHOICE_COUNT;
                backlight_set_frequency(slice, PWM_CHOICES_HZ[frequency]);
                if (backlight) backlight_set(brightness);
                printf("backlight PWM %lu Hz, %d%%%s\n", (unsigned long)PWM_CHOICES_HZ[frequency],
                       brightness, backlight ? "" : " (backlight off)");
                break;
            case 'x':
                lcd_init(MADCTL_CHOICES[rotation], inverted);
                pattern = 0;
                printf("re-initialised\n");
                break;
            default:
                break;
        }
    }

    // Leave the backlight off and the panel in reset.
    gpio_put(PIN_LCD_BACKLIGHT, 0);
    gpio_set_function(PIN_LCD_BACKLIGHT, GPIO_FUNC_SIO);
    pwm_set_enabled(slice, false);
    gpio_put(PIN_LCD_RESET, 0);
    spi_deinit(LCD_SPI);
}
