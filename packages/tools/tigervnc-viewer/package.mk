# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 SmartzOS house build
#
# SMARTZOS RUN 5 — THE VNC VIEWER, NAMED (ruled Dec 9, 2026, 22:27 ET
# — Smartz: bake the VNC viewer into the E′ floor, for the Window —
# seeing the laptop's screen on the Ultra. The E′ certificate carried
# the viewer UNNAMED: "named by the build manifest, not by this
# draft." This package is the naming.)
#
# THE NAME: TigerVNC's vncviewer.
# Provenance (tree-checked, Dec 10, 2026):
#   - The mirror tree contains NO VNC viewer package. The only "vnc"
#     hits are --disable-vnc flags in the qemu and xemu packages.
#   - The lineage's own TigerVNC record exists as a LibreELEC addon
#     (packages/addons/service/tigervnc in the upstream tree):
#     version 1.10.1, SHA-256
#     19fcc80d7d35dd58115262e53cac87d8903180261d94c2a6b0c19224f50b58c4,
#     licence GPL-2.0-or-later, source
#     github.com/TigerVNC/tigervnc — built there as a SERVER with
#     -DBUILD_VIEWER=off and PKG_ARCH="x86_64". This package takes
#     the same source and turns the viewer ON for aarch64/arm.
#
# THE NAMED GAP (the ruling's carried debt, printed, not hidden):
# vncviewer is an X11 application. The Ultra's shell is a
# framebuffer/SDL surface; the framebuffer display pairing for an
# X11 viewer is UNPROVEN. This recipe therefore also depends on the
# tree's X11 stack, and the pairing must be bench-proven (X server
# or Xvfb-class bridge on the device framebuffer) BEFORE the gate —
# if the pairing fails its proof, the viewer does not seat and the
# Window rides the proven slow-window route (mpv loadfile) instead.
# The recipe is honest about being the weak candidate of the pair
# ruled at 22:27 ET; it is staged so the proof can be attempted,
# not as a claim that the pairing works.

PKG_NAME="tigervnc-viewer"
PKG_VERSION="1.10.1"
PKG_SHA256="19fcc80d7d35dd58115262e53cac87d8903180261d94c2a6b0c19224f50b58c4"
PKG_LICENSE="GPL-2.0-or-later"
PKG_SITE="http://www.tigervnc.org"
PKG_URL="https://github.com/TigerVNC/tigervnc/archive/v${PKG_VERSION}.tar.gz"
PKG_DEPENDS_TARGET="toolchain cmake:host libX11 libXdamage libXext libXtst zlib libjpeg-turbo fltk gnutls"
PKG_LONGDESC="TigerVNC vncviewer: a high-performance, platform-neutral VNC viewer. (SmartzOS floor: the Window's receiving end — framebuffer pairing UNPROVEN, bench proof owed before the gate.)"
PKG_TOOLCHAIN="cmake"

PKG_CMAKE_OPTS_TARGET="-DBUILD_VIEWER=ON \
                       -DBUILD_SERVER=OFF \
                       -Wno-dev"

makeinstall_target() {
  mkdir -p ${INSTALL}/usr/bin
  cp vncviewer/vncviewer ${INSTALL}/usr/bin/
}
