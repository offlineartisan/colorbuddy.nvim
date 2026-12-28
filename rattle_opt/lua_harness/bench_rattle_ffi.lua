-- Pinned CPU-0 interleaved multi-arm benchmark for colorbuddy.nvim.
-- Compares `upstream-shipped` vs `native-backport` (on both `nvim --headless` and `luajit`),
-- plus `rattle-base` FFI and `rattle-opt` FFI (`libcolorbuddy_rattle.so`) on identical inputs.
--
-- Usage:
--   nvim --headless --noplugin -l rattle_opt/lua_harness/bench_rattle_ffi.lua <up_lua_dir> <opt_lua_dir> <so_path>
--   luajit rattle_opt/lua_harness/bench_rattle_ffi.lua <up_lua_dir> <opt_lua_dir> <so_path>

local ffi = require("ffi")
local is_nvim = (vim ~= nil and vim.uv ~= nil)

local hrtime
if is_nvim then
  hrtime = vim.uv.hrtime
else
  ffi.cdef([[
    struct timespec { long tv_sec; long tv_nsec; };
    int clock_gettime(int clk_id, struct timespec *tp);
  ]])
  local ts = ffi.new("struct timespec")
  hrtime = function()
    ffi.C.clock_gettime(1, ts)
    return tonumber(ts.tv_sec) * 1e9 + tonumber(ts.tv_nsec)
  end
end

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

local up_dir = assert(arg[1], "missing upstream lua dir")
local opt_dir = assert(arg[2], "missing backport lua dir")
local so_path = assert(arg[3], "missing libcolorbuddy_rattle.so path")
local lib = ffi.load(so_path)

-- Load an isolated copy of colorbuddy modules from a directory
local function load_suite(dir)
  local saved = {}
  for k, v in pairs(package.loaded) do
    if k:match("^colorbuddy") then
      saved[k] = v
      package.loaded[k] = nil
    end
  end
  local old_path = package.path
  package.path = dir .. "/?.lua;" .. dir .. "/?/init.lua;" .. old_path
  local suite = {
    util = require("colorbuddy.util"),
    RGB = require("colorbuddy.data.rgb"),
    HSL = require("colorbuddy.data.hsl"),
    modifiers = require("colorbuddy.modifiers").modifiers,
  }
  if is_nvim then
    suite.color = require("colorbuddy.color")
    suite.group = require("colorbuddy.group")
    suite.style = require("colorbuddy.style")
  end
  suite._loaded = {}
  for k, v in pairs(package.loaded) do
    if k:match("^colorbuddy") then
      suite._loaded[k] = v
      package.loaded[k] = nil
    end
  end
  package.path = old_path
  for k, v in pairs(saved) do
    package.loaded[k] = v
  end
  return suite
end

local function activate_loaded(suite)
  for k, v in pairs(suite._loaded) do
    package.loaded[k] = v
  end
end

local UP = load_suite(up_dir)
local OPT = load_suite(opt_dir)
-- Keep UP's modules in package.loaded so upstream's runtime `require("colorbuddy.data.rgb")` resolves to UP.RGB
activate_loaded(UP)

-- Deterministic realistic palette workload (64 colors: gruvbuddy + plugins + diverse RGB cube)
local hexes = {
  "#000000", "#ffffff", "#111111", "#282a2e", "#373b41", "#969896",
  "#b4b7b4", "#c5c8c6", "#e0e0e0", "#f2e5bc", "#cc6666", "#fef601",
  "#99cc99", "#f8fe7a", "#81a2be", "#8ec07c", "#8abeb7", "#8e6fbd",
  "#b294bb", "#de935f", "#a3685a", "#698b69", "#15293E", "#012549",
  "#325abd", "#d47d7d", "#f0c674", "#1d1f21", "#aabbcc", "#ffccff",
  "#d72819", "#33423e", "#3e4a47", "#3f0001", "#24282f", "#018080",
  "#ebdbb2", "#f4d88c", "#83efef", "#ff0000", "#00ff00", "#0000ff",
  "#ffff00", "#00ffff", "#ff00ff", "#808080", "#404040", "#c0c0c0",
  "#2e3440", "#3b4252", "#434c5e", "#4c566a", "#d8dee9", "#e5e9f0",
  "#eceff4", "#8fbcbb", "#88c0d0", "#81a1c1", "#5e81ac", "#bf616a",
  "#d08770", "#ebcb8b", "#a3be8c", "#b48ead",
}
local N = #hexes
local hex_packed = table.concat(hexes)
local hex_ptr = ffi.cast("const uint8_t *", hex_packed)

