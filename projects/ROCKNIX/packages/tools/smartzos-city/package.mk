# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (C) 2026 SmartzOS (https://github.com/smartzprime36/smartzos-floor)

PKG_NAME="smartzos-city"
PKG_VERSION="0.4.1"
PKG_LICENSE="GPL-2.0-or-later"
PKG_SITE=""
PKG_URL=""
PKG_DEPENDS_TARGET="toolchain systemd Python3 bash mpv busybox evsieve autostart sway"
PKG_LONGDESC="Opens Tunnel City at power-on after a self-check, then the games menu. The city's own files come in the kit, not here."
PKG_TOOLCHAIN="manual"

# system.d, autostart and profile.d are copied by scripts/install.
makeinstall_target() {
  mkdir -p ${INSTALL}/usr/lib/smartzos/bin
  cp ${PKG_DIR}/sources/boot_self.py ${PKG_DIR}/sources/first_stone.py ${PKG_DIR}/sources/city_mark.py ${PKG_DIR}/sources/city_run.py ${PKG_DIR}/sources/fonts.conf ${INSTALL}/usr/lib/smartzos
  cp ${PKG_DIR}/sources/bin/mpv ${INSTALL}/usr/lib/smartzos/bin
  chmod 0644 ${INSTALL}/usr/lib/smartzos/*.py ${INSTALL}/usr/lib/smartzos/fonts.conf
  chmod 0755 ${INSTALL}/usr/lib/smartzos/bin/mpv
}
