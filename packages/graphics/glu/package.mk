# SPDX-License-Identifier: GPL-2.0-or-later
# Copyright (C) 2009-2016 Stephan Raue (stephan@openelec.tv)
# Copyright (C) 2019-present Team LibreELEC (https://libreelec.tv)

PKG_NAME="glu"
PKG_VERSION="9.0.3"
PKG_SHA256="bd43fe12f374b1192eb15fe20e45ff456b9bc26ab57f0eee919f96ca0f8a330f"
PKG_LICENSE="OSS"
PKG_SITE="https://gitlab.freedesktop.org/mesa/glu/"
PKG_URL="https://mesa.freedesktop.org/archive/glu/glu-${PKG_VERSION}.tar.xz"
PKG_DEPENDS_TARGET="toolchain libglvnd mesa"
PKG_NEED_UNPACK="$(get_pkg_directory mesa)"
PKG_LONGDESC="libglu is the The OpenGL utility library"

if [ "${DISPLAYSERVER}" = "x11" ]; then
  PKG_MESON_OPTS_TARGET="-Dgl_provider=gl"
else
  PKG_MESON_OPTS_TARGET="-Dgl_provider=glvnd"
fi

# House fix (Dec 21, 2026): serialize glu's whole build. The configure-once
# guard above stopped the setup collision (Build #7: the second builder
# waited and passed), but both builders then installed at once and two
# meson installs stripped the same library in the same moment — "Could
# not strip file." This lock is held for the rest of the build process;
# the second builder waits, then finds every phase already done.
pre_configure_target() {
  exec 9>"${PKG_BUILD}/.house-glu.lock"
  flock 9
}

# House fix (Dec 20, 2026; v2 same day): glu is wanted by 50+ packages, and
# two builders can reach it in the same moment — its own plan job and a
# dependent's recursive build (Builds #3-#5 evidence: the second meson
# setup dies with "Some other Meson process is already using this build
# directory" and the builder aborts the whole build). Configure once: if
# the build directory is already configured, there is nothing to redo; if
# a setup is in flight, wait for it to land instead of colliding with it.
# The setup below is the framework's own default line, cross-file creation
# included — v1 of this fix omitted create_meson_conf_target and every
# setup failed on the missing meson.conf (Build #6 evidence).
configure_target() {
  cd "${PKG_BUILD}/.${TARGET_NAME}"
  _glu_try=0
  while [ ${_glu_try} -lt 12 ]; do
    if [ -f meson-private/build.dat ]; then
      return 0
    fi
    create_meson_conf_target ${TARGET} ${MESON_CONF}
    if CC="${HOST_CC}" CXX="${HOST_CXX}" meson setup ${TARGET_MESON_OPTS} --cross-file=${MESON_CONF} ${PKG_MESON_OPTS_TARGET} ${PKG_MESON_SCRIPT%/*}; then
      return 0
    fi
    _glu_try=$((_glu_try + 1))
    sleep 5
  done
  [ -f meson-private/build.dat ]
}
