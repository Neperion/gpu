#!/bin/sh
# Builds gpu's wgpu-native: the v29.0.0.0 release with the patches here
# (pipeline caches: Vulkan's exposed, Direct3D 12's made), zipped in the
# release's own layout (include/webgpu, lib, wgpu-native-meta).
#
#   docs/pipeline-cache/build.sh RUST-TARGET OUT.zip
#   e.g. docs/pipeline-cache/build.sh x86_64-pc-windows-gnu /tmp/wgpu-windows-x86_64-gnu-release.zip
#
# Needs git, cargo with the target added (`rustup target add ...`),
# clang (for bindgen), zip, and for Windows MinGW's gcc.
set -eu
target=$1
out=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
here=$(cd "$(dirname "$0")" && pwd)
version=v29.0.0.0
crates=29.0.1
work=${WORK:-$(mktemp -d)}

if [ ! -d "$work/wgpu-native" ]; then
    git -c advice.detachedHead=false clone -q --depth 1 --branch $version https://github.com/gfx-rs/wgpu-native "$work/wgpu-native"
    git -C "$work/wgpu-native" submodule update -q --init --depth 1 ffi/webgpu-headers
    (cd "$work/wgpu-native" && git apply "$here/wgpu-native.patch")
fi
cd "$work/wgpu-native"
# its rust-toolchain.toml pins a Rust: the target goes on that one
rustup target add "$target" >/dev/null 2>&1 || true
cargo fetch -q
registry=$(cargo metadata --format-version 1 | sed 's/,/\n/g' | sed -n "s|.*\"manifest_path\":\"\(.*\)/wgpu-hal-$crates/Cargo.toml\".*|\1|p" | head -1)
for crate in wgpu-hal wgpu-core; do
    if [ ! -d "$work/$crate" ]; then
        cp -r "$registry/$crate-$crates" "$work/$crate"
        (cd "$work/$crate" && git apply "$here/$crate.patch")
    fi
done
if ! grep -q '^\[patch.crates-io\]' Cargo.toml; then
    printf '\n[patch.crates-io]\nwgpu-hal = { path = "../wgpu-hal" }\nwgpu-core = { path = "../wgpu-core" }\n' >> Cargo.toml
fi
cargo build -q --release --target "$target"

pack=$(mktemp -d)
mkdir -p "$pack/include/webgpu" "$pack/lib" "$pack/wgpu-native-meta"
cp ffi/wgpu.h ffi/webgpu-headers/webgpu.h "$pack/include/webgpu/"
cp ffi/webgpu-headers/webgpu.yml "$pack/wgpu-native-meta/"
echo "$version+gpu-cache" > "$pack/wgpu-native-meta/wgpu-native-git-tag"
for f in libwgpu_native.so libwgpu_native.dylib libwgpu_native.a wgpu_native.dll libwgpu_native.dll.a; do
    if [ -f "target/$target/release/$f" ]; then cp "target/$target/release/$f" "$pack/lib/"; fi
done
rm -f "$out"
(cd "$pack" && zip -qr -X "$out" .)
echo "$out"
