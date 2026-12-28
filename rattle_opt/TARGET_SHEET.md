# Target Sheet: `tjdevries/colorbuddy.nvim`

## 1. Repository & Upstream Policy

- **Upstream URL:** `https://github.com/tjdevries/colorbuddy.nvim`
- **Fork URL:** `https://github.com/offlineartisan/colorbuddy.nvim`
- **Base commit:** `8b96858` (`upstream/master`)
- **PR base branch:** `master`
- **License audit:**
  - Root `LICENSE`: MIT License (`Copyright (c) 2017 TJ DeVries`).
  - File headers across `lua/colorbuddy/**/*.lua`: no copyleft headers; `lua/colorbuddy/util.lua` notes inspiration from `yuri/lua-colors` (MIT).
  - Effective license: **Permissive (MIT)** across root and all target files. `rattle-opt` may be published on our fork for public proof links.
- **Contribution / AI policy:** No `CONTRIBUTING.md`, no `.github/PULL_REQUEST_TEMPLATE.md`, no `.github/workflows/`, no AI policy restricting AI-assisted PRs.
- **Formatting & linting config:**
  - `stylua.toml`: `column_width = 120`, `indent_type = "Spaces"`, `indent_width = 2`.
  - `.luacheckrc`: declares busted globals (`describe`, `it`, `assert`, `before_each`, `after_each`).
  - `Makefile`: `nvim --headless --noplugin -u scripts/minimal_init.vim -c "PlenaryBustedDirectory lua/tests/ { minimal_init = './scripts/minimal_init.vim' }"`.
- **Coding conventions:**
  - Lua 5.1 / LuaJIT 2.1 (Neovim >= 0.9 runtime).
  - 2-space indentation, double-quoted strings, `local M = {}` module exports, `assert(...)` validation on constructors.
  - `unpack` (Lua 5.1/LuaJIT global) used directly in `color.lua`; `bit` (LuaJIT built-in) detected via `pcall(require, "bit")` in `util.lua`.
