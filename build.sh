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
BASEFLAGS="-O1 -Xs -Sc -Fusrc"
FPCFLAGS="${FPCFLAGS:-}"

# DOS 8.3 layout (see CLAUDE.md): each platform builds into build/arch/<code>/ (exe +
# .o/.ppu/link intermediates), then the finished executable is copied to build/bin/w<code>.exe.
# <code> is a <=7-char platform name so the binary base "w"+<code> stays <=8 chars; every path
# component is <=8 chars and the extension is .exe, so the whole tree is DOS 8.3 / Amiga safe.
# Cross builds run automatically inside the pinned FPC toolchain image built from
# releases/cross/ (Docker, installed if missing). macOS targets are built natively on macOS.
# Every NON-Windows target carries -dWLDB_CLI because welite's default build links
# libsqlite3, which can't be cross-linked (no target lib); -dWLDB_CLI uses the external sqlite3
# binary instead and links nothing. Windows links sqlite3.dll at runtime, so it keeps the default.
# ("Build for current platform" always builds the native, linked-SQLite default.)
# Set WELITE_CROSS=local to cross-compile with $FPC instead of Docker.
#
# label | fpc -P (cpu) | fpc -T (os) | extra flags | code (<=7 chars)
PLATFORMS=(
  "Linux amd64|x86_64|linux|-dWLDB_CLI|linx64"
  "Linux arm64|aarch64|linux|-dWLDB_CLI|lina64"
  "Linux armhf|arm|linux|-CaEABIHF -CfVFPV2 -dWLDB_CLI|linahf"
  "Linux armv7|arm|linux|-Cparmv7a -CfVFPV3 -CaEABIHF -dWLDB_CLI|linav7"
  "Linux s390x|s390x|linux|-dWLDB_CLI|lins390"
  "Linux ppc|powerpc|linux|-dWLDB_CLI|linppc"
  "Linux ppc64le|powerpc64|linux|-Cb- -Caelfv2 -dWLDB_CLI|linp64l"
  "macOS amd64|x86_64|darwin|-dWLDB_CLI|macx64"
  "macOS arm64|aarch64|darwin|-dWLDB_CLI|maca64"
  "FreeBSD amd64|x86_64|freebsd|-dWLDB_CLI|fbsx64"
  "FreeBSD arm64|aarch64|freebsd|-dWLDB_CLI|fbsa64"
  "NetBSD amd64|x86_64|netbsd|-dWLDB_CLI|nbsx64"
  "NetBSD arm64|aarch64|netbsd|-dWLDB_CLI|nbsa64"
  "OpenBSD amd64|x86_64|openbsd|-dWLDB_CLI|obsx64"
  "OpenBSD arm64|aarch64|openbsd|-dWLDB_CLI|obsa64"
  "Windows x86|i386|win32||winx86"
  "Windows amd64|x86_64|win64||winx64"
  "DOS|i386|go32v2|-dWLDB_CLI|dos"
  "Haiku|x86_64|haiku|-dWLDB_CLI|haiku"
  "Amiga m68k|m68k|amiga|-dWLDB_CLI|ami68k"
  "AmigaOS 4.1 PPC|powerpc|amiga|-dWLDB_CLI|amios4"
  "MorphOS|powerpc|morphos|-dWLDB_CLI|morphos"
  "AROS x86|i386|aros|-dWLDB_CLI|arosx86"
  "AROS amd64|x86_64|aros|-dWLDB_CLI|arosx64"
  "AROS arm64|aarch64|aros|-dWLDB_CLI|arosa64"
  "AROS m68k|m68k|aros|-dWLDB_CLI|aros68k"
  "AROS ppc|powerpc|aros|-dWLDB_CLI|arosppc"
)

# Targets that cannot be built; they are reported as SKIP.
UNSUPPORTED="lins390 nbsa64 obsa64 arosa64 aros68k arosppc dos"

# FPC source used for native macOS cross builds (same commit as releases/cross/Dockerfile).
FPC_COMMIT=72eb1bc500bdb43881d8b7c37d99a61cf9a076ba
FPC_BOOT_VERSION=3.2.2
FPC_BOOT_SHA256=05d4510c8c887e3c68de20272abf62171aa5b2ef1eba6bce25e4c0bc41ba8b7d

