#!/bin/sh
# Build the FPC cross compiler, RTL and packages for one target and install
# them under /out. Usage: target.sh <cpu> <os> [CROSSOPT]
set -e
cpu="$1" os="$2" opt="${3:-}"
mkdir -p /out
# The native stage already installed units for the image's own platform.
if [ "$os" = linux ] && [ "$(/opt/fpc/bin/fpcnative -iTP)" = "$cpu" ]; then
  exit 0
fi
cd /src/fpc
# x86 compilers built on a host without 80-bit floats need FPC's softfloat.
fpcopt=
case "$cpu-$os" in
  *-win64) ;;
  i386-*|x86_64-*) [ "$(uname -m)" != x86_64 ] && fpcopt=-dFPC_SOFT_FPUX80 ;;
esac
make crossall crossinstall -j1 FPMAKEOPT="-T 2" \
  CPU_TARGET="$cpu" OS_TARGET="$os" CROSSOPT="$opt" OPT="$fpcopt" \
  PP=/opt/fpc/bin/fpcnative OVERRIDEVERSIONCHECK=1 INSTALL_PREFIX=/out >/tmp/build.log 2>&1 || {
    grep -E -B5 'Error|Fatal' /tmp/build.log | head -60
    exit 1
  }