-- Prebuild RGB and HSL objects for each suite + FFI arrays
local up_rgbs, opt_rgbs = {}, {}
local up_hsls, opt_hsls = {}, {}
local r_arr, g_arr, b_arr = ffi.new("double[?]", N), ffi.new("double[?]", N), ffi.new("double[?]", N)
local h_arr, s_arr, l_arr = ffi.new("double[?]", N), ffi.new("double[?]", N), ffi.new("double[?]", N)
local r2_arr, g2_arr, b2_arr = ffi.new("double[?]", N), ffi.new("double[?]", N), ffi.new("double[?]", N)
local ro_arr, go_arr, bo_arr = ffi.new("double[?]", N), ffi.new("double[?]", N), ffi.new("double[?]", N)
local out_hex = ffi.new("uint8_t[?]", 7 * N)

for i = 1, N do
  up_rgbs[i] = UP.RGB:from_string(hexes[i])
  opt_rgbs[i] = OPT.RGB:from_string(hexes[i])
  up_hsls[i] = UP.HSL:from_rgb(up_rgbs[i])
  opt_hsls[i] = OPT.HSL:from_rgb(opt_rgbs[i])
  r_arr[i - 1], g_arr[i - 1], b_arr[i - 1] = up_rgbs[i].r, up_rgbs[i].g, up_rgbs[i].b
  h_arr[i - 1], s_arr[i - 1], l_arr[i - 1] = up_hsls[i].H, up_hsls[i].S, up_hsls[i].L
end
for i = 1, N do
  local j = ((i + 15) % N) + 1
  r2_arr[i - 1], g2_arr[i - 1], b2_arr[i - 1] = up_rgbs[j].r, up_rgbs[j].g, up_rgbs[j].b
end

local ROUNDS = 25
local WARMUP = 5

