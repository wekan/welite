#!/usr/bin/env bash
#
# WeKan-Lite build script — Linux / macOS / *BSD / Haiku shells.
# Cross-compiles src/wlhttp.lpr with FreePascal (fpc). See README.md / docs/static.md.
#
# Cross targets need the matching FPC cross build (cross binutils + RTL) installed; if a target's
# toolchain is missing, fpc errors out for that target — that is expected, not a bug here.
# Some targets are experimental in FPC and may be unsupported by your version (e.g. Linux s390x,
# AROS arm64) — they are listed for completeness and will simply fail if unsupported.
#
# Env overrides:
#   FPC=...       compiler override (default: WeKan sandbox FPC, then fpc on PATH)
#   FPCFLAGS=...  extra flags appended to every build (e.g. -dWLDB_CLI to use the external
#                 sqlite3 CLI instead of linked SQLite, which avoids needing the amalgamation)
#
set -u
cd "$(dirname "$0")" || exit 1

# The Flatpak sandbox keeps its fpcupdeluxe installation beside the companion repos.
SANDBOX_FPC=
if [ -z "${FPC:-}" ] && [ "$(uname -s)" = Linux ]; then
  sandbox_tools="$(cd ../.. && pwd -P)"
  sandbox_compiler="$sandbox_tools/bin/fpcupdeluxe/fpc/bin/$(uname -m)-linux/fpc"
  if [ -x "$sandbox_compiler" ] && [ -r "${sandbox_compiler%/*}/fpc.cfg" ]; then
    SANDBOX_FPC="$sandbox_compiler"
    FPC="$SANDBOX_FPC"
  fi
fi
FPC="${FPC:-fpc}"
SRC="src/wlhttp.lpr"
OUTDIR="build"
BINDIR="$OUTDIR/bin"        # collected binaries: build/bin/w<code>.exe
ARCHROOT="$OUTDIR/arch"     # per-platform build dirs:   build/arch/<code>/
BASEFLAGS="-O1 -Xs -Fusrc"
FPCFLAGS="${FPCFLAGS:-}"

