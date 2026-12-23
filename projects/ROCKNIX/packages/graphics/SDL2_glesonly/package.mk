# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (C) 2024 ROCKNIX (https://github.com/ROCKNIX)

# Inherit nearly everything
OPENGL_SUPPORT=no
. $(get_pkg_directory SDL2)/package.mk

PKG_NAME="SDL2_glesonly"
PKG_DEPENDS_UNPACK+=" SDL2"

# House fix (Dec 23, 2026): serialize glesonly's whole build. This package
# is entered twice in one graph — its own plan task, and a nested
# dependency build inside install SDL2:target (SDL2's recipe adds
# SDL2_glesonly to PKG_DEPENDS_TARGET under PREFER_GLES) — and both
# entrants cmake-configure the same build directory. In Build #14 the two
# configures ran concurrently; one consumed the other's half-written
# CMakeCache and died on a bogus RPATH error at the generate step. The
# lock is taken in pre_build_target rather than glu's pre_configure_target
# (ddcc636e): this recipe inherits SDL2's pre_configure_target by sourcing
# its package.mk above, and redefining that hook here would silently drop
# SDL2's cmake options and RK patch step. scripts/build calls
# pre_build_target before configure, in the same shell that runs every
# later phase, so the fd — and the lock — is held across configure, make
# and makeinstall and released when the build process exits (glu's
# release model). The second entrant waits, then configures against a
# finished, internally consistent cache.
pre_build_target() {
  mkdir -p "${PKG_BUILD}"
  exec 9>"${PKG_BUILD}/.house-SDL2_glesonly.lock"
  flock 9
}

makeinstall_target() {
  mkdir -p "${INSTALL}/usr/lib/glesonly"
  cp -a libSDL2-2.0.so.0.* "${INSTALL}/usr/lib/glesonly/"
}

post_makeinstall_target() {
  :
}
