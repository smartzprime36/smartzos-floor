# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 SmartzOS (https://github.com/smartzprime36/smartzos-floor)

PKG_NAME="evsieve"
PKG_VERSION="1.4.0"
PKG_SHA256="c667d1b60f887342653e5816b44b2848c260e44f8583f942fcc451272de4c3b0"
PKG_ARCH="aarch64"
PKG_LICENSE="GPL-2.0-or-later"
PKG_SITE="https://github.com/KarsMulder/evsieve"
PKG_URL="https://github.com/KarsMulder/evsieve/archive/v${PKG_VERSION}.tar.gz"
PKG_DEPENDS_TARGET="toolchain libevdev"
PKG_DEPENDS_UNPACK="rustc-snapshot rust-std-snapshot rust-std-aarch64-snapshot cargo-snapshot"
PKG_LONGDESC="Remaps controller and keyboard events. Tunnel City needs it to start."
PKG_TOOLCHAIN="manual"

# The floor does not compile Rust anywhere else, and building the compiler
# (cargo:host) would add hours. This uses Rust's own prebuilt release, at the
# version and checksums already pinned in packages/rust.
EVSIEVE_RUST_TARGET="aarch64-unknown-linux-gnu"

pre_make_target() {
  EVSIEVE_RUST="${PKG_BUILD}/.rust"
  local p
  for p in rustc-snapshot rust-std-snapshot rust-std-aarch64-snapshot cargo-snapshot; do
    "$(get_build_dir ${p})/install.sh" --prefix="${EVSIEVE_RUST}" --disable-ldconfig
  done
}

make_target() {
  cd ${PKG_BUILD}

  export CARGO_HOME="${PKG_BUILD}/.cargo_home"
  export CARGO_TARGET_DIR="${PKG_BUILD}/.target"
  export RUSTC="${EVSIEVE_RUST}/bin/rustc"
  export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="${CC}"
  export CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER="${HOST_CC}"
  unset RUST_TARGET_PATH

  "${EVSIEVE_RUST}/bin/cargo" build \
    --target ${EVSIEVE_RUST_TARGET} \
    --release \
    --locked
}

makeinstall_target() {
  mkdir -p ${INSTALL}/usr/bin
    cp ${PKG_BUILD}/.target/${EVSIEVE_RUST_TARGET}/release/evsieve ${INSTALL}/usr/bin/
}
