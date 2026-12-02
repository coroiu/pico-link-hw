# Hardware validation test firmware for the Pico Link custom board.
# See README.md. Product firmware lives in the pico-link repository.

cmake_minimum_required(VERSION 3.13)

set(PICO_BOARD pico_link_hw CACHE STRING "Board header in boards/")
list(APPEND PICO_BOARD_HEADER_DIRS ${CMAKE_CURRENT_LIST_DIR}/boards)
set(PICO_PLATFORM rp2350-arm-s CACHE STRING "RP2350 Arm cores")

include(pico_sdk_import.cmake)

project(pico_link_hwtest C CXX ASM)

set(CMAKE_C_STANDARD 11)
set(CMAKE_CXX_STANDARD 17)

pico_sdk_init()

function(add_hwtest target)
    add_executable(${target}
        src/main.c
        src/console.c
        src/recovery.c
        src/test_system.c
        src/test_memory.c
        src/test_display.c
        src/test_input.c
        src/test_bt_scan.c
        src/test_esp32.c
    )

    target_compile_options(${target} PRIVATE -Wall -Wextra)

    target_compile_definitions(${target} PRIVATE
        # The way back into the USB bootloader: picotool's reset interface
        # and the 1200 baud touch. Both are SDK defaults, pinned on purpose.
        PICO_STDIO_USB_ENABLE_RESET_VIA_VENDOR_INTERFACE=1
        PICO_STDIO_USB_ENABLE_RESET_VIA_BAUD_RATE=1
        # esptool leaves DTR low while it talks; the bridge must keep working.
        PICO_STDIO_USB_CONNECTION_WITHOUT_DTR=1
        CFG_TUD_CDC_RX_BUFSIZE=1024
        CFG_TUD_CDC_TX_BUFSIZE=1024
        # panic() reboots into the bootloader instead of hanging.
        PICO_PANIC_FUNCTION=recovery_panic
        PICO_USE_STACK_GUARDS=1
        # printf and the USB interrupt share this stack; the default is 2 KB.
        PICO_STACK_SIZE=0x1000
    )

    target_link_libraries(${target} PRIVATE
        pico_stdlib
        pico_stdio_usb
        pico_unique_id
        pico_bootrom
        hardware_adc
        hardware_clocks
        hardware_flash
        hardware_pwm
        hardware_spi
        hardware_uart
        hardware_watchdog
    )

    pico_enable_stdio_usb(${target} 1)
    pico_enable_stdio_uart(${target} 0)

    pico_set_program_name(${target} "${target}")
    pico_set_program_version(${target} "0.1")
    pico_set_program_description(${target} "Pico Link custom board hardware test")

    # The boot ROM checks this hash and falls back to the USB bootloader
    # instead of running a corrupted image.
    pico_hash_binary(${target})

    pico_add_extra_outputs(${target})
endfunction()

# Normal build: boots from the QSPI flash.
add_hwtest(pico_link_hwtest)

# Same program, loaded and run entirely from SRAM over the USB bootloader.
# For a board that will not boot from flash (see README.md).
add_hwtest(pico_link_hwtest_ram)
pico_set_binary_type(pico_link_hwtest_ram no_flash)