# AmigaOS sqlite3 (releases/amiga/sqlite.sh).
SQLITE_YEAR=2026
SQLITE_VERSION=3530400
SQLITE_SHA256=1e71ddf93849c6a6ecf58b827c0692073d2dd7ee40196158068f7b29f422e87d
AMIGA_GCC_IMAGE=amigadev/crosstools:m68k-amigaos@sha256:99ae9b90163ed546feea162f4037b972be8db8617c3ef0c26ca277f35fc4be82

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
  if [ "$FPC" != fpc ] || command -v fpc >/dev/null 2>&1; then
    do_build current "current platform"
    return
  fi
  # No fpc installed: use the pinned toolchain that the cross builds use.
  local cpu code
  cpu="$(uname -m)"
  case "$cpu" in arm64) cpu=aarch64 ;; amd64) cpu=x86_64 ;; esac
  case "$(uname -s)" in
    Darwin) with_darwin_fpc "$cpu" do_build current "current platform" ;;
    Linux)
      case "$cpu" in
        x86_64) code=linx64 ;;
        aarch64) code=lina64 ;;
        armv7*) code=linav7 ;;
        *) echo "  Install FPC 3.3.1 for $cpu."; return 1 ;;
      esac
      build_codes "$code" || return 1
      cp -f "$BINDIR/w$code.exe" "$BINDIR/wcurrent.exe" || return 1
      if [ -f "$BINDIR/w$code.fpcres" ]; then
        cp -f "$BINDIR/w$code.fpcres" "$BINDIR/wcurrent.fpcres" || return 1
      fi
      echo "   copied -> $BINDIR/wcurrent.exe (needs the sqlite3 command to run)" ;;
    *) echo "  Install FPC 3.3.1 first."; return 1 ;;
  esac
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

platform_by_code() {  # $1 = code; prints the PLATFORMS entry
  local entry
  for entry in "${PLATFORMS[@]}"; do
    if [ "${entry##*|}" = "$1" ]; then printf '%s\n' "$entry"; return 0; fi
  done
  return 1
}

report_line() {  # $1=OK|FAIL|SKIP  $2=entry  $3=reason
  local label code
  IFS='|' read -r label _ _ _ code <<< "$2"
  printf '%-4s %s  %s%s\n' "$1" "$code" "$label" "${3:+  ($3)}" >> "$REPORT"
}

# Build one entry with the local compiler and record the result.
build_recorded() {
  if build_platform "$1"; then
    report_line OK "$1"
  else
    echo "!! ${1%%|*} failed"
    report_line FAIL "$1"
  fi
}

docker_ready() {
  docker info >/dev/null 2>&1
}

# Install and start Docker when missing.
ensure_docker() {
  docker_ready && return 0
  if ! command -v docker >/dev/null 2>&1; then
    echo ">> Installing Docker"
    case "$(uname -s)" in
      Darwin)
        command -v brew >/dev/null 2>&1 || { echo "  Install Docker Desktop, then retry."; return 1; }
        brew install colima docker docker-buildx || return 1 ;;
      Linux)
        local SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO=sudo
        if command -v apt-get >/dev/null 2>&1; then
          $SUDO apt-get update && $SUDO apt-get install -y docker.io || return 1
        elif command -v dnf >/dev/null 2>&1; then
          $SUDO dnf install -y docker || return 1
        else
          echo "  Install Docker, then retry."; return 1
        fi
        $SUDO systemctl enable --now docker 2>/dev/null || true ;;
      *) echo "  Install Docker, then retry."; return 1 ;;
    esac
  fi
  if ! docker_ready; then
    if command -v colima >/dev/null 2>&1; then colima start
    elif [ "$(uname -s)" = Darwin ]; then
      open -a Docker
      local i; for i in $(seq 1 60); do docker_ready && break; sleep 2; done
    fi
  fi
  docker_ready && return 0
  echo "  Docker is installed but not usable (is the daemon running, are you in the docker group?)."
  return 1
}