# DOS 8.3 layout (see CLAUDE.md): each platform builds into build/arch/<code>/ (exe +
# .o/.ppu/link intermediates), then the finished executable is copied to build/bin/w<code>.exe.
# <code> is a <=7-char platform name so the binary base "w"+<code> stays <=8 chars; every path
# component is <=8 chars and the extension is .exe, so the whole tree is DOS 8.3 / Amiga safe.
# Cross-compiling needs the per-target FPC cross compiler installed first (menu option 6 /
# fpcupdeluxe). Every NON-Windows target carries -dWLDB_CLI because welite's default build links
# libsqlite3, which can't be cross-linked (no target lib); -dWLDB_CLI uses the external sqlite3
# binary instead and links nothing. Windows links sqlite3.dll at runtime, so it keeps the default.
# ("Build for current platform" always builds the native, linked-SQLite default.)
#
# Verified 2026-06-25 on an aarch64 (Apple Silicon) Ubuntu host — "ok" = cross compiler builds and
# welite cross-compiles; "needs x-bins" = fpcupdeluxe has no cross-binutils/libs for an aarch64
# host (these generally DO work from an x86_64 host, which has prebuilt cross-bins for them).
# Plain `-Parm -Tlinux` (soft-float EABI5) also builds, but the armhf/armv7 hard-float flags below
# clash with the soft-float arm RTL fpcupdeluxe installs ("different FPU mode") — to use them,
# rebuild the arm cross RTL with matching CROSSOPT.
#
# label | fpc -P (cpu) | fpc -T (os) | extra flags | code (<=7 chars)
PLATFORMS=(
  "Linux amd64|x86_64|linux|-dWLDB_CLI|linx64"                       # ok
  "Linux arm64|aarch64|linux|-dWLDB_CLI|lina64"                      # ok (native on arm64 host)
  "Linux armhf|arm|linux|-CaEABIHF -CfVFPV3 -dWLDB_CLI|linahf"       # needs hard-float arm RTL
  "Linux armv7|arm|linux|-Cparmv7a -CfVFPV3 -CaEABIHF -dWLDB_CLI|linav7"  # needs hard-float arm RTL
  "Linux s390x|s390x|linux|-dWLDB_CLI|lins390"                       # no: fpcupdeluxe rejects s390x
  "Linux ppc|powerpc|linux|-dWLDB_CLI|linppc"                        # needs x-bins
  "Linux ppc64le|powerpc64|linux|-Caelfv2 -dWLDB_CLI|linp64l"        # needs x-bins
  "macOS amd64|x86_64|darwin|-dWLDB_CLI|macx64"                      # needs x-bins
  "macOS arm64|aarch64|darwin|-dWLDB_CLI|maca64"                     # needs x-bins
  "FreeBSD amd64|x86_64|freebsd|-dWLDB_CLI|fbsx64"                   # needs x-bins
  "FreeBSD arm64|aarch64|freebsd|-dWLDB_CLI|fbsa64"                   # needs x-bins
  "NetBSD amd64|x86_64|netbsd|-dWLDB_CLI|nbsx64"                     # needs x-bins
  "NetBSD arm64|aarch64|netbsd|-dWLDB_CLI|nbsa64"                     # needs x-bins
  "OpenBSD amd64|x86_64|openbsd|-dWLDB_CLI|obsx64"                   # needs x-bins
  "OpenBSD arm64|aarch64|openbsd|-dWLDB_CLI|obsa64"                   # needs x-bins
  "Windows x86|i386|win32||winx86"                                   # ok (linked SQLite)
  "Windows amd64|x86_64|win64||winx64"                               # ok (linked SQLite)
  "DOS|i386|go32v2|-dWLDB_CLI|dos"                                   # needs x-bins
  "Haiku|x86_64|haiku|-dWLDB_CLI|haiku"                              # needs x-bins
  "Amiga m68k|m68k|amiga|-dWLDB_CLI|ami68k"                          # needs x-bins
  "AmigaOS 4.1 PPC|powerpc|amiga|-dWLDB_CLI|amios4"                  # needs x-bins
  "MorphOS|powerpc|morphos|-dWLDB_CLI|morphos"                       # needs x-bins
  "AROS x86|i386|aros|-dWLDB_CLI|arosx86"                            # needs x-bins
  "AROS amd64|x86_64|aros|-dWLDB_CLI|arosx64"                        # needs x-bins
  "AROS arm64|aarch64|aros|-dWLDB_CLI|arosa64"                       # FPC target support pending
  "AROS m68k|m68k|aros|-dWLDB_CLI|aros68k"                           # FPC target support pending
  "AROS ppc|powerpc|aros|-dWLDB_CLI|arosppc"                         # FPC target support pending
)

# fpcupdeluxe records absolute paths from its original install location.
# Rebase those paths for this build without modifying the installed config.
run_sandbox_fpc() (
  local cfg="${SANDBOX_FPC%/*}/fpc.cfg" install_root original_root line temp_dir
  install_root="${SANDBOX_FPC%/fpc/bin/*}"
  while IFS= read -r line; do
    case "$line" in
      -FM*/fpc/share/unicode/)
        original_root="${line#-FM}"
        original_root="${original_root%/fpc/share/unicode/}"
        break
        ;;
    esac
  done < "$cfg"
  if [ -z "${original_root:-}" ] || [ "$original_root" = "$install_root" ]; then
    "$FPC" -n "@$cfg" "$@"
    return
  fi
  mkdir -p "$sandbox_tools/tmp" || return 1
  temp_dir="$(mktemp -d "$sandbox_tools/tmp/welite-fpc.XXXXXX")" || return 1
  trap 'rm -f "$temp_dir/fpc.cfg"; rmdir "$temp_dir"' EXIT
  while IFS= read -r line || [ -n "$line" ]; do
    printf '%s\n' "${line//"$original_root"/"$install_root"}"
  done < "$cfg" > "$temp_dir/fpc.cfg" || return 1
  "$FPC" -n "@$temp_dir/fpc.cfg" "$@"
)

