/*
 * Board header for the Pico Link custom board (hardware/ in this repository).
 * Pin assignments for the board's peripherals are in src/board_pins.h.
 */

// -----------------------------------------------------
// NOTE: THIS HEADER IS ALSO INCLUDED BY ASSEMBLER SO
//       SHOULD ONLY CONSIST OF PREPROCESSOR DIRECTIVES
// -----------------------------------------------------

#ifndef _BOARDS_PICO_LINK_HW_H
#define _BOARDS_PICO_LINK_HW_H

pico_board_cmake_set(PICO_PLATFORM, rp2350)

#define PICO_LINK_HW

// U101 is an RP2350B (QFN-80, 48 GPIOs).
#define PICO_RP2350A 0

// Y101 is a 12 MHz ABM8-272-T3, the part on Raspberry Pi's reference design.
// Same longer start-up delay as the Pico 2 board header.
#ifndef PICO_XOSC_STARTUP_DELAY_MULTIPLIER
#define PICO_XOSC_STARTUP_DELAY_MULTIPLIER 64
#endif

// U102: W25Q128JVSIQ, 16 MB QSPI NOR flash.
#define PICO_BOOT_STAGE2_CHOOSE_W25Q080 1

#ifndef PICO_FLASH_SPI_CLKDIV
#define PICO_FLASH_SPI_CLKDIV 2
#endif

pico_board_cmake_set_default(PICO_FLASH_SIZE_BYTES, (16 * 1024 * 1024))
#ifndef PICO_FLASH_SIZE_BYTES
#define PICO_FLASH_SIZE_BYTES (16 * 1024 * 1024)
#endif

// No LED, no default UART/I2C/SPI: GPIO0/1 and GPIO4-7 go to the ESP32.

pico_board_cmake_set_default(PICO_RP2350_A2_SUPPORTED, 1)
#ifndef PICO_RP2350_A2_SUPPORTED
#define PICO_RP2350_A2_SUPPORTED 1
#endif

#endif
