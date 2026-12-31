# WeLite cross-build image: FPC trunk plus binutils, vasm, vlink and target
# libraries, all from pinned sources. Works on amd64 and arm64 hosts.
# build.sh builds it automatically; see docs/cross.md.
FROM debian:bookworm AS base
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential ca-certificates curl unzip xz-utils texinfo fp-compiler-3.2.2 \
      gcc-x86-64-linux-gnu gcc-aarch64-linux-gnu gcc-arm-linux-gnueabihf \
      gcc-powerpc64le-linux-gnu \
      libc6-dev-amd64-cross libc6-dev-arm64-cross libc6-dev-armhf-cross \
      libc6-dev-powerpc-cross libc6-dev-ppc64el-cross \
      binutils-i686-linux-gnu lld-19 \
 && ln -s /usr/bin/ld.lld-19 /usr/local/bin/x86_64-openbsd-ld.lld
WORKDIR /src

# Verify every download against the recorded checksum.
RUN printf '%s\n' '#!/bin/sh' 'set -e' \
      'curl -fsSL --retry 8 --retry-delay 5 -o "$2" "$1"' \
      'echo "$3  $2" | sha256sum -c -' >/usr/local/bin/fetch && chmod +x /usr/local/bin/fetch

FROM base AS binutils
RUN fetch https://ftpmirror.gnu.org/binutils/binutils-2.45.tar.xz binutils.tar.xz \
      c50c0e7f9cb188980e2cc97e4537626b1672441815587f1eab69d2a1bfbef5d2 \
 && tar xf binutils.tar.xz
RUN set -e; for t in x86_64-freebsd14:x86_64-freebsd aarch64-freebsd14:aarch64-freebsd \
      x86_64-netbsd:x86_64-netbsd x86_64-openbsd:x86_64-openbsd \
      x86_64-unknown-haiku:x86_64-haiku i386-msdosdjgpp:i386-go32v2 \
      powerpc-linux-gnu:powerpc-linux m68k-elf:m68k-amiga; do \
      mkdir -p "build-${t#*:}" && cd "build-${t#*:}"; \
      ../binutils-2.45/configure --target="${t%:*}" --program-prefix="${t#*:}-" \
        --prefix=/opt/cross --disable-nls --disable-werror --disable-gdb \
        --disable-gprof --disable-gprofng --disable-sim >/dev/null; \
      make -j"$(nproc)" MAKEINFO=true >/dev/null; make MAKEINFO=true install >/dev/null; \
      cd ..; rm -rf "build-${t#*:}"; \
    done

FROM base AS vtools
RUN fetch https://github.com/leffmann/vasm/archive/685a87e5ed14285350ccdb6581c9771bc8df6c7d.tar.gz vasm.tgz \
      ecb4f395e6ef41f8d73014b8494c6097a3e63b74b2272e79dcf32a66b86c1314 \
 && fetch https://github.com/leffmann/vlink/archive/d78459de313df5fd850f4c240aad8b00b65526ac.tar.gz vlink.tgz \
      13e167bcfee7de80c496c3671068a3052ce17dc5ba4914d60bbc4109393dff82 \
 && mkdir vasm vlink && tar xzf vasm.tgz -C vasm --strip-components=1 \
 && tar xzf vlink.tgz -C vlink --strip-components=1 \
 && make -C vasm CPU=m68k SYNTAX=std && make -C vlink \
 && mkdir -p /out && cp vasm/vasmm68k_std vlink/vlink /out/

