#!/bin/sh
# Build the AmigaOS m68k sqlite3 command that WeLite runs for its database.
# Runs inside the amigadev/crosstools:m68k-amigaos image:
#   sqlite.sh <amalgamation-dir> <output-file>
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src=$1
out=$2
gcc=/opt/m68k-amigaos/bin/m68k-amigaos-gcc
flags="-noixemul -m68020 -msoft-float -O2 -fomit-frame-pointer -I$src
  -DSQLITE_THREADSAFE=0 -DSQLITE_OMIT_LOAD_EXTENSION -DSQLITE_OMIT_WAL
  -DSQLITE_MAX_MMAP_SIZE=0 -DSQLITE_MINIMUM_FILE_DESCRIPTOR=0
  -DSQLITE_TEMP_STORE=3 -DSQLITE_DEFAULT_MEMSTATUS=0
  -DSQLITE_EXTRA_INIT=wl_sqlite_init -DSQLITE_DISABLE_DIRSYNC -DHAVE_NANOSLEEP=0"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
$gcc $flags -DUSE_PREAD -Dpread=wl_pread -Dpwrite=wl_pwrite -c "$src/sqlite3.c" -o "$work/sqlite3.o"
$gcc $flags -Dmain=wl_shell_main -Dexit=wl_exit -Dsqlite3_open=wl_open \
  -Dsqlite3_open_v2=wl_open_v2 -Dsqlite3_close=wl_close \
  -c "$src/shell.c" -o "$work/shell.o"
$gcc $flags -c "$here/wlsqlite.c" -o "$work/wlsqlite.o"
$gcc -noixemul -m68020 -msoft-float -s "$work/wlsqlite.o" "$work/shell.o" "$work/sqlite3.o" -lm -o "$out"