# Build into build/arch/<code>/ then copy the executable to build/bin/w<code>.exe.
do_build() {  # $1=code  $2=label  $3.. = fpc target/flags
  local code="$1" label="$2"; shift 2
  local arch="$ARCHROOT/$code" bin="w$code.exe"
  local resource="w$code.fpcres"
  mkdir -p "$arch" "$BINDIR" || return 1
  # The compiler names external resources after the program source.
  rm -f "$arch/wlhttp.fpcres" || return 1
  # When $FPC is an fpcupdeluxe-style compiler, its fpc.cfg sits next to the binary but the
  # (statically linked) compiler searches ../etc and /etc, so it would use the system /etc/fpc.cfg
  # and the wrong units. Point PPC_CONFIG_PATH at that fpc.cfg so the right config/units are used.
  local cfgdir; cfgdir="$(dirname "$FPC")"
  [ -f "$cfgdir/fpc.cfg" ] && export PPC_CONFIG_PATH="$cfgdir"
  echo ">> Building $label  -> $arch/$bin"
  local compiler="$FPC"
  if [ "$FPC" = "$SANDBOX_FPC" ]; then
    compiler=run_sandbox_fpc
  fi
  # shellcheck disable=SC2086
  if "$compiler" $BASEFLAGS $FPCFLAGS "$@" -FU"$arch" -FE"$arch" -o"$arch/$bin" "$SRC"; then
    if [ -f "$arch/wlhttp.fpcres" ]; then
      cp -f "$arch/wlhttp.fpcres" "$BINDIR/$resource" || return 1
    else
      rm -f "$BINDIR/$resource" || return 1
    fi
    cp -f src/fonts/unifont.ttf.gz "$BINDIR/unifont.gz" || return 1
    cp -f src/fonts/unifont-upper.gz "$BINDIR/unifup.gz" || return 1
    cp -f src/fonts/UNIFONT-LICENSE.txt "$BINDIR/unifont.txt" || return 1
    cp -f "$arch/$bin" "$BINDIR/$bin" || return 1
    mkdir -p "$OUTDIR/all/$code" || return 1
    cp -f "$arch/$bin" "$OUTDIR/all/$code/$bin" || return 1
    if [ -f "$arch/wlhttp.fpcres" ]; then
      cp -f "$arch/wlhttp.fpcres" "$OUTDIR/all/$code/wlhttp.fpcres" || return 1
    fi
    echo "   copied -> $BINDIR/$bin"
  else
    return 1
  fi
}

build_current() {
  do_build current "current platform"
}

example_root="$PWD/$OUTDIR/example"
use_example=false

run_current() {
  local bin="$BINDIR/wcurrent.exe"
  if [ ! -x "$bin" ]; then
    echo "  Build for current platform (option 1) first."
    return 1
  fi
  if "$use_example"; then
    WELITE_DATA="$example_root" WELITE_SHARED=0 WELITE_ADDRESS=127.0.0.1 REQUIRE_2FA=none "$bin"
  else
    "$bin"
  fi
}

seed_example() (
  set -o pipefail
  local db="$1" hash scratch
  umask 077
  hash="$("$BINDIR/wcurrent.exe" hashpw garden-example)" || return 1
  [ -n "$hash" ] || return 1
  mkdir -p "${db%/*}" || return 1
  export TMPDIR="$(cd ../.. && pwd -P)/tmp"
  if [ "$(basename "$(dirname "$TMPDIR")")" != .tools ]; then
    export TMPDIR="$PWD/$OUTDIR/tmp"
  fi
  mkdir -p "$TMPDIR" || return 1
  scratch="$(mktemp -d "$TMPDIR/welite-example.XXXXXX")" || return 1
  trap 'rm -f "$scratch/wekan.db"; rmdir "$scratch"' EXIT
  {
    printf '%s\n' 'PRAGMA foreign_keys=ON;' 'BEGIN;'
    cat src/schema.sql || exit 1
    printf "CREATE TEMP TABLE example_credentials(services TEXT NOT NULL CHECK(json_valid(services)));\n"
    printf "INSERT INTO example_credentials VALUES(json_object('password',json('%s')));\n" "${hash//\'/\'\'}"
    cat src/example.sql src/exmore.sql || exit 1
    printf '%s\n' 'COMMIT;'
  } | sqlite3 -batch -bail "$scratch/wekan.db" || return 1
  ln "$scratch/wekan.db" "$db"
)

