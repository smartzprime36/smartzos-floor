# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (C) 2026 SmartzOS (https://github.com/smartzprime36/smartzos-floor)

PKG_NAME="smartzos-notice"
PKG_VERSION="0.4"
PKG_LICENSE="GPL-2.0-or-later"
PKG_SITE=""
PKG_URL=""
PKG_DEPENDS_TARGET="toolchain systemd Python3 pygame busybox autostart smartzos-city"
PKG_LONGDESC="Full-screen notices before the games menu: city closed, system not ready, low battery, Master card left closed."
PKG_TOOLCHAIN="manual"

# system.d and autostart are copied by scripts/install.
makeinstall_target() {
  mkdir -p ${INSTALL}/usr/lib/smartzos/pictures
  cp ${PKG_DIR}/sources/notice.py ${INSTALL}/usr/lib/smartzos
  cp ${PKG_DIR}/sources/pictures/*.png ${INSTALL}/usr/lib/smartzos/pictures
  chmod 0644 ${INSTALL}/usr/lib/smartzos/notice.py ${INSTALL}/usr/lib/smartzos/pictures/*.png
}
