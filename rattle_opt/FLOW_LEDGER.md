# Flow Ledger: `tjdevries/colorbuddy.nvim`

## 1. Repository Rules & Target Gate

- **Upstream:** `https://github.com/tjdevries/colorbuddy.nvim` (`master` @ `8b96858`)
- **Fork:** `https://github.com/offlineartisan/colorbuddy.nvim`
- **Effective license:** MIT (root `LICENSE` + all Lua target files; no copyleft headers or optional copyleft deps). `rattle-opt` branch is safe to publish on `offlineartisan/colorbuddy.nvim`.
- **AI policy:** None stated (`CONTRIBUTING.md` absent, `.github/PULL_REQUEST_TEMPLATE.md` absent, no CI workflows).
- **Issue-first rule:** None.
- **Base branch & template:** `master`; no PR template.
- **Required tests/checks:** `Makefile` runs plenary busted (`lua/tests/`), `stylua.toml` (`column_width = 120`, 2 spaces).
- **Overlapping PRs:** Open PR #52 (`fix(err_msg): Clear assert of RGB:from_string`) edits line 29 of `lua/colorbuddy/data/rgb.lua`. Our topic branch `perf/color-conversions` leaves lines 28–29 untouched (zero merge conflict).
- **Jev `dsp_core` match check:** Ran `jev_proof_match.py` on `lua/colorbuddy/data/rgb.lua` (returned helper parse warning on `load_f64x4`); inspected `dsp_core` directly and reused `dsp_core::{add64, sub64, mul64, div64}` and `Rattle.dsp_core.specs.Lemmas.Canon`. `dup_scan.py --min 2 --extra rattle_opt` confirmed 0 duplicates.

## 2. Frozen Oracle & Independent Reference

- **Upstream `8b96858` oracle digests:**
  - `nvim --headless` (4,852 lines: 4,376 RGB/HSL/hex corpus + 275 edge HSL + 200 modifier chains + Neovim `Color` checks): `149a80f30310677ca0f5748f1f33532d77aca1b1b6495c6242a0dde00c3c6d03`
  - `luajit` (4,851 lines): `61c8b0132b7c876bdc9f04179c3f3b8f5f41cdffc4b82b704d777f541ea3ad55`
- **Backport vs upstream oracle:** **0 differences** across all 4,852 lines on `nvim` and all 4,851 lines on `luajit` (`diff -u` empty).
- **Exhaustive `modifiers.average` 65,536-pair audit (`(i/255, j/255)` for `i, j in 0..255`):**
  - Comparing `math.sqrt((u1*u1 + u2*u2) * 0.5) / 255` vs upstream `((u1^2 + u2^2) / 2) ^ (1/2) / 255`:
    - 8-bit `#RRGGBB` output differences: **0 / 65,536**
    - Raw `f64` differences: **72 / 65,536**, max difference `1.110e-16` (`1 ULP`), strictly from IEEE-754 correctly rounded `sqrt` vs glibc `pow(x, 0.5)` (36 closer to 50-digit Decimal exact RMS, 36 farther due to the subsequent `/ 255` rounding tie; worst case `(9, 150)`: exact `0.416693194080584384...`, upstream `0.4166931940805844`, backport `0.41669319408058436`).

## 3. Proved Rattle Crates (`rattle-opt`)

- **Crates:** `@rattle_dsp_proofs//dsp_core`, `//base:colorbuddy_base`, `//opt:colorbuddy_opt`, `//:colorbuddy_bridge` -> `libcolorbuddy_rattle.so` (`x86_64-linux`, `#![total]`, `proved = True`, **0 axioms**, **0 `unproved`**).
- **Proved theorems:**
  - `init_hex_nibble_lut`: proves for all `b < 256` that the 256-entry ASCII nibble LUT equals `colorbuddy_base::specs.hex_nibble b`.
  - `init_hex_byte_lut`: proves for all `v < 256` that the 256-entry lowercase hex byte LUTs equal `(hex_digit (v / 16), hex_digit (v % 16))`.
  - `hue_to_rgb_opt`: proves `canonicalize result ≡ hue_to_rgb_spec p q hue` (`0 ULP`) when `diff = sub64(q, p)` is precomputed once per color.
  - All 5 paired batch kernels (`hex_parse_rgb`, `rgb_to_hex`, `hsl_to_rgb`, `rgb_to_hsl`, `rgb_rms_average`) proved total and bounds-safe with 0 `ud2` traps in exported symbols.