create_example() {
  local db="$example_root/local/files/db/wekan.db"
  if ! command -v sqlite3 >/dev/null; then
    echo "  Install the sqlite3 command to prepare the example database."
    return 1
  fi
  if [ ! -f "$db" ]; then
    [ -x "$BINDIR/wcurrent.exe" ] || build_current || return 1
    seed_example "$db" || return 1
    echo "  Created $db"
  else
    (
      set -o pipefail
      {
        printf '%s\n' 'PRAGMA foreign_keys=ON;' 'BEGIN IMMEDIATE;'
        cat src/exmore.sql || exit 1
        printf '%s\n' 'COMMIT;'
      } | sqlite3 -batch -bail "$db"
    ) || return 1
    echo "  Using the existing example database at $db"
  fi
  use_example=true
  echo "  Choose 2 and open http://127.0.0.1:${WELITE_PORT:-5500}/"
  echo "  Sign in as alex, sam, or lee with password garden-example."
  echo "  Open Community garden under All Boards, then View all or Calendar."
}

build_platform() {  # $1 = a PLATFORMS entry
  local entry="$1" label cpu os flags code
  IFS='|' read -r label cpu os flags code <<< "$entry"
  # shellcheck disable=SC2086
  do_build "$code" "$label  (-P$cpu -T$os $flags)" -P"$cpu" -T"$os" $flags
}

build_all() {
  local entry ok=0 fail=0 label code report="$OUTDIR/all/cross-build-report.txt"
  mkdir -p "$OUTDIR/all"
  : > "$report"
  for entry in "${PLATFORMS[@]}"; do
    if build_platform "$entry"; then
      ok=$((ok + 1)); IFS='|' read -r label _ _ _ code <<< "$entry"
      printf 'OK  %s  %s\n' "$code" "$label" >> "$report"
    else
      fail=$((fail + 1)); IFS='|' read -r label _ _ _ code <<< "$entry"
      echo "!! $label failed"
      printf 'FAIL %s  %s\n' "$code" "$label" >> "$report"
    fi
  done
  echo "== done: $ok built, $fail failed =="
  echo "== report: $report"
  [ "$fail" -eq 0 ]
}

select_platform() {
  local i=1 entry label n
  echo
  for entry in "${PLATFORMS[@]}"; do
    label="${entry%%|*}"
    printf "  %2d) %s\n" "$i" "$label"
    i=$((i + 1))
  done
  printf "  Platform number (or 0 to cancel): "
  read -r n || return
  case "$n" in
    ''|*[!0-9]*) echo "  Not a number."; return ;;
  esac
  if [ "$n" -eq 0 ]; then
    return
  elif [ "$n" -ge 1 ] && [ "$n" -le "${#PLATFORMS[@]}" ]; then
    build_platform "${PLATFORMS[$((n - 1))]}"
  else
    echo "  Out of range."
  fi
}

# build.sh target -> fpcupdeluxe cpu/os. Used by both the fpclazup and GUI paths.
FPCUP_CROSS=(
  "Linux amd64|x86_64|linux"   "Linux arm64|aarch64|linux"  "Linux armhf/armv7|arm|linux"
  "Linux s390x|s390x|linux"    "Linux ppc|powerpc|linux"    "Linux ppc64le|powerpc64|linux"
  "macOS amd64|x86_64|darwin"  "macOS arm64|aarch64|darwin" "FreeBSD amd64|x86_64|freebsd"
  "FreeBSD arm64|aarch64|freebsd" "NetBSD amd64|x86_64|netbsd" "NetBSD arm64|aarch64|netbsd"
  "OpenBSD amd64|x86_64|openbsd" "OpenBSD arm64|aarch64|openbsd"
  "Windows x86|i386|win32"     "Windows amd64|x86_64|win64"
  "DOS|i386|go32v2"            "Haiku|x86_64|haiku"         "Amiga m68k|m68k|amiga"
  "AmigaOS 4.1 PPC|powerpc|amiga" "MorphOS|powerpc|morphos" "AROS x86|i386|aros"
  "AROS amd64|x86_64|aros"     "AROS arm64|aarch64|aros"    "AROS m68k|m68k|aros"
  "AROS ppc|powerpc|aros"
)

