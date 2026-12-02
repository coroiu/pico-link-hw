// Serial console helpers. Every wait here polls the recovery supervisor.
#ifndef CONSOLE_H
#define CONSOLE_H

#include <stdbool.h>
#include <stdint.h>

// Waits up to timeout_ms for one key. Returns the key, or -1 on timeout.
// 'B' always enters the bootloader, from any menu or live test.
int console_getkey(uint32_t timeout_ms);

// Discards pending input.
void console_drain(void);

// Asks a y/N question. Returns false after 30 s without an answer.
bool console_confirm(const char *question);

// sleep_ms() that keeps the recovery supervisor running.
void console_sleep_ms(uint32_t ms);

// Prints a PASS/FAIL line.
void console_verdict(bool pass, const char *what);

#endif