local function median(t)
  table.sort(t)
  return t[math.floor(#t / 2) + 1]
end

local function bench_interleaved(label, iters, arms)
  -- Warm up all arms
  for _ = 1, WARMUP do
    for _, arm in ipairs(arms) do
      for _ = 1, math.max(1, math.floor(iters / 10)) do
        arm.fn()
      end
    end
  end

  local times = {}
  for a = 1, #arms do times[a] = {} end

  for r = 1, ROUNDS do
    -- Interleave order across rounds
    for k = 0, #arms - 1 do
      local idx = ((r + k) % #arms) + 1
      local fn = arms[idx].fn
      local t0 = hrtime()
      for _ = 1, iters do
        fn()
      end
      local dt_us = (hrtime() - t0) / 1e3 / iters
      times[idx][r] = dt_us
    end
  end

  local up_med = median(times[1])
  local parts = { string.format("%-28s", label) }
  for a = 1, #arms do
    local m = median(times[a])
    local sp = up_med / m
    parts[#parts + 1] = string.format("%s=%7.3f us (%5.2fx)", arms[a].name, m, sp)
  end
  print(table.concat(parts, " | "))
end

print(string.format("=== Runtime: %s | N=%d colors | %d interleaved rounds ===",
  is_nvim and ("nvim " .. tostring(vim.version()) .. " / " .. jit.version) or jit.version,
  N, ROUNDS))

local sink = 0
local str_byte = string.byte

bench_interleaved("RGB:from_string (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do local c = UP.RGB:from_string(hexes[i]); a = a + c.r + c.g + c.b end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do local c = OPT.RGB:from_string(hexes[i]); a = a + c.r + c.g + c.b end; sink = sink + a end },
  { name = "rt_base", fn = function() lib.colorbuddy_rattle_hex_parse_rgb_base(hex_ptr, 7 * N, ro_arr, N, go_arr, N, bo_arr, N, N); sink = sink + ro_arr[0] end },
  { name = "rt_opt", fn = function() lib.colorbuddy_rattle_hex_parse_rgb_opt(hex_ptr, 7 * N, ro_arr, N, go_arr, N, bo_arr, N, N); sink = sink + ro_arr[0] end },
})

bench_interleaved("RGB:from_hsl (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do local c = UP.RGB:from_hsl(up_hsls[i]); a = a + c.r + c.g + c.b end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do local c = OPT.RGB:from_hsl(opt_hsls[i]); a = a + c.r + c.g + c.b end; sink = sink + a end },
  { name = "rt_base", fn = function() lib.colorbuddy_rattle_hsl_to_rgb_base(h_arr, N, s_arr, N, l_arr, N, ro_arr, N, go_arr, N, bo_arr, N, N); sink = sink + ro_arr[0] end },
  { name = "rt_opt", fn = function() lib.colorbuddy_rattle_hsl_to_rgb_opt(h_arr, N, s_arr, N, l_arr, N, ro_arr, N, go_arr, N, bo_arr, N, N); sink = sink + ro_arr[0] end },
})

bench_interleaved("RGB:to_vim (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do a = a + str_byte(up_rgbs[i]:to_vim(), 7) end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do a = a + str_byte(opt_rgbs[i]:to_vim(), 7) end; sink = sink + a end },
  { name = "rt_base", fn = function() lib.colorbuddy_rattle_rgb_to_hex_base(r_arr, N, g_arr, N, b_arr, N, out_hex, 7 * N, N); sink = sink + out_hex[6] end },
  { name = "rt_opt", fn = function() lib.colorbuddy_rattle_rgb_to_hex_opt(r_arr, N, g_arr, N, b_arr, N, out_hex, 7 * N, N); sink = sink + out_hex[6] end },
})

bench_interleaved("HSL:from_rgb (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do local c = UP.HSL:from_rgb(up_rgbs[i]); a = a + c.H + c.S + c.L end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do local c = OPT.HSL:from_rgb(opt_rgbs[i]); a = a + c.H + c.S + c.L end; sink = sink + a end },
  { name = "rt_base", fn = function() lib.colorbuddy_rattle_rgb_to_hsl_base(r_arr, N, g_arr, N, b_arr, N, ro_arr, N, go_arr, N, bo_arr, N, N); sink = sink + ro_arr[0] end },
  { name = "rt_opt", fn = function() lib.colorbuddy_rattle_rgb_to_hsl_opt(r_arr, N, g_arr, N, b_arr, N, ro_arr, N, go_arr, N, bo_arr, N, N); sink = sink + ro_arr[0] end },
})

bench_interleaved("HSL:from_vim (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do local c = UP.HSL:from_vim(hexes[i]); a = a + c.H + c.S + c.L end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do local c = OPT.HSL:from_vim(hexes[i]); a = a + c.H + c.S + c.L end; sink = sink + a end },
})

bench_interleaved("HSL:to_vim (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do a = a + str_byte(up_hsls[i]:to_vim(), 7) end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do a = a + str_byte(opt_hsls[i]:to_vim(), 7) end; sink = sink + a end },
})

bench_interleaved("util.rgb_string_to_hsl (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do local h, s, l = UP.util.rgb_string_to_hsl(hexes[i]); a = a + h + s + l end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do local h, s, l = OPT.util.rgb_string_to_hsl(hexes[i]); a = a + h + s + l end; sink = sink + a end },
})