# Automated path: build fpcupdeluxe's real console tool `fpclazup` (LCL nogui widgetset) with
# lazbuild, then run it headless to fetch the FPC source and build the cross compiler +
# cross-binutils per target. Returns 0 only if base FPC was installed; 1 on any setup failure so
# the caller can fall back to the GUI. Verbose output -> $log.   args: host inst src log SUDO
_fpcup_build_fpclazup() {
  local host="$1" inst="$2" src="$3" log="$4" SUDO="$5"
  echo ">> apt-get: Lazarus (lazbuild + nogui LCL) and build prerequisites"
  $SUDO apt-get update            || return 1
  $SUDO apt-get install -y lazarus lcl-nogui git subversion build-essential make unzip \
        curl ca-certificates      || return 1
  command -v lazbuild >/dev/null 2>&1 || { echo "  lazbuild not found after install."; return 1; }

  echo ">> Cloning fpcupdeluxe and building headless fpclazup (nogui)  [verbose -> $log]"
  rm -rf "$src"
  git clone --depth 1 https://github.com/LongDirtyAnimAlf/fpcupdeluxe "$src" >>"$log" 2>&1 || return 1

  # lazbuild on Ubuntu defaults to a non-existent Lazarus dir, so point it at the packaged one that
  # matches lazbuild's own version. fpclazup.lpi's saved active build mode targets x86_64-openbsd,
  # so force the host CPU/OS; the binary lands in upbin/fpclazup-<host>-linux.
  local lazver lazdir
  lazver="$(lazbuild --version 2>/dev/null | tail -1 | tr -d '[:space:]')"
  if [ -n "$lazver" ] && [ -d "/usr/lib/lazarus/$lazver" ]; then
    lazdir="/usr/lib/lazarus/$lazver"
  else
    lazdir="$(ls -d /usr/lib/lazarus/*/ /usr/share/lazarus/*/ 2>/dev/null | sort -V | tail -1)"
  fi
  if [ -z "$lazdir" ]; then
    echo "  Lazarus dir not found under /usr/lib/lazarus or /usr/share/lazarus."; return 1; fi
  local pcp="$inst/lazcfg"; mkdir -p "$pcp"
  echo "   lazbuild --lazarusdir=$lazdir --cpu=$host --os=linux --widgetset=nogui fpclazup.lpi"
  ( cd "$src" && lazbuild --lazarusdir="$lazdir" --pcp="$pcp" \
        --cpu="$host" --os=linux --widgetset=nogui fpclazup.lpi ) >>"$log" 2>&1
  local fpclazup="$src/upbin/fpclazup-$host-linux"
  [ -x "$fpclazup" ] || \
    fpclazup="$(find "$src" -type f -name 'fpclazup*' -perm -u+x 2>/dev/null | head -1)"
  [ -n "$fpclazup" ] && [ -x "$fpclazup" ] || {
    echo "  lazbuild did not produce fpclazup — see $log."; return 1; }

  # fpclazup needs a bootstrap FPC matching the source (the fixes-3.2 branch wants a 3.2.x
  # compiler) but does not always download one; the system FPC matches, so seed the bootstrap dir.
  local boot="$inst/fpcbootstrap"; mkdir -p "$boot"
  local ppc=""
  case "$host" in aarch64) ppc=ppca64 ;; x86_64) ppc=ppcx64 ;; esac
  if [ -n "$ppc" ] && command -v "$ppc" >/dev/null 2>&1; then
    cp -f "$(command -v "$ppc")" "$boot/$ppc"; chmod +x "$boot/$ppc"
    echo "   seeded bootstrap: $boot/$ppc (from system $(command -v "$ppc"))"
  fi

  local newfpc="$inst/fpc/bin/$host-linux/fpc"
  # Common fpclazup options. --disablejobs avoids a parallel-make race in the RTL build; --only=FPC
  # builds just the FPC compiler (no Lazarus/LCLCross, which otherwise fails the run).
  local COMMON=( --installdir="$inst" --fpcbootstrapdir="$boot" --disablejobs --only=FPC
                 --noconfirm --verbose )
  # Base build: select fixes-3.2 ONLY on a fresh tree — the 3.2.2 *release* does not link on
  # glibc>=2.34 (Ubuntu 26.04 = glibc 2.43; cprt0 references removed __libc_csu_init/_fini), and the
  # fixes-3.2 branch has the fix. Once fpcupdeluxe has pinned the version (fpcsrc exists) it rejects
  # --fpcVersion ("wrong command line options"), so omit it on re-runs.
  local BOPT=( "${COMMON[@]}" )
  [ -d "$inst/fpcsrc" ] || BOPT+=( --fpcVersion=fixes-3.2.gitlab )
  # Cross builds additionally need --autotools to auto-download the per-target cross-libs/cross-bins.
  local XOPT=( "${COMMON[@]}" --autotools )

  echo ">> Installing base (native) FPC into $inst  [LONG — watch: tail -f $log]"
  # fpclazup may still exit non-zero on a trailing module; treat "a working fpc binary exists" as
  # the real success signal rather than the exit code.
  "$fpclazup" "${BOPT[@]}" >>"$log" 2>&1 || true
  if [ ! -x "$newfpc" ] || ! "$newfpc" -iV >/dev/null 2>&1; then
    echo "  base FPC install failed (no working compiler at $newfpc) — see $log."; return 1
  fi
  echo "   native FPC $("$newfpc" -iV 2>/dev/null) ready at $newfpc"

  local entry label cpu os ok=0 fail=0 skip=0
  for entry in "${FPCUP_CROSS[@]}"; do
    IFS='|' read -r label cpu os <<< "$entry"
    if [ "$os" = linux ] && [ "$cpu" = "$host" ]; then
      echo "   -- $label  (host-native, already built)"; skip=$((skip + 1)); continue
    fi
    echo "   -- $label  ($cpu-$os)  [LONG]"
    # success = the cross units dir got created (cross compiler/RTL present)
    if "$fpclazup" "${XOPT[@]}" --cputarget="$cpu" --ostarget="$os" >>"$log" 2>&1 \
       || [ -d "$inst/fpc/units/$cpu-$os" ]; then
      ok=$((ok + 1))
    else
      fail=$((fail + 1)); echo "      FAILED ($cpu-$os) — see $log (target may be unsupported)"
    fi
  done
  echo "== cross compilers: $ok built, $fail failed, $skip native =="
  return 0
}

