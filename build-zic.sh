#!/bin/sh
# Rebuild bin/zic-* from upstream tz as static musl binaries. Needs git, make and zig.
# usage: ./build-zic.sh [tz tag]     (ZIG="python3 -m ziglang" also works)
set -eu
VERSION=${1:-2026f}
ZIG=${ZIG:-zig}
ROOT=$(cd "$(dirname "$0")" && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

git clone -q --depth 1 --branch "$VERSION" https://github.com/eggert/tz "$WORK/tz"
cd "$WORK/tz"
make -s version.h tzdir.h
for t in arm64:aarch64-linux-musl arm:arm-linux-musleabi x64:x86_64-linux-musl x86:x86-linux-musl; do
    $ZIG cc -target "${t#*:}" -static -O2 -s zic.c -o "$ROOT/bin/zic-${t%%:*}"
done
