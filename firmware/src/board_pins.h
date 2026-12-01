// RP2350B pin assignments, read from the KiCad netlist of hardware/
// (kicad-cli sch export netlist, 2026-12-01). "TX"/"RX" are from the
// RP2350's point of view.
#ifndef BOARD_PINS_H
#define BOARD_PINS_H

// ESP32 (U201) ROM/flashing UART: uart0.
#define PIN_ESP_FLASH_TX 0   // net ESP32_FLASH_RXD0 -> U201 RXD0 (IO3), TP204
#define PIN_ESP_FLASH_RX 1   // net ESP32_FLASH_TXD0 <- U201 TXD0 (IO1), TP203

// ESP32 HCI UART: uart1, hardware flow control. The net names are from the
// ESP32's point of view.
#define PIN_ESP_HCI_TX 4     // net ESP32_HCI_RXD -> U201 IO18
#define PIN_ESP_HCI_RX 5     // net ESP32_HCI_TXD <- U201 IO5
#define PIN_ESP_HCI_CTS 6    // net ESP32_HCI_RTS <- U201 IO19
#define PIN_ESP_HCI_RTS 7    // net ESP32_HCI_CTS -> U201 IO23

// ESP32 straps. Open-drain use only: R201/R202 pull them up.
#define PIN_ESP_EN 20        // U201 EN, R201 10k + C203 1uF, TP205
#define PIN_ESP_BOOT0 21     // U201 IO0, R202 10k, TP206

// Rotary encoder SW303 and buttons. All active low, external pull-ups.
#define PIN_ENC_A 22
#define PIN_ENC_B 23
#define PIN_BTN_A 24         // SW305
#define PIN_BTN_B 25         // SW306
#define PIN_BTN_X 26         // SW307
#define PIN_BTN_Y 27         // SW308
#define PIN_ENC_SW 28        // encoder push switch

// Display J501, ST7789V in 4-wire SPI mode on spi1.
#define PIN_LCD_CS 29        // panel CS
#define PIN_LCD_SCK 30       // panel "RS" pin, which is SCL in SPI mode
#define PIN_LCD_MOSI 31      // panel SDA
#define PIN_LCD_DC 32        // panel "WR" pin, which is D/C in 4-wire SPI
#define PIN_LCD_RESET 33     // panel RESET, active low
#define PIN_LCD_BACKLIGHT 34 // U501 AP3031 CTRL, high = on

// USB-C CC sense through 10k (R403, R404).
#define PIN_CC1_SENSE 40     // ADC0
#define PIN_CC2_SENSE 41     // ADC1

// PSRAM U103 chip select (QMI CS1), pulled up by R105.
#define PIN_PSRAM_CS 47

#endif
