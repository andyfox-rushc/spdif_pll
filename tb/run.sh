#!/bin/sh
# Build and run all scenarios (needs Verilator).
#   tb/run.sh         external fractional-N PLL version
#   tb/run.sh mmcm    Artix-7 MMCM version
# SECS = simulated seconds per scenario, BUILD_DIR = build folder.
cd "$(dirname "$0")/.." || exit 1
mkdir -p "${BUILD_DIR:-build}" && B=$(cd "${BUILD_DIR:-build}" && pwd) || exit 1
R=$PWD; S=${SECS:-5}; fail=0; P=
build(){ d=$1; top=$2; defs=$3; shift 3
  verilator -Wall -Wno-fatal -O3 --x-assign fast --x-initial fast --default-language 1364-2001 \
    --cc --exe --build --Mdir "$B/$d" -MAKEFLAGS "OPT_FAST='-O3 -march=native'" \
    -CFLAGS "-O3 -march=native -std=c++17 $defs" --top-module $top "$@" "$R"/rtl/*.v "$R/tb/tb.cpp" -o tb \
    >"$B/$d.log" 2>&1 || { cat "$B/$d.log"; exit 1; }; }
go(){ b=$1; shift; "$B/$b/tb" "$@" & P="$P $!"; }
# out of range: passes only if it never tracks and reports both steer_sat and slip
oor(){ b=$1; shift; ( o=$("$B/$b/tb" "$@"); echo "$o  (expected: out of range)"
  echo "$o" | grep -q "NOT TRACKING slips=[1-9]" && ! echo "$o" | grep -q "steer_sat cycles=0 " ) & P="$P $!"; }
# args:          name       ppm   jitHz UIpp  rnd 44k1 secs drop mmcm_ps min_atten_dB max_tie_ps
# min_atten_dB / max_tie_ps (rms above 100 Hz): regression limits set from the 2026-12-21
# results (seeds are fixed); 0 = no limit. MMCM floor = phase step / sqrt(12): 8.4 ps at 48 kHz,
# 4.6 ps at 44.1 kHz. TIE uses a 4th-order 100 Hz high-pass.
if [ "$1" = mmcm ]; then
  A="$R/rtl/artix7/mmcm_phase_stepper.v $R/rtl/artix7/spdif_mmcm_core.v"
  (build m0 spdif_mmcm_core "-DMMCM -DFS44=0" -GFS_44K1=0 $A) & p0=$!
  (build m1 spdif_mmcm_core "-DMMCM -DFS44=1" -GFS_44K1=1 $A) & p1=$!
  wait $p0 || exit 1; wait $p1 || exit 1
  go  m0  clean      0.1   0     0     0    0  $S 0   0  0   10
  go  m0  jit1k      100   1000  0.25  2    0  $S 0   0  100 10
  go  m0  jit1k_50ps 100   1000  0.25  2    0  $S 0   50 95  55
  go  m0  jit100     -100  100   0.5   2    0  $S 0   0  60  20
  go  m0  jit5       -100  5     10    2    0  $S 0   0  12  10
  go  m0  paper1k    150   1000  5     2    0  $S 0   0  100 10
  go  m1  rate44k1   -100  1000  0.25  2    1  $S 0   0  100 6
  go  m0  dropout    100   1000  0.25  2    0  6.5 1   0  100 10
  oor m0  range500   500   1000  0.25  2    0  $S 0   # beyond the ~+/-200 ppm steering range
else
  build ext spdif_clock_cleaner ""
  go  ext clean      0     0     0     0    0  $S 0   0  0   1
  go  ext jit1k      100   1000  0.25  2    0  $S 0   0  100 1
  go  ext jit100     100   100   0.5   2    0  $S 0   0  60  17
  go  ext jit5       -100  5     10    2    0  $S 0   0  12  1
  go  ext paper1k    50    1000  5     2    0  $S 0   0  100 3
  go  ext rate44k1   -100  1000  0.25  2    1  $S 0   0  100 1
  go  ext dropout    100   1000  0.25  2    0  6.5 1   0  100 1
fi
for p in $P; do wait $p || fail=1; done
[ $fail = 0 ] && echo "ALL PASS" || echo "FAILURES"; exit $fail