bench_interleaved("util.hsl_to_rgb_string (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do a = a + str_byte(UP.util.hsl_to_rgb_string(up_hsls[i].H, up_hsls[i].S, up_hsls[i].L), 7) end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do a = a + str_byte(OPT.util.hsl_to_rgb_string(opt_hsls[i].H, opt_hsls[i].S, opt_hsls[i].L), 7) end; sink = sink + a end },
})

bench_interleaved("modifiers.average (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do local j = ((i + 15) % N) + 1; local c = UP.modifiers.average(up_hsls[i], up_hsls[j]); a = a + c.L end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do local j = ((i + 15) % N) + 1; local c = OPT.modifiers.average(opt_hsls[i], opt_hsls[j]); a = a + c.L end; sink = sink + a end },
  { name = "rt_base", fn = function() lib.colorbuddy_rattle_rgb_rms_average_base(r_arr, N, g_arr, N, b_arr, N, r2_arr, N, g2_arr, N, b2_arr, N, ro_arr, N, go_arr, N, bo_arr, N, N); sink = sink + ro_arr[0] end },
  { name = "rt_opt", fn = function() lib.colorbuddy_rattle_rgb_rms_average_opt(r_arr, N, g_arr, N, b_arr, N, r2_arr, N, g2_arr, N, b2_arr, N, ro_arr, N, go_arr, N, bo_arr, N, N); sink = sink + ro_arr[0] end },
})

bench_interleaved("modifiers.negative (64)", 400, {
  { name = "up", fn = function() local a = 0; for i = 1, N do local c = UP.modifiers.negative(up_hsls[i]); a = a + c.L end; sink = sink + a end },
  { name = "opt", fn = function() local a = 0; for i = 1, N do local c = OPT.modifiers.negative(opt_hsls[i]); a = a + c.L end; sink = sink + a end },
})

if is_nvim then
  UP.color._clear_colors()
  OPT.color._clear_colors()
  local up_c1 = UP.color.Color.new("m1", "#888888")
  local up_c2 = UP.color.Color.new("m2", "#15293E")
  local opt_c1 = OPT.color.Color.new("m1", "#888888")
  local opt_c2 = OPT.color.Color.new("m2", "#15293E")
  local up_h1 = up_c1:to_hsl()
  local opt_h1 = opt_c1:to_hsl()

  bench_interleaved("modifiers.add+sub (32)", 400, {
    { name = "up", fn = function() local a = 0; for _ = 1, 16 do a = a + UP.modifiers.add(up_h1, up_c2, 0.5).L + UP.modifiers.subtract(up_h1, up_c2, 0.5).L end; sink = sink + a end },
    { name = "opt", fn = function() local a = 0; for _ = 1, 16 do a = a + OPT.modifiers.add(opt_h1, opt_c2, 0.5).L + OPT.modifiers.subtract(opt_h1, opt_c2, 0.5).L end; sink = sink + a end },
  })

  local function run_theme_palette(S)
    S.color._clear_colors()
    local Color = S.color.Color
    local c = S.color.colors
    Color.new("none")
    for i = 1, 24 do
      Color.new("c" .. i, hexes[i])
    end
    local derived = {
      c.c10:light(),
      c.c11:dark(),
      c.c12:light(0.05),
      c.c13:dark(0.3),
      c.c14:saturate(0.2),
      c.c15:light():light(),
      c.c16:dark(0.1),
      c.c17:light():dark(0.05),
      c.c18 + c.c19,
      c.c20 - c.c21,
    }
    local acc = 0
    for i = 1, 24 do
      acc = acc + str_byte(c["c" .. i]:to_vim(), 7)
    end
    for i = 1, #derived do
      acc = acc + str_byte(derived[i]:to_vim(), 7)
    end
    return acc
  end

  bench_interleaved("Theme palette+mods+to_vim", 100, {
    { name = "up", fn = function() sink = sink + run_theme_palette(UP) end },
    { name = "opt", fn = function() sink = sink + run_theme_palette(OPT) end },
  })
end
if sink == -1 then print(sink) end
