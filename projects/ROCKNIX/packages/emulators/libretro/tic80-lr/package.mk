# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2023 JELOS (https://github.com/JustEnoughLinuxOS)
#
# SMARTZOS RUN 5 CHANGE (ruled Dec 9, 2026, 22:54 ET — Smartz):
# the AUTHORING build supersedes the player-only build. Same source,
# same version pin as the tree's tic80-lr; the recipe change is:
#   BUILD_EDITORS=ON, BUILD_SDL=ON, BUILD_TOOLS=ON,
#   PKG_DEPENDS_TARGET gains SDL2, and makeinstall_target also
#   installs the standalone tic80 SDL binary (the authoring app)
#   beside the libretro core. There is exactly ONE tic80 package.
# Evidence: TREE-CHECKED — the unmodified original was read verbatim
# from smartzos-house (projects/ROCKNIX/packages/emulators/libretro/
# tic80-lr/package.mk) on Dec 10, 2026; only the lines named above
# differ. First-build verification owed: the SDL binary's build
# artifact path (assumed bin/tic80 beside bin/tic80_libretro.so) and
# the editors' on-device file access.

PKG_NAME="tic80-lr"
PKG_VERSION="7020500a6e88f6ee91301933bb77f082a10e10f5"
PKG_LICENSE="MIT"
PKG_SITE="https://github.com/nesbox/TIC-80"
PKG_URL="${PKG_SITE}.git"
PKG_DEPENDS_TARGET="toolchain SDL2"
PKG_LONGDESC="TIC-80 is a fantasy computer for making, playing and sharing tiny games. (SmartzOS: authoring build — editors + SDL app.)"
GET_HANDLER_SUPPORT="git"

PKG_CMAKE_OPTS_TARGET="-DBUILD_DEMO_CARTS=OFF \
                       -DBUILD_EDITORS=ON \
                       -DBUILD_LIBRETRO=ON \
                       -DBUILD_PLAYER=OFF \
                       -DBUILD_PRO=OFF \
                       -DBUILD_SDL=ON \
                       -DBUILD_SDLGPU=OFF \
                       -DBUILD_SOKOL=OFF \
                       -DBUILD_STATIC=ON \
                       -DBUILD_TOOLS=ON \
                       -DBUILD_TOUCH_INPUT=ON \
                       -DBUILD_WITH_ALL=OFF \
                       -DBUILD_WITH_FENNEL=ON \
                       -DBUILD_WITH_JANET=OFF \
                       -DBUILD_WITH_LUA=ON \
                       -DBUILD_WITH_MRUBY=OFF \
                       -DBUILD_WITH_POCKETPY=OFF \
                       -DBUILD_WITH_QUICKJS=OFF \
                       -DBUILD_WITH_SCHEME=OFF \
                       -DBUILD_WITH_SQUIRREL=OFF \
                       -DBUILD_WITH_WASM=OFF \
                       -DBUILD_WITH_WREN=ON \
                       -DBUILD_WITH_ZLIB=ON \
                       -DCMAKE_BUILD_TYPE=Release"

makeinstall_target() {
  mkdir -p ${INSTALL}/usr/lib/libretro
  cp ${PKG_BUILD}/.${TARGET_NAME}/bin/tic80_libretro.so ${INSTALL}/usr/lib/libretro/tic80_libretro.so
  # SmartzOS authoring app (SDL build) — the making tool, beside the core.
  mkdir -p ${INSTALL}/usr/bin
  cp ${PKG_BUILD}/.${TARGET_NAME}/bin/tic80 ${INSTALL}/usr/bin/tic80
}