# Fallback path: the released fpcupdeluxe is GUI-only and will not run headless, so download it and
# (if a display exists) launch it for the user to install FPC + tick the cross targets by hand.
_fpcup_launch_gui() {
  local host="$1" inst="$2"
  local gui="$inst/fpcupdeluxe"
  if [ ! -x "$gui" ]; then
    local url="https://github.com/LongDirtyAnimAlf/fpcupdeluxe/releases/latest/download/fpcupdeluxe-$host-linux"
    echo "   Downloading $url"
    curl -fSL --retry 3 -o "$gui" "$url" || { echo "   download failed."; return 1; }
    chmod +x "$gui"
  fi
  echo "   In the GUI choose 'Install/update FPC only' (NOT Lazarus — Lazarus needs gtk2 dev libs);"
  echo "   then add the cross targets you need (Amiga/AROS/MorphOS/Haiku/Windows/DOS/macOS)."
  echo "   Install dir: $inst  (kept OUTSIDE the git repo). Afterwards build here with:"
  echo "       FPC=$inst/fpc/bin/$host-linux/fpc ./build.sh"
  # fpcupdeluxe derives its basedir from the current directory and refuses to run inside another
  # git repo, so launch it from $inst's parent (outside this repo) and also pass --installdir.
  local parent; parent="$(dirname "$inst")"
  if [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    echo "   Launching the GUI now..."
    ( cd "$parent" && "$gui" --installdir="$inst" >/dev/null 2>&1 & )
  else
    echo "   No display detected — run it on a desktop session, from outside the repo:"
    echo "       ( cd $parent && $gui --installdir=$inst )"
  fi
}

# Install FPC cross-compilers (Ubuntu/Debian, amd64/arm64). apt can't provide them (no packaged
# cross compilers; fpc-source ships without the build Makefiles; exotic OSes have no Ubuntu
# binutils), so this uses fpcupdeluxe. It first builds fpcupdeluxe's headless console tool
# `fpclazup` and runs it to build the cross compiler + cross-binutils per target (Amiga/AROS/
# MorphOS/Haiku included). If that can't be set up it falls back to launching the fpcupdeluxe GUI.
# LONG-running; per-target results + verbose output go to build/log/xtools.log.
# See docs/cross.md for the full build chain and the verified per-target support matrix.
install_toolchains() {
  echo ">> FPC cross-compiler install (fpcupdeluxe). Details + support matrix: docs/cross.md"
  case "$(uname -s)" in Linux) ;; *) echo "  Linux host required."; return 1 ;; esac
  local host; host="$(uname -m)"     # x86_64 / aarch64 — matches the fpcupdeluxe asset arch
  case "$host" in
    x86_64|aarch64) ;;
    *) echo "  Host arch $host unsupported (need amd64/arm64). Aborting."; return 1 ;;
  esac
  if ! command -v apt-get >/dev/null 2>&1; then
    echo "  apt-get not found — this installer targets Ubuntu/Debian. Aborting."; return 1
  fi
  local SUDO=""
  if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then SUDO="sudo"; else
      echo "  Need root or sudo to apt-get install. Re-run as root."; return 1; fi
  fi
  local inst="${FPCUP_DIR:-$HOME/fpcupdeluxe}"
  case "$inst" in /*) ;; *) inst="$PWD/$inst" ;; esac          # absolutize
  # fpcupdeluxe (and the FPC source git checkout) must NOT live inside this repo, or git commands
  # in the checkout resolve to the welite repo and fpcupdeluxe aborts on a remote-URL mismatch.
  case "$inst/" in
    "$PWD"/*) echo "  FPCUP_DIR ($inst) is inside this repo — fpcupdeluxe must run outside a git"
              echo "  repo. Use a path outside it (default: ~/fpcupdeluxe). Aborting."; return 1 ;;
  esac
  local src="$inst/fpcupsrc"
  mkdir -p "$inst" "$OUTDIR/log"
  local log="$OUTDIR/log/xtools.log"; : > "$log"

  if _fpcup_build_fpclazup "$host" "$inst" "$src" "$log" "$SUDO"; then
    local newfpc="$inst/fpc/bin/$host-linux/fpc"
    if [ -x "$newfpc" ]; then
      FPC="$newfpc"; echo "   Using FPC=$FPC for this session (export it to make it permanent)."
    fi
    return 0
  fi

  echo "!! Automated fpclazup path unavailable — see $log. Falling back to the fpcupdeluxe GUI."
  _fpcup_launch_gui "$host" "$inst"
}

print_usage() {
  cat <<'USAGE'
Usage: ./build.sh [all|current|select|install-toolchains|help]

  all               cross-compile every platform in the matrix
  current           build for the host platform
  select            print the platform menu once and select interactively
  install-toolchains install FPC cross-compilers
  help              print this usage

Without an argument, the interactive menu is shown.
USAGE
}

case "${1:-}" in
  all|--all) build_all; exit $? ;;
  current|--current) build_current; exit $? ;;
  select|--select) select_platform; exit $? ;;
  install-toolchains|--install-toolchains) install_toolchains; exit $? ;;
  help|-h|--help) print_usage; exit 0 ;;
  '') ;;
  *) echo "Unknown command: $1"; print_usage; exit 2 ;;
esac

while true; do
  cat <<MENU

  WeKan-Lite build  (fpc: $FPC)
  1) Build for current platform
  2) Run at current platform
  3) Create example kanban
  4) Build for all platforms
  5) Select platform and build for it
  6) Install FPC cross-compilers via fpcupdeluxe (Ubuntu amd64/arm64)
  7) Quit
  8) Build Lazarus Desktop with embedded SQLite server
  9) Run Lazarus Desktop
MENU
  printf "  Choice: "
  read -r c || exit 0
  case "$c" in
    1) build_current ;;
    2) run_current ;;
    3) create_example ;;
    4) build_all ;;
    5) select_platform ;;
    6) install_toolchains ;;
    7) exit 0 ;;
    8) FPC="$FPC" python3 -IB releases/desktop.py --language "${DESKTOP_LANGUAGE:-en}" ;;
    9)
      desktop="$OUTDIR/desktop/wdesk.exe"
      if [ "$(uname -s)" = Darwin ]; then
        desktop="$OUTDIR/desktop/WeLite.app/Contents/MacOS/wdesk.exe"
      fi
      if [ -x "$desktop" ]; then "$desktop"; else echo "  Build Desktop with option 8 first."; fi ;;
    *) echo "  Pick 1-9." ;;
  esac
done