- **Work in flight (open & recent PRs):**
  - **Open PR #52** (`fix(err_msg): Clear assert of RGB:from_string`): modifies line 29 of `lua/colorbuddy/data/rgb.lua` (`assert(str:len() == 7, ...)`). **Action:** Do not modify lines 28–29 of `lua/colorbuddy/data/rgb.lua` so our PR has zero merge conflict with PR #52.
  - Recent merged PRs (#48, #47, #46, #45, #38): docs, Nvim color name updates, colorbuddy 2.0 refactor.

## 2. Intended Execution Environments & Build Matrix

| Target / Preset | Hot-Path Backend | Runtime / Arch | Default FP Contraction | Stack Constraints | Verification Method |
|---|---|---|---|---|---|
| Neovim >= 0.9 Linux x86-64 (default shipped) | Pure LuaJIT 2.1 (`nvim --headless`) | NVIM v0.12.6 / LuaJIT 2.1.1795877850 (`x86_64`) | IEEE-754 binary64 (LuaJIT x86-64 SSE2, no FMA) | LuaJIT VM stack (no deep recursion) | **Run** (native + pinned CPU-0) |
| Standalone LuaJIT 2.1 Linux x86-64 | Pure LuaJIT 2.1 (`luajit`) + FFI oracle | LuaJIT 2.1.1795877850 (`x86_64`) | IEEE-754 binary64 (SSE2, no FMA) | LuaJIT VM stack | **Run** (native + FFI + pinned CPU-0) |
| Lua 5.5 (standard interpreter, non-Neovim data modules) | Pure Lua (`lua`) | Lua 5.5 (`x86_64`) | IEEE-754 binary64 | Lua VM stack | **Run** (data/util parity check) |
| Neovim macOS ARM64 / Windows | Pure LuaJIT 2.1 | ARM64 / x86-64 | IEEE-754 binary64 | LuaJIT VM stack | **Not tested** (no remote Mac reachable) |

## 3. Configuration Options

| Option | Default | Effect on output | Effect on speed or memory | Upstream tests that build it |
|---|---|---|---|---|
| `opts.disable_defaults` in `colorbuddy.colorscheme` | `false` | Loads `lua/colorbuddy/plugins/init.lua` (~100 default highlight groups) | Controls startup group/color count | `colors/gruvbuddy.lua`, `lua/colorbuddy/plugins/init.lua` |
| `bit` module availability (`util.toHex`) | Available on LuaJIT/Neovim | None (both paths produce identical lowercase hex) | `bit.tohex` vs pure-Lua fallback | `lua/tests/hex_spec.lua` |
| `log.level` (`lua/colorbuddy/log.lua`) | `"info"` | Prints `[DEBUG]` when `"debug"` | `log.debug` called on every `Color.new` / `Group.update` | All specs run with `"info"` |

## 4. Shipped-Build Impact Truth Table

| File | Shipped Callers | Executed on Default Neovim Load? |
|---|---|---|
| `lua/colorbuddy/data/rgb.lua` | `HSL:from_vim`, `HSL:to_vim`, `Color:to_vim`, `modifiers.*`, user themes | **Yes** (every color creation, modifier, and highlight group apply) |
| `lua/colorbuddy/data/hsl.lua` | `Color.new`, `Color:to_hsl`, `modifiers.*`, user themes | **Yes** |
| `lua/colorbuddy/modifiers.lua` | `Color` modifier chains (`:light()`, `:dark()`, `:saturate()`, `+`, `-`, `average`, `negative`, `complement`) | **Yes** |
| `lua/colorbuddy/color.lua` | `Color.new`, `Color:to_hsl`, `Color:to_vim`, `mt_color.__index`, `Group:apply` | **Yes** |
| `lua/colorbuddy/util.lua` | `RGB`, `HSL`, `modifiers`, `color`, `style`, external callers | **Yes** |

## 5. Numerical & API Contract

- **Two references:**
  1. **Previous implementation (compatibility):** frozen upstream `colorbuddy.nvim` (`8b96858`) outputs captured under `nvim --headless` and `luajit` across all 256 gray levels, a 4,096-point RGB cube grid (`step = 17`), 4,096 HSL samples, all gruvbuddy/plugin theme colors, edge cases (`#000000`, `#ffffff`, `H = 0/60/120/180/240/300/360`, `S = 0/1`, `L = 0/0.5/1`), and modifier chains.
  2. **Independent reference (accuracy):** Python `decimal` (50-digit precision) and standard CSS/W3C RGB↔HSL and RMS channel average definitions computed independently of both upstream and Rattle code.
- **Regime B (`0 ULP` bit-exact IEEE-754 binary64 + byte-exact `#RRGGBB`):**
  - `RGB:from_string`, `RGB:from_hsl`, `RGB:to_vim`
  - `HSL:from_rgb`, `HSL:from_vim`, `HSL:to_vim`
  - `util.rgb_string_to_hsl`, `util.rgb_to_hsl`, `util.hsl_to_rgb`, `util.hsl_to_rgb_string`
  - `modifiers.dark`, `modifiers.light`, `modifiers.saturate`, `modifiers.add`, `modifiers.subtract`, `modifiers.negative`, `modifiers.complement`
  - `Color:to_hsl`, `Color:to_vim`
- **Regime C (`<= 1 ULP` in `f64`, `0` 8-bit `#RRGGBB` diffs across all 65,536 channel pairs):**
  - `modifiers.average`: replacing `^ (1 / 2)` (`pow(x, 0.5)`) with IEEE-754 correctly rounded `math.sqrt` matches Rattle `sqrt64` to `0 ULP` and differs from glibc `pow(x, 0.5)` by at most `1 ULP` (`1.11e-16`) on 72 of 65,536 `(i/255, j/255)` pairs, with `0` differences in rounded 8-bit `#RRGGBB` output.

## 6. Memory & Stack Budget

- LuaJIT pure-Lua functions allocate no C stack buffers; optimization strictly **reduces** per-call Lua GC heap allocations (eliminating per-call closures in `RGB:from_hsl`, `util.hsl_to_rgb`, `modifiers.add/subtract`, `mt_color.__index`, empty-table `{}` allocation in `modifiers.dark`, throwaway `RGB` tables in `HSL:to_vim`/`Color:to_vim`/`modifiers.*`, substring allocations in `RGB:from_string`/`util.rgb_string_to_hsl`, and temporary tables in `Color:to_hsl` / `apply_modifiers`).
- Static module-scope lookup tables: `HEX_NIBBLE` (256 entries), `BYTE_TO_NORM` (256 entries), `HEX_BYTE` (256 entries) — under ~8 KB total per Neovim process.

## 7. Role of Rattle on Each Target

- **x86-64 Linux (`rattle_opt/` on branch `rattle-opt`):** Proved `#![total]`, `proved = True`, 0-axiom Rattle kernels (`colorbuddy_base`, `colorbuddy_opt`, `colorbuddy_bridge` -> `libcolorbuddy_rattle.so`) establishing exact mathematical/IEEE-754 equivalence of hex LUT decoding, hex LUT encoding, hoisted `hue_to_rgb` with precomputed `q - p`, `rgb_to_hsl`, and `rgb_rms_average`, verified directly from LuaJIT via `ffi.load`.
- **Shipped upstream (`master` PR branch):** Clean idiomatic pure Lua with zero Rattle, Bazel, or FFI dependencies; works identically on all Neovim platforms (Linux, macOS, Windows, x86-64, ARM64).
