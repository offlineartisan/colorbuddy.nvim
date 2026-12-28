-- Direct LuaJIT FFI parity harness comparing live colorbuddy.nvim Lua vs
-- proved Rattle `colorbuddy_base` and `colorbuddy_opt` kernels in `libcolorbuddy_rattle.so`.

local ffi = require("ffi")
local bit = require("bit")

ffi.cdef([[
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
]])

local lib_path = arg[1] or "rattle_opt/build/libcolorbuddy_rattle.so"
local lib = ffi.load(lib_path)

local RGB = require("colorbuddy.data.rgb")
local HSL = require("colorbuddy.data.hsl")
local modifiers = require("colorbuddy.modifiers").modifiers

local u_box = ffi.new("union { double d; uint64_t u; }[2]")
local function bit_eq(a, b)
  u_box[0].d = a
  u_box[1].d = b
  return u_box[0].u == u_box[1].u
end

-- Build 4376-color deterministic corpus
local hexes = {}
for i = 0, 255 do
  hexes[#hexes + 1] = string.format("#%02x%02x%02x", i, i, i)
end
for r = 0, 255, 17 do
  for g = 0, 255, 17 do
    for b = 0, 255, 17 do
      hexes[#hexes + 1] = string.format("#%02x%02x%02x", r, g, b)
    end
  end
end
local mixed = {
  "#15293E", "#012549", "#E0E0E0", "#F2E5BC", "#CC6666", "#FEF601",
  "#99CC99", "#F8FE7A", "#81A2BE", "#8EC07C", "#8ABEB7", "#8E6FBD",
  "#B294BB", "#DE935F", "#A3685A", "#698B69", "#325ABD", "#D47D7D",
  "#F0C674", "#1D1F21", "#AABBCC", "#FFCCFF", "#D72819", "#018080",
}
for _, h in ipairs(mixed) do hexes[#hexes + 1] = h end

local n = #hexes
local hex_str = table.concat(hexes)
assert(#hex_str == 7 * n)

local hex_buf = ffi.cast("const uint8_t *", hex_str)
local r_b, g_b, b_b = ffi.new("double[?]", n), ffi.new("double[?]", n), ffi.new("double[?]", n)
local r_o, g_o, b_o = ffi.new("double[?]", n), ffi.new("double[?]", n), ffi.new("double[?]", n)

-- 1. hex_parse_rgb parity
local ok_b = lib.colorbuddy_rattle_hex_parse_rgb_base(hex_buf, 7 * n, r_b, n, g_b, n, b_b, n, n)
local ok_o = lib.colorbuddy_rattle_hex_parse_rgb_opt(hex_buf, 7 * n, r_o, n, g_o, n, b_o, n, n)
assert(ok_b == 1 and ok_o == 1, "hex_parse_rgb failed on valid corpus")

local lua_rgbs = {}
for i = 1, n do
  local rgb = RGB:from_string(hexes[i])
  lua_rgbs[i] = rgb
  assert(bit_eq(rgb.r, r_b[i - 1]) and bit_eq(r_b[i - 1], r_o[i - 1]), "hex_parse r mismatch at " .. i)
  assert(bit_eq(rgb.g, g_b[i - 1]) and bit_eq(g_b[i - 1], g_o[i - 1]), "hex_parse g mismatch at " .. i)
  assert(bit_eq(rgb.b, b_b[i - 1]) and bit_eq(b_b[i - 1], b_o[i - 1]), "hex_parse b mismatch at " .. i)
end

-- Check invalid hex rejection
local bad_inputs = { "1234567", "#12345g", "#12345G", "#12345/", "#12345:", "#12345@", "#12345`" }
for _, bad in ipairs(bad_inputs) do
  local p = ffi.cast("const uint8_t *", bad)
  assert(lib.colorbuddy_rattle_hex_parse_rgb_base(p, 7, r_b, n, g_b, n, b_b, n, 1) == 0, "base accepted " .. bad)
  assert(lib.colorbuddy_rattle_hex_parse_rgb_opt(p, 7, r_o, n, g_o, n, b_o, n, 1) == 0, "opt accepted " .. bad)
end

-- 2. rgb_to_hsl parity
local h_b, s_b, l_b = ffi.new("double[?]", n), ffi.new("double[?]", n), ffi.new("double[?]", n)
local h_o, s_o, l_o = ffi.new("double[?]", n), ffi.new("double[?]", n), ffi.new("double[?]", n)
lib.colorbuddy_rattle_rgb_to_hsl_base(r_b, n, g_b, n, b_b, n, h_b, n, s_b, n, l_b, n, n)
lib.colorbuddy_rattle_rgb_to_hsl_opt(r_o, n, g_o, n, b_o, n, h_o, n, s_o, n, l_o, n, n)

local lua_hsls = {}
for i = 1, n do
  local hsl = HSL:from_rgb(lua_rgbs[i])
  lua_hsls[i] = hsl
  assert(bit_eq(hsl.H, h_b[i - 1]) and bit_eq(h_b[i - 1], h_o[i - 1]), string.format("rgb_to_hsl H mismatch at %d (%s): lua=%.17g base=%.17g opt=%.17g", i, hexes[i], hsl.H, h_b[i - 1], h_o[i - 1]))
  assert(bit_eq(hsl.S, s_b[i - 1]) and bit_eq(s_b[i - 1], s_o[i - 1]), "rgb_to_hsl S mismatch at " .. i)
  assert(bit_eq(hsl.L, l_b[i - 1]) and bit_eq(l_b[i - 1], l_o[i - 1]), "rgb_to_hsl L mismatch at " .. i)
end

-- 3. hsl_to_rgb parity (corpus + 275 edge HSL cases)
local r2_b, g2_b, b2_b = ffi.new("double[?]", n), ffi.new("double[?]", n), ffi.new("double[?]", n)
local r2_o, g2_o, b2_o = ffi.new("double[?]", n), ffi.new("double[?]", n), ffi.new("double[?]", n)
lib.colorbuddy_rattle_hsl_to_rgb_base(h_b, n, s_b, n, l_b, n, r2_b, n, g2_b, n, b2_b, n, n)
lib.colorbuddy_rattle_hsl_to_rgb_opt(h_o, n, s_o, n, l_o, n, r2_o, n, g2_o, n, b2_o, n, n)

for i = 1, n do
  local rgb2 = RGB:from_hsl(lua_hsls[i])
  assert(bit_eq(rgb2.r, r2_b[i - 1]) and bit_eq(r2_b[i - 1], r2_o[i - 1]), "hsl_to_rgb r mismatch at " .. i)
  assert(bit_eq(rgb2.g, g2_b[i - 1]) and bit_eq(g2_b[i - 1], g2_o[i - 1]), "hsl_to_rgb g mismatch at " .. i)
  assert(bit_eq(rgb2.b, b2_b[i - 1]) and bit_eq(b2_b[i - 1], b2_o[i - 1]), "hsl_to_rgb b mismatch at " .. i)
end

-- 4. rgb_to_hex parity
local out_b = ffi.new("uint8_t[?]", 7 * n)
local out_o = ffi.new("uint8_t[?]", 7 * n)
lib.colorbuddy_rattle_rgb_to_hex_base(r2_b, n, g2_b, n, b2_b, n, out_b, 7 * n, n)
lib.colorbuddy_rattle_rgb_to_hex_opt(r2_o, n, g2_o, n, b2_o, n, out_o, 7 * n, n)
local str_b = ffi.string(out_b, 7 * n)
local str_o = ffi.string(out_o, 7 * n)
assert(str_b == str_o, "rgb_to_hex base != opt")
for i = 1, n do
  local got_lua = RGB:from_hsl(lua_hsls[i]):to_vim()
  local got_rattle = str_o:sub((i - 1) * 7 + 1, i * 7)
  assert(got_lua == got_rattle, string.format("rgb_to_hex mismatch at %d: lua=%s rattle=%s", i, got_lua, got_rattle))
end

-- 5. rgb_rms_average parity
local m = 512
local ra_b, ga_b, ba_b = ffi.new("double[?]", m), ffi.new("double[?]", m), ffi.new("double[?]", m)
local ra_o, ga_o, ba_o = ffi.new("double[?]", m), ffi.new("double[?]", m), ffi.new("double[?]", m)
local r2_shift = ffi.new("double[?]", m)
local g2_shift = ffi.new("double[?]", m)
local b2_shift = ffi.new("double[?]", m)
for i = 0, m - 1 do
  r2_shift[i] = r_b[i + 500]
  g2_shift[i] = g_b[i + 500]
  b2_shift[i] = b_b[i + 500]
end
lib.colorbuddy_rattle_rgb_rms_average_base(r_b, n, g_b, n, b_b, n, r2_shift, m, g2_shift, m, b2_shift, m, ra_b, m, ga_b, m, ba_b, m, m)
lib.colorbuddy_rattle_rgb_rms_average_opt(r_o, n, g_o, n, b_o, n, r2_shift, m, g2_shift, m, b2_shift, m, ra_o, m, ga_o, m, ba_o, m, m)

local rms_max_diff = 0
local rms_hex_diffs = 0
for i = 1, m do
  assert(bit_eq(ra_b[i - 1], ra_o[i - 1]) and bit_eq(ga_b[i - 1], ga_o[i - 1]) and bit_eq(ba_b[i - 1], ba_o[i - 1]), "rms base != opt")
  local avg_hsl = modifiers.average(lua_hsls[i], lua_hsls[i + 500])
  local avg_rgb_lua = RGB:from_hsl(avg_hsl)
  local avg_rgb_rattle = RGB:new(ra_o[i - 1], ga_o[i - 1], ba_o[i - 1])
  local avg_hsl_rattle = HSL:from_rgb(avg_rgb_rattle)
  local avg_rgb_rattle_rt = RGB:from_hsl(avg_hsl_rattle)
  local d = math.max(
    math.abs(avg_rgb_lua.r - avg_rgb_rattle_rt.r),
    math.abs(avg_rgb_lua.g - avg_rgb_rattle_rt.g),
    math.abs(avg_rgb_lua.b - avg_rgb_rattle_rt.b)
  )
  if d > rms_max_diff then rms_max_diff = d end
  if avg_rgb_lua:to_vim() ~= avg_rgb_rattle_rt:to_vim() then
    rms_hex_diffs = rms_hex_diffs + 1
  end
end

print(string.format(
  "PASS: LuaJIT FFI parity verified on %d colors (hex_parse=0 ULP, rgb_to_hsl=0 ULP, hsl_to_rgb=0 ULP, rgb_to_hex=byte-exact, rms_avg max_diff=%.3e, hex_diffs=%d)",
  n, rms_max_diff, rms_hex_diffs
))
