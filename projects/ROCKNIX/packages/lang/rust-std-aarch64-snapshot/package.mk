# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 SmartzOS (https://github.com/smartzprime36/smartzos-floor)

# Rust's own prebuilt standard library for 64-bit ARM. rust-std-snapshot only
# fetches the one for the build machine. Same Rust version, same source.
PKG_NAME="rust-std-aarch64-snapshot"
PKG_VERSION="$(get_pkg_version rust)"
PKG_SHA256="e9ac4ff3c87247a2195fcceddbf1bdeee5c4fd337f014d8f4c4e3ac99002021f"
PKG_LICENSE="MIT"
PKG_SITE="https://www.rust-lang.org"
PKG_URL="https://static.rust-lang.org/dist/rust-std-${PKG_VERSION}-aarch64-unknown-linux-gnu.tar.xz"
PKG_SOURCE_NAME="rust-std-aarch64-snapshot_${PKG_VERSION}.tar.xz"
PKG_LONGDESC="rust std library for aarch64 targets"
PKG_TOOLCHAIN="manual"
