#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
RATTLE_OPT="$REPO_ROOT/rattle_opt"
PLENARY_DIR="${PLENARY_DIR:-/home/offlineartisan/.local/share/nvim/lazy/plenary.nvim}"
DISK_CACHE="${RATTLE_BAZEL_DISK_CACHE:-$HOME/.cache/rattle-bazel-disk-cache}"
BACKPORT_BRANCH="${BACKPORT_BRANCH:-perf/color-conversions}"

echo "=== [1/6] Rattle proof tests (dsp_core + base + opt, 0 axioms) ==="
(
  cd "$RATTLE_OPT"
  bazel test --disk_cache="$DISK_CACHE" --local_resources=cpu=4 --nocache_test_results \
    @rattle_dsp_proofs//dsp_core:dsp_core_test \
    //base:colorbuddy_base_test \
    //opt:colorbuddy_opt_test
)

echo "=== [2/6] Build bridge & libcolorbuddy_rattle.so ==="
(
  cd "$RATTLE_OPT"
  bazel build --disk_cache="$DISK_CACHE" --local_resources=cpu=4 \
    //:colorbuddy_bridge //:libcolorbuddy_rattle.so
  mkdir -p build
  cp -f bazel-bin/libcolorbuddy_rattle.so build/libcolorbuddy_rattle.so
)

echo "=== [3/6] Axiom / unproved / dup_scan gate ==="
if grep -rnE '^\s*axiom\b|unproved|proved\s*=\s*False' "$RATTLE_OPT/base" "$RATTLE_OPT/opt" "$RATTLE_OPT/src" "$RATTLE_OPT/BUILD.bazel"; then
  echo "FAIL: forbidden axiom/unproved/proved=False found"
  exit 1
fi
python3 /home/offlineartisan/rattle/docs/dsp/tools/dup_scan.py --min 2 --extra "$RATTLE_OPT"

echo "=== [4/6] Export upstream & backport trees and verify zero Rattle leakage ==="
if git -C "$REPO_ROOT" diff --name-only "upstream/master...$BACKPORT_BRANCH" | grep -E '(^|/)rattle_opt/|\.rt$|\.antt$|MODULE\.bazel|BUILD\.bazel'; then
  echo "FAIL: Rattle leakage on $BACKPORT_BRANCH"
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
mkdir -p "$TMP_DIR/up" "$TMP_DIR/opt"
git -C "$REPO_ROOT" archive upstream/master | tar -x -C "$TMP_DIR/up"
git -C "$REPO_ROOT" archive "$BACKPORT_BRANCH" | tar -x -C "$TMP_DIR/opt"

echo "=== [5/6] Plenary busted suite + oracle parity + LuaJIT FFI parity + Lua 5.5 ==="
(
  cd "$TMP_DIR/opt"
  nvim --headless --noplugin --cmd "set rtp+=.,$PLENARY_DIR" \
    -c "runtime! plugin/plenary.vim" \
    -c "PlenaryBustedDirectory lua/tests/"
)

nvim --headless --noplugin --cmd "set rtp+=$TMP_DIR/up" -l "$RATTLE_OPT/scripts/freeze_oracle.lua" oracle "$TMP_DIR/up_nvim.txt"
nvim --headless --noplugin --cmd "set rtp+=$TMP_DIR/opt" -l "$RATTLE_OPT/scripts/freeze_oracle.lua" oracle "$TMP_DIR/opt_nvim.txt"
diff -u "$TMP_DIR/up_nvim.txt" "$TMP_DIR/opt_nvim.txt"

LUA_PATH="$TMP_DIR/opt/lua/?.lua;$TMP_DIR/opt/lua/?/init.lua;;" \
  luajit "$RATTLE_OPT/lua_harness/test_rattle_ffi.lua" "$RATTLE_OPT/build/libcolorbuddy_rattle.so"

LUA_PATH="$TMP_DIR/opt/lua/?.lua;$TMP_DIR/opt/lua/?/init.lua;;" lua -e '
local RGB = require("colorbuddy.data.rgb")
local HSL = require("colorbuddy.data.hsl")
local util = require("colorbuddy.util")
assert(RGB:from_string("#15293E"):to_vim() == "#15293e")
assert(HSL:from_vim("#15293E"):to_vim() == "#15293e")
local h, s, l = util.rgb_string_to_hsl("#15293E")
assert(util.hsl_to_rgb_string(h, s, l) == "#15293e")
print("PASS: Lua 5.5 smoke check")
'

echo "=== [6/6] Pinned CPU-0 interleaved benchmarks (nvim + luajit) ==="
flock /tmp/rattlecage-bench-cpu0.lock taskset -c 0 \
  nvim --headless --noplugin -l "$RATTLE_OPT/lua_harness/bench_rattle_ffi.lua" \
  "$TMP_DIR/up/lua" "$TMP_DIR/opt/lua" "$RATTLE_OPT/build/libcolorbuddy_rattle.so"

flock /tmp/rattlecage-bench-cpu0.lock taskset -c 0 \
  luajit "$RATTLE_OPT/lua_harness/bench_rattle_ffi.lua" \
  "$TMP_DIR/up/lua" "$TMP_DIR/opt/lua" "$RATTLE_OPT/build/libcolorbuddy_rattle.so"

echo "ALL CHECKS PASSED"