FROM base AS collectaros
# AROS links through its own ld wrapper; build it from the AROS sources.
RUN set -e; B=https://raw.githubusercontent.com/aros-development-team/AROS/86d7bd64b1506af7a98769f273eb0f2420b58624/tools/collect-aros; \
    for l in collect-aros.c:b3438408a1487ff082bbacf55065f9e1efa4d259d8b2d515ccfd5507019145ab \
      gensets.c:f4a83629891a1d0b617b34546e4b9b3611af0a4773f86c559e52165bbcef4394 \
      misc.c:d7c4b3d6b8f5992d9f2042b4fcf6f5a3cb8bbb9a6b0d00cd03d63e49f1c55fc9 \
      backend-generic.c:d7a558816e16617034b6ce34ca77bd11f14c360e48670cc0e8df6fc80bf7adb3 \
      docommand-exec.c:874d06d0c78fb29dd4bb33034c7a5a67462d53322c4dc335e62ea1beba91ee66 \
      backend.h:2fb4d83bc11bb02ab84db7101674ba71365577835d471f55133b404ad0b06fe2 \
      docommand.h:70c1173325ce4d2c86bf9efb90fefa81a57f459eba0b1428ef59b19a8323395c \
      gensets.h:e74e1384e51e2064bde799874a2de3a9d394f55d9dec6425031379fe180fe593 \
      ldscript.h:4727127c2a832081baf9cff731680dab5f22770ceb15681e601b16eaaba3fe69 \
      misc.h:85499c78a9ea29d4019a328d4aa99a4175e6f650ad5684f8e52542a9d5a2360f \
      env.h.in:2b292b34e6e6c2bd56c03d848ab299bb188cf01c0466558bcde3a3b6a8e17a15; do \
      fetch "$B/${l%%:*}" "${l%%:*}" "${l##*:}"; \
    done; \
    mkdir -p /out; for cpu in i386 x86_64; do \
      sed "s/@aros_target_cpu@/$cpu/g; s/@aros_toolchain@/gnu/g" env.h.in >env.h; \
      gcc -O2 -D_STANDALONE_ -DOBJLIBDIR='"."' -I. -o "/out/$cpu-aros-collect-aros" \
        collect-aros.c gensets.c misc.c backend-generic.c docommand-exec.c; \
    done

FROM base AS libs
RUN set -e; B=https://github.com/LongDirtyAnimAlf/fpcupdeluxe/releases/download/crosslibs_all; \
    for l in x86_64-freebsd:FreeBSD_AMD64_FreeBSD_14:a58f5f05711d1fe5cef84e4616e202b3a8700a33bf7bc42704eb486940447416 \
      aarch64-freebsd:FreeBSD_AArch64_FreeBSD_14:ebe9811208d9038162e57150adaf9093fcdc78f93bc2048278fc890b72db80e5 \
      x86_64-netbsd:NetBSD_AMD64_NetBSD_0903:6089fb274efce456f3852eb951b7bdf19b7bdbc21bac6ecb56aef11722d64f9b \
      x86_64-openbsd:OpenBSD_AMD64_OpenBSD_0709:33b1ca94d8e215ee3058a8780e8f66f4405eea8773724067f715e55bc340e3cc \
      x86_64-haiku:Haiku_AMD64_QT6:baa741854d096e7451a87d29708d7d95b007a6ef0958d795a52ac9d6ae040402; do \
      t="${l%%:*}"; z="${l#*:}"; z="${z%:*}"; sum="${l##*:}"; \
      fetch "$B/$z.zip" "$z.zip" "$sum"; mkdir -p "/opt/libs/$t"; \
      unzip -q -o -j "$z.zip" -d "/opt/libs/$t"; rm "$z.zip"; \
    done

FROM base AS native
RUN fetch https://gitlab.com/freepascal.org/fpc/source/-/archive/72eb1bc500bdb43881d8b7c37d99a61cf9a076ba/source-72eb1bc500bdb43881d8b7c37d99a61cf9a076ba.tar.gz fpc.tar.gz \
      58dd92618152cc01e1515ff3c8f495689e23d16ae1d25472d70e73ca280dc134 \
 && mkdir fpc && tar xzf fpc.tar.gz -C fpc --strip-components=1 && rm fpc.tar.gz \
 && make -C fpc all FPMAKEOPT="-T 8" >/tmp/native.log 2>&1 \
 && make -C fpc install INSTALL_PREFIX=/opt/fpc >>/tmp/native.log 2>&1 \
 || { grep -E -B5 'Error|Fatal' /tmp/native.log | head -60; exit 1; }
RUN set -e; cd /opt/fpc/lib/fpc/3.3.1; n="$(ls ppc*)"; \
    ln -s "/opt/fpc/lib/fpc/3.3.1/$n" /opt/fpc/bin/fpcnative

