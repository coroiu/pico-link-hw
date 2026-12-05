# Hardware test firmware

A small pico-sdk program that checks the custom board from a menu on the USB
serial port. It is not the product firmware: that lives in
[coroiu/pico-link](https://github.com/coroiu/pico-link).

**Status: it builds. It has not been run on a board.** Everything below that
describes behaviour is what the code is written to do.

## Build

Needed: pico-sdk 2.2.0 (with its TinyUSB submodule), an `arm-none-eabi` GCC
that includes newlib, CMake, Ninja and picotool.

From the repository root:

```bash
export PICO_SDK_PATH=<your pico-sdk checkout>
# Only if the right arm-none-eabi-gcc is not the one on PATH
# (Homebrew's arm-none-eabi-gcc formula may lack newlib):
export PICO_TOOLCHAIN_PATH=<toolchain directory>

cmake -S firmware -B firmware/build -G Ninja
ninja -C firmware/build
```

| Output in `firmware/build/` | Use |
| --- | --- |
| `pico_link_hwtest.uf2` | Normal build, runs from the 16 MB flash |
| `pico_link_hwtest_ram.uf2` | Same program, runs from SRAM; see [If it will not boot from flash](#if-it-will-not-boot-from-flash) |

## Flash

A blank board comes up as the `RP2350` USB drive (the boot ROM). Either copy
the UF2 onto that drive, or:

```bash
picotool load -v -x firmware/build/pico_link_hwtest.uf2
```

`-v` reads the flash back and compares; keep it for the first load. The board
should then reappear as a USB serial port. Open it with any terminal at any
baud rate **except 1200** (and 300 means "leave the bridge"), for example
`screen /dev/cu.usbmodem* 115200` on macOS or `/dev/ttyACM0` on Linux. The menu
prints when the terminal opens; `?` prints it again.

## Getting back into the bootloader

SW101 (BOOTSEL) and SW102 (RESET) face into the board on this revision
(bead `pilink-95d`), so they are hard to reach. Normal use does not need them.

| How | When it works |
| --- | --- |
| `B` in the serial menu (also inside any live test, not in the bridge) | Firmware responsive |
| `picotool reboot -f -u` | USB working, even if a test is stuck |
| Open the port at 1200 baud (`stty -f <port> 1200`, Linux: `-F`) | USB working |
| Hold the encoder knob while plugging in USB | The image starts at all |
| Automatic: no watchdog feed for 8 s | A hang, or interrupts stuck off (about 10 s) |
| Automatic: hard fault or `panic()` | Immediately |
| Automatic: no USB host has configured the device for 60 s | Broken USB setup, or a power-only supply |
| SW101 held while pressing and releasing SW102 | Always, with a working chip and USB (hardware) |

The first thing the firmware does, before the clocks or any peripheral are set
up, is arm the watchdog so that a timeout makes the **boot ROM** start the
bootloader, then check the knob. USB comes up before any board peripheral is
touched. On a power-only supply (a charger) the board therefore drops into the
bootloader after a minute; all tests need the serial console anyway.

Two menu entries test the fallbacks themselves: `W` hangs with interrupts off,
`X` executes an undefined instruction. **Run `picotool reboot -f -u`, then `W`
and `X`, first**, reflashing or rebooting (`picotool reboot`) after each, so the
way back is known to work before it is needed.

### What can still strand the board

In these cases the software routes above are gone. First try SW101 + SW102.
If that is not possible or does not help, the last resort is SWD on J101.

- **Some other firmware is flashed** that has no USB reset interface and no
  fallback (for example a build with USB stdio disabled), and it runs without
  crashing. SW101 + SW102.
- **An image that hangs or faults before the first init hook** (in the SDK's
  start-up code, e.g. a corrupted or badly built binary that the boot ROM still
  accepts). Nothing is armed yet. SW101 + SW102.
- **USB hardware fault** (J401, U401, R106/R107, the data traces). The
  bootloader's USB is just as dead. SWD.
- **Crystal or clock fault.** The USB bootloader needs the 12 MHz crystal too.
  SWD.
- **A bug in this firmware** that keeps USB configured and the main loop running
  while both the serial console and the reset interface are dead. Replug with
  the knob held; if the knob circuit is faulty, SW101 + SW102.

J101 is **not fitted**: three pads, 2.54 mm pitch, pin 1 SWCLK, pin 2 GND,
pin 3 SWDIO. Solder a header or wires (shell open) and use a debug probe.

## Testing SW101 and SW102

1. **BOOTSEL, live:** menu `s`, press and release SW101 a few times, then `q`.
   It reports each press and a PASS if both states were seen. (SW101 pulls the
   flash chip select low through R102; the firmware floats that pin for a few
   microseconds, from RAM, to read it.)
2. **RESET:** with the menu running, press and release SW102 on its own. USB
   disconnects and re-enumerates. Reopen the terminal: the banner should say
   `Last reset: RUN pin (SW102 RESET)`. Compare with unplug/replug
   (`power-on`) and menu `r` (`software / watchdog mechanism`).
3. **BOOTSEL during reset:** hold SW101, press and release SW102, release
   SW101. The `RP2350` drive should appear. Return with `picotool reboot`, or by
   replugging.

The reset cause comes from `POWMAN_CHIP_RESET` and the watchdog reason
register. Any software reboot (menu, picotool, the bootloader after flashing,
a debugger using the watchdog) reports as one group.

## Tests

Suggested order on a new board: recovery (`picotool reboot -f -u`, `W`, `X`),
then `i f p a k s`, the ESP32 (`e E`), the display with a panel fitted, and the
HCI check and the Bluetooth scan after flashing the controller firmware. Only
the scan (`n`) needs the antenna. A missing display or a dead ESP32 cannot hang the firmware.

| Key | Test | A pass shows | It does not show |
| --- | --- | --- | --- |
| `i` | Chip, clocks, reset cause | RP2350B package; PLLs running; crystal within about 0.2 % of the host's USB frame clock; unique ID and die temperature printed | Crystal accuracy in ppm; supply rails; temperature accuracy (uncalibrated) |
| `f` | Flash (read only) | JEDEC ID of a W25Q128JV, SFDP size 16 MB, unique ID readable | Erase/program (flashing with `-v` covers the part used); the rest of the array |
| `p` | PSRAM | ID answers on GPIO47; walking ones; all 8 MB with an address pattern and its inverse at 75 MHz, uncached | Higher clock rates, cached or DMA bursts, temperature or long-term behaviour |
| `a` | ADC | Voltage on CC1 (GPIO40) and CC2 (GPIO41) with the USB-C current advertisement; exactly one active; flip the plug and repeat for the other | Any rail or VBUS voltage (no sense lines exist); ADC accuracy |
| `d` | Display, backlight | By eye only: image, colours, orientation, backlight and dimming | Anything automatically (the panel is write-only); backlight current |
| `k` | Buttons, encoder | Each input idles high, registers presses; encoder counts (2 steps per detent, 72 per turn, `invalid` staying near 0) | Which physical button is which beyond your own observation; bounce lifetime |
| `s` | SW101 | The switch pulls the flash chip select low | The BOOTSEL entry itself (see above) |
| `e` | ESP32 normal boot | EN reset works, ROM boot log arrives on UART0, EN and BOOT0 pull up | That the flashed application is correct; RP2350-to-ESP32 direction |
| `E` | ESP32 download mode | BOOT0 strap works; ROM answers SYNC, so UART0 works both ways | Flash writing; anything about the radio |
| `h` | HCI_Reset | UART1 including CTS/RTS to a running controller firmware | Radio, antenna, Bluetooth operation |
| `n` | Bluetooth scan (classic inquiry, then LE) | The radio receives (anything listed) and transmits (an inquiry reply or scan response) | Antenna quality: a loose antenna still hears close devices. Compare signal strength from one spot, antenna on and off. Pairing or audio |
| `u`/`U` | USB-UART bridge | esptool can talk to the ESP32 through the RP2350 | (it is a tool, not a test) |

### Display notes

- Power the board off before connecting or removing the panel. **On this board
  revision J501's pin order is reversed against the panel as designed
  (`pilink-xaq`): plugging it in that way shorts the supply.** What worked on
  one board: panel face up, turned 180 degrees, ribbon folded under and
  inserted from the knob side. Before power, there must be no steady
  continuity beep across C502, nor across C501.
- The backlight starts off; `b` switches it on. Without a panel the boost
  converter runs open-circuit and the AP3031 limits its output to 15.5-19.5 V
  (C502 is rated 50 V).
- `o` cycles four landscape `MADCTL` values. Note which one shows the `F`
  upright and unmirrored, with the red square top left. The first, `0xa0`,
  suits a panel turned 180 degrees with its ribbon leaving the knob side.
- `f` cycles the backlight PWM frequency (500 Hz first). On one board 25 kHz
  at 50 % whined audibly, while 500 Hz was silent and steady at 50 % and 20 %;
  100 % was silent too. 200 Hz at 50 % was better than 25 kHz, with one momentary
  flicker; the remaining frequencies were not compared.
- `v` toggles colour inversion. The default (on) and the controller settings
  come from Crystalfontz's public-domain demo for this panel.

## ESP32

Pins, from the netlist (ESP32 side): UART0 TXD0/RXD0 to GPIO1/GPIO0; HCI UART
IO5 (TX) to GPIO5, IO18 (RX) from GPIO4, IO19 (RTS) to GPIO6, IO23 (CTS) from
GPIO7; EN from GPIO20; IO0 from GPIO21.

### USB-UART bridge

Menu `u`, close the terminal, then use the same port with esptool or
`idf.py`. The bridge follows the host's baud rate and maps DTR/RTS to BOOT0/EN
like a common dev board, so esptool's default reset should work:

```bash
esptool.py --port <port> chip_id          # harmless first check
```

`U` puts the ESP32 into download mode first, for `--before no_reset` (opening
and closing the port also moves DTR/RTS, so if the ESP32 has left download mode
by then, use `u` and the default reset). Leave the
bridge by pressing the encoder knob, or by opening the port at 300 baud; the
ESP32 is then reset into normal boot. `B` is passed through while bridging,
but `picotool reboot -f -u` and the 1200 baud touch still work. If
`--baud` above 460800 fails, lower it.

### HCI controller firmware for `h`

`h` expects Espressif's HCI UART controller example; no image is stored here.
Whatever the module holds now will be overwritten (back it up first with
`esptool.py ... read_flash 0 0x400000 backup.bin` if you care).

With ESP-IDF set up (instructions checked against the v5.4 example sources, not
built or flashed):

```bash
cp -r "$IDF_PATH/examples/bluetooth/hci/controller_hci_uart_esp32" .
cd controller_hci_uart_esp32
idf.py set-target esp32
idf.py build
# board: menu 'u', close the terminal
idf.py -p <port> -b 460800 flash
```

Then press the knob, reopen the terminal and run `h`. The example's defaults
match the board: UART1, 921600 baud, TX 5, RX 18, CTS 23, RTS 19.

`h` ends in one of: PASS; "answers only with flow control off" (CTS/RTS
problem); "HCI CONTROLLER FIRMWARE NOT DETECTED"; or "controller example boots
but does not answer".

## If it will not boot from flash

There is an untested risk on this revision (bead `pilink-6b0`). U103's chip select (GPIO47) is pulled
up only by R105, **100 k**, while the RP2350 enables that pad's pull-down
(36-113 k at 3.3 V, datasheet) out of reset. Raspberry Pi's hardware design
guide calls for **10 k** on a second chip select, because otherwise the PSRAM
can be selected during boot and disturb the flash. By these figures the pin
sits between about 0.9 V and 1.8 V until firmware runs, which is not a valid
high. Whether this board is affected is unknown until it is tried.

First rule out the knob: if the knob switch (GPIO28) is stuck low, both the
flash and RAM builds go straight back to the bootloader.

Signs: `picotool load -v` fails to verify, or the board returns as the `RP2350`
drive instead of a serial port after loading. Then copy
`pico_link_hwtest_ram.uf2` to the drive (or
`picotool load -x firmware/build/pico_link_hwtest_ram.uf2`). It runs without
booting from flash and drives GPIO47 high at once; run `f` and `p`. The RAM
build is gone after any reset, `r` boots whatever is in flash, and reset-cause
reporting is only meaningful in the flash build.

## Not verified on hardware

All of it. In particular: the recovery paths; the watchdog armed through the
boot ROM; USB enumeration; the PSRAM and flash QMI sequences; display
initialisation and orientation; the CC thresholds on this board; the ESP32
strap timing, bridge (including esptool auto reset and baud changes) and HCI
check; reading SW101; reset-cause classification.

## Code from elsewhere

- `pico_sdk_import.cmake`: copied from pico-sdk, BSD-3-Clause (header kept).
- BOOTSEL read in `src/test_system.c`: adapted from pico-examples,
  BSD-3-Clause, Copyright (c) 2020 Raspberry Pi (Trading) Ltd.
- Display register values in `src/test_display.c`: from Crystalfontz's
  CFAF240320A0-024SN demo, public domain (Unlicense).