# Build (once per content of releases/cross) and print the cross toolchain image name.
cross_image() {
  local sum tag
  if command -v sha256sum >/dev/null 2>&1; then sum="$(cat releases/cross/* | sha256sum)"
  else sum="$(cat releases/cross/* | shasum -a 256)"; fi
  tag="welite-cross:${sum:0:12}"
  if ! docker image inspect "$tag" >/dev/null 2>&1; then
    echo ">> Building the cross toolchain image $tag (first time only, this takes a while)" >&2
    if docker buildx version >/dev/null 2>&1; then
      docker buildx build --load -t "$tag" releases/cross >&2 || return 1
    else
      docker build -t "$tag" releases/cross >&2 || return 1
    fi
  fi
  printf '%s\n' "$tag"
}

build_in_docker() {  # $@ = codes; appends to $REPORT
  local image code
  if ! ensure_docker || ! image="$(cross_image)"; then
    for code in "$@"; do report_line FAIL "$(platform_by_code "$code")" "no Docker toolchain"; done
    return 1
  fi
  docker run --rm -u "$(id -u):$(id -g)" -v "$PWD:/work" -e HOME=/tmp \
    -e WELITE_IN_CROSS=1 -e FPCFLAGS="$FPCFLAGS" "$image" ./build.sh "$@"
}

