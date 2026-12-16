#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>

typedef struct {
    uint8_t hat, axes[4], triggers[2];
    uint32_t buttons;
} PadState;

// Bluetooth 2dc8:6012, report 1. IOHID includes the report ID.
// The final 23 vendor bytes change even when no controls move.
static inline bool decodePad(const uint8_t *b, size_t n, PadState *out) {
    if (!b || !out || n != 34 || b[0] != 1) return false;
    *out = (PadState){
        .hat = (uint8_t)(b[1] & 15),
        .axes = {b[2], b[3], b[4], b[5]},
        .triggers = {b[6], b[7]},
        .buttons = b[8] | ((uint32_t)b[9] << 8) | ((uint32_t)b[10] << 16)
    };
    return true;
}

// Start is an edge on button 12. A held button during reconnection
// establishes a baseline, so it cannot pause a running game by itself.
static inline bool padPauseEdge(bool connected, uint32_t previous, uint32_t current) {
    return connected && ((current & ~previous) & (1u << 11)) != 0;
}