# The cross tools under one directory, named <cpu>-<os>-<tool>.
FROM native AS tools
COPY --from=binutils /opt/cross /opt/cross
COPY --from=vtools /out/ /opt/cross/bin/
COPY --from=collectaros /out/ /opt/cross/bin/
RUN set -e; cd /opt/cross/bin; \
    for p in x86_64-linux:x86_64-linux-gnu aarch64-linux:aarch64-linux-gnu \
      arm-linux:arm-linux-gnueabihf \
      powerpc64-linux:powerpc64le-linux-gnu i386-aros:i686-linux-gnu \
      x86_64-aros:x86_64-linux-gnu; do \
      for tool in as ld ar strip objcopy objdump nm ranlib; do \
        ln -sf "/usr/bin/${p#*:}-$tool" "${p%:*}-$tool"; \
      done; \
    done; \
    for p in powerpc-amiga powerpc-morphos; do \
      for tool in as ld ar strip objcopy nm ranlib; do \
        ln -sf "powerpc-linux-$tool" "$p-$tool"; \
      done; \
    done; \
    for p in m68k-amiga powerpc-amiga powerpc-morphos; do \
      ln -sf vlink "$p-vlink"; ln -sf vlink "$p-ld"; \
    done; \
    ln -sf vasmm68k_std m68k-amiga-vasmm68k_std
ENV PATH=/opt/cross/bin:/opt/fpc/bin:$PATH
COPY target.sh /usr/local/bin/fpc-target

# One stage per target so BuildKit can build them in parallel and cache them.
FROM tools AS linux-x64
RUN fpc-target x86_64 linux
FROM tools AS linux-a64
RUN fpc-target aarch64 linux
FROM tools AS linux-arm
RUN fpc-target arm linux "-CpARMV6 -CfVFPV2 -CaEABIHF"
FROM tools AS linux-ppc
RUN fpc-target powerpc linux
FROM tools AS linux-p64
RUN fpc-target powerpc64 linux "-Cb- -Caelfv2"
FROM tools AS fbsd-x64
RUN fpc-target x86_64 freebsd
FROM tools AS fbsd-a64
RUN fpc-target aarch64 freebsd
FROM tools AS nbsd-x64
RUN fpc-target x86_64 netbsd
FROM tools AS obsd-x64
RUN fpc-target x86_64 openbsd
FROM tools AS win32
RUN fpc-target i386 win32
FROM tools AS win64
RUN fpc-target x86_64 win64
FROM tools AS dos
RUN fpc-target i386 go32v2
FROM tools AS haiku
RUN fpc-target x86_64 haiku
FROM tools AS amiga68k
RUN fpc-target m68k amiga "-Avasm -XV"
FROM tools AS amigappc
RUN fpc-target powerpc amiga "-XV"
FROM tools AS morphos
RUN fpc-target powerpc morphos "-XV"
FROM tools AS aros-x86
RUN fpc-target i386 aros
FROM tools AS aros-x64
RUN fpc-target x86_64 aros

FROM tools
COPY --from=libs /opt/libs /opt/libs
COPY --from=linux-x64 /out/ /opt/fpc/
COPY --from=linux-a64 /out/ /opt/fpc/
COPY --from=linux-arm /out/ /opt/fpc/
COPY --from=linux-ppc /out/ /opt/fpc/
COPY --from=linux-p64 /out/ /opt/fpc/
COPY --from=fbsd-x64 /out/ /opt/fpc/
COPY --from=fbsd-a64 /out/ /opt/fpc/
COPY --from=nbsd-x64 /out/ /opt/fpc/
COPY --from=obsd-x64 /out/ /opt/fpc/
COPY --from=win32 /out/ /opt/fpc/
COPY --from=win64 /out/ /opt/fpc/
COPY --from=dos /out/ /opt/fpc/
COPY --from=haiku /out/ /opt/fpc/
COPY --from=amiga68k /out/ /opt/fpc/
COPY --from=amigappc /out/ /opt/fpc/
COPY --from=morphos /out/ /opt/fpc/
COPY --from=aros-x86 /out/ /opt/fpc/
COPY --from=aros-x64 /out/ /opt/fpc/
COPY fpc.cfg /etc/fpc.cfg
RUN set -e; cd /opt/fpc/bin; for f in /opt/fpc/lib/fpc/3.3.1/ppc*; do ln -sf "$f" .; done
# go32v2 installs 8.3 unit names, which a Linux-hosted compiler does not find.
RUN cd /opt/fpc/lib/fpc/3.3.1/units/i386-go32v2/rtl-objpas && cp dateutil.ppu dateutils.ppu
WORKDIR /work
