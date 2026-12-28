-- Deterministic oracle freeze & baseline benchmark for colorbuddy.nvim.
-- Runs under `nvim --headless --noplugin --cmd "set rtp+=." -l rattle_opt/scripts/freeze_oracle.lua`
-- or standalone `LUA_PATH="lua/?.lua;lua/?/init.lua;;" luajit rattle_opt/scripts/freeze_oracle.lua`.

local is_nvim = (vim ~= nil and vim.uv ~= nil)
local hrtime
if is_nvim then
  hrtime = vim.uv.hrtime
else
  local ffi = require("ffi")
  ffi.cdef([[
    struct timespec { long tv_sec; long tv_nsec; };
    int clock_gettime(int clk_id, struct timespec *tp);
  ]])
  local ts = ffi.new("struct timespec")
  hrtime = function()
    ffi.C.clock_gettime(1, ts) -- CLOCK_MONOTONIC
    return tonumber(ts.tv_sec) * 1e9 + tonumber(ts.tv_nsec)
  end
end

local RGB = require("colorbuddy.data.rgb")
local HSL = require("colorbuddy.data.hsl")
local util = require("colorbuddy.util")
local modifiers = require("colorbuddy.modifiers").modifiers

-- Build deterministic test corpus:
-- 1. All 256 gray levels #000000 .. #ffffff
-- 2. Full 16x16x16 RGB cube grid (4096 colors, step 17)
-- 3. Gruvbuddy + plugins theme palette + edge cases
local hex_corpus = {}
for i = 0, 255 do
  hex_corpus[#hex_corpus + 1] = string.format("#%02x%02x%02x", i, i, i)
end
for r = 0, 255, 17 do
  for g = 0, 255, 17 do
    for b = 0, 255, 17 do
      hex_corpus[#hex_corpus + 1] = string.format("#%02x%02x%02x", r, g, b)
    end
  end
end
-- Mixed case hex inputs
local extra_hex = {
  "#15293E", "#012549", "#E0E0E0", "#F2E5BC", "#CC6666", "#FEF601",
  "#99CC99", "#F8FE7A", "#81A2BE", "#8EC07C", "#8ABEB7", "#8E6FBD",
  "#B294BB", "#DE935F", "#A3685A", "#698B69", "#325ABD", "#D47D7D",
  "#F0C674", "#1D1F21", "#AABBCC", "#FFCCFF", "#D72819", "#018080",
}
for _, h in ipairs(extra_hex) do
  hex_corpus[#hex_corpus + 1] = h
end

local mode = arg[1] or "oracle"
local out_path = arg[2]

if mode == "oracle" then
  local lines = {}
  local function emit(s)
    lines[#lines + 1] = s
  end

  -- 1. RGB:from_string, HSL:from_rgb, RGB:from_hsl, RGB:to_vim, HSL:from_vim, HSL:to_vim
  for i = 1, #hex_corpus do
    local hx = hex_corpus[i]
    local rgb = RGB:from_string(hx)
    local hsl = HSL:from_rgb(rgb)
    local rgb2 = RGB:from_hsl(hsl)
    local vim1 = rgb:to_vim()
    local vim2 = rgb2:to_vim()
    local hsl2 = HSL:from_vim(hx)
    local vim3 = hsl2:to_vim()
    local uh, us, ul = util.rgb_string_to_hsl(hx)
    local ur, ug, ub = util.hsl_to_rgb(hsl.H, hsl.S, hsl.L)
    local ustr = util.hsl_to_rgb_string(hsl.H, hsl.S, hsl.L)
    emit(string.format(
      "C%d %s | %.17g %.17g %.17g | %.17g %.17g %.17g | %.17g %.17g %.17g | %s %s %s | %.17g %.17g %.17g | %.17g %.17g %.17g | %s",
      i, hx,
      rgb.r, rgb.g, rgb.b,
      hsl.H, hsl.S, hsl.L,
      rgb2.r, rgb2.g, rgb2.b,
      vim1, vim2, vim3,
      uh, us, ul,
      ur, ug, ub,
      ustr
    ))
  end

  -- 2. Edge-case HSL -> RGB (hue boundaries 0, 60, 120, 180, 240, 300, 360, s=0, l=0/0.5/1)
  local edge_h = { 0, 15, 59.9999, 60, 60.0001, 120, 180, 240, 300, 359.5, 360 }
  local edge_s = { 0, 0.25, 0.5, 0.75, 1 }
  local edge_l = { 0, 0.25, 0.5, 0.75, 1 }
  local idx = 0
  for _, h in ipairs(edge_h) do
    for _, s in ipairs(edge_s) do
      for _, l in ipairs(edge_l) do
        idx = idx + 1
        local hsl = HSL:new(h, s, l)
        local rgb = RGB:from_hsl(hsl)
        local ur, ug, ub = util.hsl_to_rgb(h, s, l)
        emit(string.format(
          "E%d %.17g %.17g %.17g | %.17g %.17g %.17g | %s | %.17g %.17g %.17g",
          idx, hsl.H, hsl.S, hsl.L,
          rgb.r, rgb.g, rgb.b, rgb:to_vim(),
          ur, ug, ub
        ))
      end
    end
  end

  -- 3. Modifiers (dark, light, saturate, negative, complement, average)
  for i = 1, 200 do
    local h1 = HSL:from_vim(hex_corpus[i])
    local h2 = HSL:from_vim(hex_corpus[i + 100])
    local d = modifiers.dark(h1)
    local d2 = modifiers.dark(h1, 0.25)
    local lt = modifiers.light(h1)
    local sat = modifiers.saturate(h1, 0.2)
    local neg = modifiers.negative(h1)
    local cmp = modifiers.complement(h1)
    local avg = modifiers.average(h1, h2)
    emit(string.format(
      "M%d | %s %s %s %s %s %s | %s | %.17g %.17g %.17g",
      i,
      d:to_vim(), d2:to_vim(), lt:to_vim(), sat:to_vim(), neg:to_vim(), cmp:to_vim(),
      avg:to_vim(), avg.H, avg.S, avg.L
    ))
  end

  -- 4. Neovim-only Color + modifiers.add/subtract + Color:to_hsl/to_vim
  if is_nvim then
    local color_mod = require("colorbuddy.color")
    local Color = color_mod.Color
    color_mod._clear_colors()
    local c1 = Color.new("ora1", "#888888")
    local c2 = Color.new("ora2", "#15293E")
    local c3 = Color.new("ora3", "#f0c674")
    local c1_d = c1:dark()
    local c1_dl = c1_d:light(0.05)
    local c2_l = c2:light(0.15)
    local c3_s = c3:saturate(0.2)
    local c_add = c1 + c2
    local c_sub = c3 - c2
    local m_add = modifiers.add(c1:to_hsl(), c2, 0.37)
    local m_sub = modifiers.subtract(c3:to_hsl(), c2, 0.42)
    emit(string.format(
      "N1 | %s %s %s %s %s %s %s | %s %s",
      c1:to_vim(), c1_d:to_vim(), c1_dl:to_vim(), c2_l:to_vim(), c3_s:to_vim(),
      c_add:to_vim(), c_sub:to_vim(),
      m_add:to_vim(), m_sub:to_vim()
    ))
  end

  local content = table.concat(lines, "\n") .. "\n"
  if out_path then
    local f = assert(io.open(out_path, "wb"))
    f:write(content)
    f:close()
    print(string.format("Wrote %d oracle lines (%d bytes) to %s", #lines, #content, out_path))
  else
    io.write(content)
  end
end
