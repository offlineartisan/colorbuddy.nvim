#ifndef COLORBUDDY_RATTLE_H
#define COLORBUDDY_RATTLE_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * Preconditions for hex_parse_rgb_{base,opt}:
 * - n <= 65536
 * - hex_ptr non-NULL with hex_len >= 7 * n
 * - r_out, g_out, b_out non-NULL, non-aliasing, each length >= n
 * Returns 1 if all n 7-byte #RRGGBB entries are valid, 0 otherwise.
 */
uint32_t colorbuddy_rattle_hex_parse_rgb_base(
    const uint8_t *hex_ptr, size_t hex_len,
    double *r_out_ptr, size_t r_out_len,
    double *g_out_ptr, size_t g_out_len,
    double *b_out_ptr, size_t b_out_len,
    size_t n);

uint32_t colorbuddy_rattle_hex_parse_rgb_opt(
    const uint8_t *hex_ptr, size_t hex_len,
    double *r_out_ptr, size_t r_out_len,
    double *g_out_ptr, size_t g_out_len,
    double *b_out_ptr, size_t b_out_len,
    size_t n);

/*
 * Preconditions for rgb_to_hex_{base,opt}:
 * - n <= 65536
 * - r, g, b non-NULL with length >= n
 * - out_ptr non-NULL, non-aliasing, with out_len >= 7 * n
 */
void colorbuddy_rattle_rgb_to_hex_base(
    const double *r_ptr, size_t r_len,
    const double *g_ptr, size_t g_len,
    const double *b_ptr, size_t b_len,
    uint8_t *out_ptr, size_t out_len,
    size_t n);

void colorbuddy_rattle_rgb_to_hex_opt(
    const double *r_ptr, size_t r_len,
    const double *g_ptr, size_t g_len,
    const double *b_ptr, size_t b_len,
    uint8_t *out_ptr, size_t out_len,
    size_t n);

/*
 * Preconditions for hsl_to_rgb_{base,opt}:
 * - n <= 65536
 * - h_in, s_in, l_in non-NULL with length >= n
 * - r_out, g_out, b_out non-NULL, non-aliasing, each length >= n
 */
void colorbuddy_rattle_hsl_to_rgb_base(
    const double *h_ptr, size_t h_len,
    const double *s_ptr, size_t s_len,
    const double *l_ptr, size_t l_len,
    double *r_out_ptr, size_t r_out_len,
    double *g_out_ptr, size_t g_out_len,
    double *b_out_ptr, size_t b_out_len,
    size_t n);

void colorbuddy_rattle_hsl_to_rgb_opt(
    const double *h_ptr, size_t h_len,
    const double *s_ptr, size_t s_len,
    const double *l_ptr, size_t l_len,
    double *r_out_ptr, size_t r_out_len,
    double *g_out_ptr, size_t g_out_len,
    double *b_out_ptr, size_t b_out_len,
    size_t n);

/*
 * Preconditions for rgb_to_hsl_{base,opt}:
 * - n <= 65536
 * - r_in, g_in, b_in non-NULL with length >= n
 * - h_out, s_out, l_out non-NULL, non-aliasing, each length >= n
 */
void colorbuddy_rattle_rgb_to_hsl_base(
    const double *r_ptr, size_t r_len,
    const double *g_ptr, size_t g_len,
    const double *b_ptr, size_t b_len,
    double *h_out_ptr, size_t h_out_len,
    double *s_out_ptr, size_t s_out_len,
    double *l_out_ptr, size_t l_out_len,
    size_t n);

void colorbuddy_rattle_rgb_to_hsl_opt(
    const double *r_ptr, size_t r_len,
    const double *g_ptr, size_t g_len,
    const double *b_ptr, size_t b_len,
    double *h_out_ptr, size_t h_out_len,
    double *s_out_ptr, size_t s_out_len,
    double *l_out_ptr, size_t l_out_len,
    size_t n);

/*
 * Preconditions for rgb_rms_average_{base,opt}:
 * - n <= 65536
 * - r1..b2 non-NULL with length >= n
 * - r_out, g_out, b_out non-NULL, non-aliasing, each length >= n
 */
void colorbuddy_rattle_rgb_rms_average_base(
    const double *r1_ptr, size_t r1_len,
    const double *g1_ptr, size_t g1_len,
    const double *b1_ptr, size_t b1_len,
    const double *r2_ptr, size_t r2_len,
    const double *g2_ptr, size_t g2_len,
    const double *b2_ptr, size_t b2_len,
    double *r_out_ptr, size_t r_out_len,
    double *g_out_ptr, size_t g_out_len,
    double *b_out_ptr, size_t b_out_len,
    size_t n);

void colorbuddy_rattle_rgb_rms_average_opt(
    const double *r1_ptr, size_t r1_len,
    const double *g1_ptr, size_t g1_len,
    const double *b1_ptr, size_t b1_len,
    const double *r2_ptr, size_t r2_len,
    const double *g2_ptr, size_t g2_len,
    const double *b2_ptr, size_t b2_len,
    double *r_out_ptr, size_t r_out_len,
    double *g_out_ptr, size_t g_out_len,
    double *b_out_ptr, size_t b_out_len,
    size_t n);

#ifdef __cplusplus
}
#endif

#endif /* COLORBUDDY_RATTLE_H */