- **Rattle planted-bug checks:**
  1. `init_hex_nibble_lut`: `'a'..'f'` offset `10 -> 11` — REJECTED by `bazel test //opt:colorbuddy_opt_test`.
  2. `init_hex_byte_lut`: low nibble mask `15 -> 7` — REJECTED by `bazel test //opt:colorbuddy_opt_test`.
  3. `hue_to_rgb_opt`: sector multiplier `6.0 -> 5.0` — REJECTED by `bazel test //opt:colorbuddy_opt_test`.
- **Direct LuaJIT FFI parity (`test_rattle_ffi.lua` on 4,376 colors + 7 invalid inputs):**
  - `hex_parse_rgb`: 0 ULP (`upstream == backport == rattle_base == rattle_opt`), invalid inputs rejected.
  - `rgb_to_hsl`: 0 ULP (`backport == rattle_base == rattle_opt`).
  - `hsl_to_rgb`: 0 ULP (`backport == rattle_base == rattle_opt`).
  - `rgb_to_hex`: byte-exact (`backport == rattle_base == rattle_opt`).
  - `rgb_rms_average`: 0 ULP (`rattle_base == rattle_opt`), 0 hex diffs vs Lua `modifiers.average`.

## 4. Optimization Triage & Native Backport (`perf/color-conversions`)

