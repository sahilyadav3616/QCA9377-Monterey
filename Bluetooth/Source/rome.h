// SPDX-License-Identifier: MIT
#pragma once
#include <stdint.h>
#include <stddef.h>

static int is_target(unsigned vendor, unsigned product, unsigned release) {
    return vendor == 0x0cf3 && product == 0xe500 && release == 1;
}
typedef struct {
    uint32_t rom, patch, ram;
    uint8_t chip, platform;
    uint16_t flags;
} Version;
static uint32_t little_u32(const uint8_t *p) {
    return (uint32_t)p[0] | (uint32_t)p[1]<<8 | (uint32_t)p[2]<<16 | (uint32_t)p[3]<<24;
}
static int decode(const uint8_t *b, size_t n, Version *v) {
    if (!b || !v || n != 20) return 0;
    const uint32_t rom = little_u32(b);
    if (rom == 0 || rom == UINT32_MAX) return 0;
    *v = (Version){rom, little_u32(b+4), little_u32(b+8), b[12], b[13],
                   (uint16_t)(b[14] | (unsigned)b[15]<<8)};
    return 1;
}
static int patch_bit(uint8_t b) { return !!(b & 0x80); }
static int config_bit(uint8_t b) { return !!(b & 0x40); }