# Prints a compiler able to build the pinned FPC source: an installed fpc 3.2+, else the
# official FPC 3.2.2 macOS package unpacked into build/toolchain (no root, no Homebrew).
darwin_bootstrap() {  # $1 = toolchain dir
  local dir="$1" boot ppc root sdk
  boot="$(command -v fpc 2>/dev/null)"
  if [ -n "$boot" ] && [[ "$("$boot" -iV 2>/dev/null)" == 3.[2-9]* ]]; then
    printf '%s\n' "$boot"; return 0
  fi
  ppc=ppcx64; [ "$(uname -m)" = arm64 ] && ppc=ppca64
  root="$dir/boot/Payload/usr/local"
  if [ ! -x "$root/lib/fpc/$FPC_BOOT_VERSION/$ppc" ]; then
    mkdir -p "$dir" || return 1
    echo ">> Downloading the FPC $FPC_BOOT_VERSION bootstrap compiler" >&2
    curl -fSL --retry 3 -o "$dir/fpc-boot.dmg" \
      "https://sourceforge.net/projects/freepascal/files/Mac%20OS%20X/$FPC_BOOT_VERSION/fpc-$FPC_BOOT_VERSION.intelarm64-macosx.dmg/download" >&2 || return 1
    [ "$(shasum -a 256 "$dir/fpc-boot.dmg" | cut -d' ' -f1)" = "$FPC_BOOT_SHA256" ] \
      || { echo "  Checksum mismatch for the FPC bootstrap download." >&2; rm -f "$dir/fpc-boot.dmg"; return 1; }
    hdiutil attach -nobrowse -readonly -mountpoint "$dir/mnt" "$dir/fpc-boot.dmg" >/dev/null || return 1
    rm -rf "$dir/boot"
    pkgutil --expand-full "$dir"/mnt/*.mpkg/Contents/Packages/*.pkg "$dir/boot" >&2
    local ok=$?
    hdiutil detach "$dir/mnt" >/dev/null
    rm -f "$dir/fpc-boot.dmg"
    [ $ok -eq 0 ] || return 1
  fi
  sdk="$(xcrun --show-sdk-path)" || return 1
  # The unpacked compiler has no configuration; fpc.cfg beside the binary is read first.
  printf '%s\n' "-Fu$root/lib/fpc/$FPC_BOOT_VERSION/units/\$fpctarget/*" "-XR$sdk" \
    > "$root/lib/fpc/$FPC_BOOT_VERSION/fpc.cfg"
  printf '%s\n' "$root/lib/fpc/$FPC_BOOT_VERSION/$ppc"
}

# Native macOS cross builds: bootstrap, then build the pinned FPC source once.
darwin_fpc() {  # $1 = cpu; prints the compiler path
  local host dir src boot
  host="$(uname -m)"; [ "$host" = arm64 ] && host=aarch64
  dir="$PWD/$OUTDIR/toolchain"; src="$dir/fpc-$FPC_COMMIT"
  if [ ! -x "$dir/fpc/bin/fpcnative" ] || [ ! -d "$dir/fpc/lib/fpc/3.3.1/units/$1-darwin" ]; then
    boot="$(darwin_bootstrap "$dir")" || return 1
    local sdk; sdk="$(xcrun --show-sdk-path)" || return 1
    mkdir -p "$dir/fpc/bin" || return 1
    if [ ! -d "$src" ]; then
      echo ">> Downloading FPC source $FPC_COMMIT" >&2
      curl -fSL --retry 3 -o "$dir/fpc.tar.gz" \
        "https://gitlab.com/freepascal.org/fpc/source/-/archive/$FPC_COMMIT/source-$FPC_COMMIT.tar.gz" >&2 || return 1
      mkdir -p "$src" && tar -xzf "$dir/fpc.tar.gz" -C "$src" --strip-components=1 || return 1
      rm -f "$dir/fpc.tar.gz"
    fi
    if [ ! -x "$dir/fpc/bin/fpcnative" ]; then
      echo ">> Building native FPC (log: $dir/native.log)" >&2
      ( cd "$src" && make all install FPC="$boot" OPT="-XR$sdk" OVERRIDEVERSIONCHECK=1 \
          INSTALL_PREFIX="$dir/fpc" ) >"$dir/native.log" 2>&1 || { tail -20 "$dir/native.log" >&2; return 1; }
      local ppc=ppca64; [ "$host" = x86_64 ] && ppc=ppcx64
      ln -sf "$dir/fpc/lib/fpc/3.3.1/$ppc" "$dir/fpc/bin/fpcnative"
    fi
    if [ "$1" != "$host" ]; then
      echo ">> Building FPC cross compiler for $1-darwin (log: $dir/$1.log)" >&2
      local soft=""; [ "$1" = x86_64 ] && soft=-dFPC_SOFT_FPUX80
      ( cd "$src" && make distclean >/dev/null 2>&1; make crossall crossinstall CPU_TARGET="$1" OS_TARGET=darwin \
          PP="$dir/fpc/bin/fpcnative" OPT="-XR$sdk $soft" CROSSOPT="-XR$sdk" OVERRIDEVERSIONCHECK=1 \
          INSTALL_PREFIX="$dir/fpc" ) >"$dir/$1.log" 2>&1 || { grep -E 'Fatal|Error:' "$dir/$1.log" | head >&2; return 1; }
    fi
  fi
  printf '%s\n' "$dir/fpc/bin/fpcnative"
}

# Runs "$2.." with FPC and FPCFLAGS set to the pinned macOS toolchain for cpu $1.
with_darwin_fpc() {
  local cpu="$1" compiler sdk ppc; shift
  compiler="$(darwin_fpc "$cpu")" && sdk="$(xcrun --show-sdk-path)" || return 1
  local root="${compiler%/bin/*}/lib/fpc/3.3.1"
  case "$cpu" in x86_64) ppc=ppcrossx64 ;; aarch64) ppc=ppca64 ;; esac
  [ -x "$root/$ppc" ] || ppc=ppcx64
  local FPC="$root/$ppc"
  local FPCFLAGS="$FPCFLAGS -n -Fu$root/units/$cpu-darwin -Fu$root/units/$cpu-darwin/* -XR$sdk"
  "$@"
}

build_darwin() {  # $1 = entry
  local label cpu os flags code
  IFS='|' read -r label cpu os flags code <<< "$1"
  if [ "$(uname -s)" != Darwin ]; then
    echo ">> Skipping $label: needs a macOS host"
    report_line SKIP "$1" "needs a macOS host"
    return
  fi
  if ! with_darwin_fpc "$cpu" build_recorded "$1"; then
    echo "!! $label failed"; report_line FAIL "$1" "macOS toolchain"
  fi
}

# Build the given codes, choosing Docker, native macOS or the local compiler per target.
build_codes() {  # $@ = codes
  local code entry label cpu os docker_codes=()
  REPORT="$OUTDIR/all/cross-build-report.txt"
  mkdir -p "$OUTDIR/all" || return 1
  if [ -z "${WELITE_IN_CROSS:-}" ]; then : > "$REPORT"; fi
  for code in "$@"; do
    entry="$(platform_by_code "$code")" || { echo "Unknown platform code: $code"; return 2; }
    IFS='|' read -r label cpu os _ _ <<< "$entry"
    if [[ " $UNSUPPORTED " == *" $code "* ]]; then
      local why="FreePascal has no $cpu-$os compiler"
      [ "$os" = go32v2 ] && why="FreePascal has no Sockets or Process unit for DOS"
      echo ">> Skipping $label: $why"
      report_line SKIP "$entry" "$why"
    elif [ "$os" = darwin ]; then
      build_darwin "$entry"
    elif [ -n "${WELITE_IN_CROSS:-}" ] || [ "${WELITE_CROSS:-}" = local ]; then
      build_recorded "$entry"
    else
      docker_codes+=("$code")
    fi
  done
  [ "${#docker_codes[@]}" -gt 0 ] && build_in_docker "${docker_codes[@]}"
  [ -n "${WELITE_IN_CROSS:-}" ] && return 0
  if grep -q '^OK  *ami68k ' "$REPORT"; then
    package_amiga || report_line FAIL "$(platform_by_code ami68k)" "Amiga sqlite3 and data drawer"
  fi
  local ok fail skip
  ok=$(grep -c '^OK ' "$REPORT"); fail=$(grep -c '^FAIL ' "$REPORT"); skip=$(grep -c '^SKIP ' "$REPORT")
  echo "== done: $ok built, $fail failed, $skip skipped =="
  echo "== report: $REPORT"
  [ "$fail" -eq 0 ] && [ "$ok" -gt 0 ]
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

# AmigaOS m68k has no SQLite library to link: build the sqlite3 command WeLite runs
# there, and put it with everything else the server reads in build/all/ami68k/.
package_amiga() {
  local dir="$OUTDIR/toolchain" drawer="$OUTDIR/all/ami68k"
  local zip="$dir/sqlite-amalgamation-$SQLITE_VERSION.zip"
  ensure_docker || return 1
  if [ ! -f "$dir/sqlite-amalgamation-$SQLITE_VERSION/shell.c" ]; then
    mkdir -p "$dir" || return 1
    echo ">> Downloading SQLite $SQLITE_VERSION"
    curl -fSL --retry 3 -o "$zip" "https://sqlite.org/$SQLITE_YEAR/sqlite-amalgamation-$SQLITE_VERSION.zip" || return 1
    [ "$(sha256_of "$zip")" = "$SQLITE_SHA256" ] \
      || { echo "  Checksum mismatch for SQLite."; rm -f "$zip"; return 1; }
    unzip -oq "$zip" -d "$dir" && rm -f "$zip" || return 1
  fi
  echo ">> Building AmigaOS m68k sqlite3 -> $drawer/sqlite3"
  docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:/work" "$AMIGA_GCC_IMAGE" \
    sh /work/releases/amiga/sqlite.sh "/work/$dir/sqlite-amalgamation-$SQLITE_VERSION" "/work/$drawer/sqlite3" || return 1
  rm -rf "$drawer/public" "$drawer/i18n" "$drawer/src"
  mkdir -p "$drawer/src" || return 1
  cp -R public i18n "$drawer/" && cp src/schema.sql "$drawer/src/" || return 1
  cp "$BINDIR/unifont.gz" "$BINDIR/unifup.gz" "$BINDIR/unifont.txt" "$drawer/" || return 1
  echo "   copy the whole $drawer/ drawer to the Amiga"
}

build_all() {
  local entry codes=()
  for entry in "${PLATFORMS[@]}"; do codes+=("${entry##*|}"); done
  build_codes "${codes[@]}"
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
    build_codes "${PLATFORMS[$((n - 1))]##*|}"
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
Usage: ./build.sh [all|current|select|install-toolchains|help|CODE...]

  all               cross-compile every platform in the matrix
  current           build for the host platform
  select            print the platform menu once and select interactively
  install-toolchains install FPC cross-compilers locally (fpcupdeluxe)
  CODE...           build the given platform codes (e.g. ami68k amios4 linx64)
  help              print this usage

Cross builds use Docker (installed if missing); macOS targets need a macOS host.
Binaries are saved to build/all/<code>/, with build/all/cross-build-report.txt.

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
  *)
    for code in "$@"; do
      platform_by_code "$code" >/dev/null || { echo "Unknown command: $code"; print_usage; exit 2; }
    done
    build_codes "$@"; exit $? ;;
esac

while true; do
  cat <<MENU

  WeKan-Lite build  (fpc: $FPC)
  1) Build for current platform
  2) Run at current platform
  3) Create example kanban
  4) Build for all platforms
  5) Select platform and build for it
  6) Install local FPC cross-compilers via fpcupdeluxe (Ubuntu amd64/arm64)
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
