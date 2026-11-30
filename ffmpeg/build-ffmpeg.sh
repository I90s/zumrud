#!/bin/bash
# Builds a minimal LGPL FFmpeg (decoders only) and dav1d (BSD) as static libraries.
# Requires: Xcode, meson, ninja, pkg-config  (brew install meson ninja pkgconf)
set -euo pipefail
FFMPEG_TAG=n7.1.5
DAV1D_TAG=1.5.5
MIN_IOS=17.0
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/build/ffmpeg-src"
OUT="$ROOT/Vendor/ffmpeg"
JOBS=$(sysctl -n hw.ncpu)
mkdir -p "$WORK"
[ -d "$WORK/ffmpeg" ] || git clone -q --depth 1 -b "$FFMPEG_TAG" https://github.com/FFmpeg/FFmpeg.git "$WORK/ffmpeg"
[ -d "$WORK/dav1d" ] || git clone -q --depth 1 -b "$DAV1D_TAG" https://github.com/videolan/dav1d.git "$WORK/dav1d"

build() { # sdk target-triple
  local SDK=$1 TRIPLE=$2 PREFIX="$OUT/$1"
  local SYSROOT; SYSROOT=$(xcrun --sdk "$SDK" --show-sdk-path)
  local CC; CC=$(xcrun --sdk "$SDK" -f clang)
  rm -rf "$PREFIX"; mkdir -p "$PREFIX"

  cat > "$WORK/cross-$SDK.txt" <<EOF
[binaries]
c = ['$CC', '-target', '$TRIPLE', '-isysroot', '$SYSROOT']
ar = '$(xcrun --sdk "$SDK" -f ar)'
strip = '$(xcrun --sdk "$SDK" -f strip)'
[host_machine]
system = 'darwin'
subsystem = 'ios'
kernel = 'xnu'
cpu_family = 'aarch64'
cpu = 'arm64'
endian = 'little'
EOF
  rm -rf "$WORK/dav1d-$SDK"
  meson setup "$WORK/dav1d-$SDK" "$WORK/dav1d" --cross-file "$WORK/cross-$SDK.txt" \
    --prefix "$PREFIX" --libdir lib --buildtype release --default-library static \
    -Denable_tools=false -Denable_tests=false >"$WORK/dav1d.log" 2>&1 || { tail -40 "$WORK/dav1d.log"; exit 1; }
  ninja -C "$WORK/dav1d-$SDK" install >>"$WORK/dav1d.log" 2>&1 || { tail -40 "$WORK/dav1d.log"; exit 1; }

  rm -rf "$WORK/ff-$SDK"; mkdir -p "$WORK/ff-$SDK"; cd "$WORK/ff-$SDK"
  # A fixed pkg-config dir keeps the host's Homebrew libraries out of the build.
  PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig" "$WORK/ffmpeg/configure" \
    --prefix="$PREFIX" --enable-cross-compile --target-os=darwin --arch=arm64 \
    --cc="$CC -target $TRIPLE" --sysroot="$SYSROOT" \
    --extra-cflags="-fno-common" \
    --pkg-config=pkg-config --pkg-config-flags=--static \
    --enable-static --disable-shared --enable-pic --disable-debug \
    --disable-everything --disable-programs --disable-doc --disable-network \
    --disable-autodetect --enable-zlib --disable-avdevice --disable-avfilter --disable-postproc \
    --enable-libdav1d --enable-protocol=file \
    --enable-demuxer=matroska,avi,mov,mpegts,mpegps,flv,ogg,asf,m4v,h264,hevc \
    --enable-muxer=mov \
    --enable-decoder=vp8,vp9,libdav1d,h264,hevc,mpeg4,msmpeg4v1,msmpeg4v2,msmpeg4v3,mjpeg,h263,mpeg1video,mpeg2video,wmv1,wmv2,wmv3,vc1,flv,theora,rawvideo,png,huffyuv,ffvhuff,ffv1,utvideo,prores,dvvideo,cinepak,indeo5 \
    --enable-decoder=opus,vorbis,aac,mp3float,mp2float,ac3,eac3,dca,flac,alac,wmav1,wmav2,pcm_s16le,pcm_s16be,pcm_s24le,pcm_s32le,pcm_f32le,pcm_u8,pcm_alaw,pcm_mulaw,adpcm_ms,adpcm_ima_wav \
    --enable-parser=vp8,vp9,av1,h264,hevc,mpeg4video,mjpeg,mpegvideo,vc1,opus,vorbis,aac,mpegaudio,ac3,dca,flac,png,h263 \
    --enable-bsf=extract_extradata,h264_mp4toannexb,hevc_mp4toannexb,vp9_superframe,vp9_superframe_split,aac_adtstoasc,mpeg4_unpack_bframes \
    > configure.log 2>&1 || { tail -40 configure.log; tail -30 ffbuild/config.log; exit 1; }
  make -j"$JOBS" >make.log 2>&1 || { tail -40 make.log; exit 1; }
  make install >>make.log 2>&1
  cd "$ROOT"
}
build iphoneos arm64-apple-ios$MIN_IOS
build iphonesimulator arm64-apple-ios$MIN_IOS-simulator
ls -la "$OUT"/*/lib/*.a
