# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (C) 2026 SmartzOS (https://github.com/smartzprime36/smartzos-floor)

PKG_NAME="es-theme-smartzos"
PKG_VERSION="1.0"
PKG_LICENSE="OFL-1.1"
PKG_SITE=""
PKG_URL=""
PKG_DEPENDS_TARGET="toolchain"
PKG_LONGDESC="SmartzOS theme for the games menu. userconfig-setup lists it and selects it on a new card."
PKG_TOOLCHAIN="manual"

makeinstall_target() {
  mkdir -p ${INSTALL}/usr/share/themes/${PKG_NAME}
  cp -r ${PKG_DIR}/sources/* ${INSTALL}/usr/share/themes/${PKG_NAME}
}