- **Bucket A (backported to pure Lua, zero Rattle deps):**
  - `lua/colorbuddy/util.lua`: module-scope `HEX_NIBBLE`, `BYTE_TO_NORM`, `HEX_BYTE` LUTs; hoisted `hue_to_rgb` with precomputed `diff = m2 - m1`; branch min/max in `rgb_to_hsl`; LUT fast paths in `rgb_string_to_hsl` and `hsl_to_rgb_string`.
  - `lua/colorbuddy/data/rgb.lua`: LUT parsing in `RGB:from_string` (leaving lines 28–29 untouched for PR #52); hoisted `hue_to_rgb` + scalar `_hsl_to_rgb_values`; LUT formatting in `RGB:to_vim` / `_rgb_values_to_vim`.
  - `lua/colorbuddy/data/hsl.lua`: top-level `RGB` require (eliminating runtime `require()` in `HSL:from_vim` and `HSL:to_vim`); scalar `_from_rgb_values` eliminating throwaway `RGB` tables; single-pass range checks.
  - `lua/colorbuddy/modifiers.lua`: hoist `operator_intensity("-")` / `operator_intensity("+")` out of `modifiers.subtract` / `modifiers.add`; remove dead `amount == {}` table allocation in `modifiers.dark`; scalar RGB paths in `add`, `subtract`, `negative`, `average`; `math.sqrt` + `x * x` in `average`.
  - `lua/colorbuddy/color.lua`: guard `vim.inspect(base)` behind `if not HSL.is_hsl(base)` in `create_new_color`; use `rawget(colors, string.lower(name))` in `Color.new` to avoid redundant `nvim_get_color_by_name` C API calls; cache per-modifier method wrappers in `mt_color.__index`; fast path in `Color:to_hsl` for parentless colors; `unpack(mod, 2)` in `apply_modifiers`; direct `self:to_hsl():to_vim()` in `Color:to_vim`.
- **Bucket B (Rattle-only, not backported):**
  - Machine-code functional refinement verdicts and compiled x86-64 batch FFI kernels (`libcolorbuddy_rattle.so`).
- **Native Lua planted-bug checks (10/10 caught by plenary suite):**
  1. `util.lua` `HEX_NIBBLE` lowercase offset `10 -> 11` (caught by `rgb_spec.lua`)
  2. `util.lua` `BYTE_TO_NORM` divisor `255 -> 254` (caught by `rgb_spec.lua`)
  3. `util.lua` `hue_to_rgb` `diff * hue * 6 -> 5` (caught by `rgb_spec.lua`)
  4. `rgb.lua` `parse_hex_values` `bl1 * 16 + bl2 -> bl1` (caught by `rgb_spec.lua`)
  5. `rgb.lua` `rgb_values_to_vim` drop `+ 0.5` round (caught by `rgb_spec.lua`)
  6. `hsl.lua` `h_ach == 360 -> 361` (caught by `rgb_spec.lua` after adding white-hue assertion)
  7. `modifiers.lua` `dark` clamp `l < 0 -> l < -1` (caught by `modifier_spec.lua`)
  8. `modifiers.lua` `average` `* 0.5 -> * 0.25` (caught by `modifier_spec.lua`)
  9. `color.lua` `to_hsl` `#self_mods == 0 -> >= 0` (caught by `color_spec.lua` after adding root-mod test)
  10. `color.lua` `apply_modifiers` `unpack(mod, 2) -> 3` (caught by `color_spec.lua`)

## 5. Pinned CPU-0 Multi-Arm Benchmarks

- **Host:** Linux x86-64, AMD Ryzen 9 7900X3D 12-Core Processor, `flock /tmp/rattlecage-bench-cpu0.lock taskset -c 0`
- **Method:** 25 interleaved rounds after 5 warm-up rounds; median microseconds per batch on identical 64-color deterministic palette (with live result consumption).

### Neovim v0.12.6 / LuaJIT 2.1.1795877850 (`nvim --headless --noplugin`)

| Workload | Upstream (`8b96858`) | Native Backport (`9bf8fba`) | Speedup | Rattle-base FFI | Rattle-opt FFI |
|---|---:|---:|---:|---:|---:|
| `RGB:from_string` (64) | 19.157 us | 1.176 us | 16.29x | 0.487 us (39.35x) | 0.312 us (61.36x) |
| `RGB:from_hsl` (64) | 26.876 us | 1.296 us | 20.74x | 0.488 us (55.10x) | 0.448 us (59.95x) |
| `RGB:to_vim` (64) | 3.007 us | 2.079 us | 1.45x | 1.636 us (1.84x) | 1.527 us (1.97x) |
| `HSL:from_rgb` (64) | 0.920 us | 0.686 us | 1.34x | 0.235 us (3.91x) | 0.238 us (3.87x) |
| `HSL:from_vim` (64) | 45.312 us | 2.513 us | 18.03x | — | — |
| `HSL:to_vim` (64) | 28.845 us | 2.300 us | 12.54x | — | — |
| `util.rgb_string_to_hsl` (64) | 6.111 us | 1.448 us | 4.22x | — | — |
| `util.hsl_to_rgb_string` (64) | 14.205 us | 2.176 us | 6.53x | — | — |
| `modifiers.average` (64) | 70.168 us | 1.893 us | 37.07x | 0.169 us (415.32x) | 0.169 us (415.88x) |
| `modifiers.negative` (64) | 42.483 us | 0.968 us | 43.87x | — | — |
| `modifiers.add+sub` (32) | 37.819 us | 13.068 us | 2.89x | — | — |
| `Theme palette+mods+to_vim` | 235.909 us | 35.424 us | 6.66x | — | — |

### Standalone LuaJIT 2.1.1795877850 (`luajit`)

| Workload | Upstream (`8b96858`) | Native Backport (`9bf8fba`) | Speedup | Rattle-base FFI | Rattle-opt FFI |
|---|---:|---:|---:|---:|---:|
| `RGB:from_string` (64) | 13.643 us | 0.900 us | 15.16x | 0.366 us (37.23x) | 0.233 us (58.52x) |
| `RGB:from_hsl` (64) | 16.206 us | 0.699 us | 23.20x | 0.336 us (48.18x) | 0.319 us (50.83x) |
| `RGB:to_vim` (64) | 2.382 us | 1.428 us | 1.67x | 1.289 us (1.85x) | 1.021 us (2.33x) |
| `HSL:from_rgb` (64) | 0.868 us | 0.649 us | 1.34x | 0.228 us (3.81x) | 0.229 us (3.79x) |
| `HSL:from_vim` (64) | 30.795 us | 1.560 us | 19.74x | — | — |
| `HSL:to_vim` (64) | 27.239 us | 2.155 us | 12.64x | — | — |
| `util.rgb_string_to_hsl` (64) | 6.151 us | 1.414 us | 4.35x | — | — |
| `util.hsl_to_rgb_string` (64) | 13.735 us | 2.174 us | 6.32x | — | — |
| `modifiers.average` (64) | 67.498 us | 1.832 us | 36.85x | 0.162 us (415.60x) | 0.162 us (416.24x) |
| `modifiers.negative` (64) | 40.791 us | 0.987 us | 41.33x | — | — |

## 6. Cost & Verification Coverage

- **Memory / maintenance cost:** ~8 KB static module-scope LUTs (`HEX_NIBBLE`, `BYTE_TO_NORM`, `HEX_BYTE`), net +319 LOC across 5 source files and 3 spec files, zero external dependencies, zero new runtime helpers.
- **Coverage:**
  - x86-64 Linux Neovim v0.12.6 / LuaJIT 2.1: **Run** (58/58 plenary specs, 4,852-line oracle diff, pinned CPU-0 benchmarks).
  - x86-64 Linux standalone LuaJIT 2.1: **Run** (4,376-color FFI parity + pinned CPU-0 benchmarks).
  - x86-64 Linux Lua 5.5: **Run** (pure-Lua data/util smoke check).
  - macOS ARM64 / Windows: **Not tested** (no linked remote machine reachable).
