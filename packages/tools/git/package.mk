# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 SmartzOS house build
#
# SMARTZOS RUN 5 — NEW PACKAGE (ruled Dec 9, 2026, 22:54 ET — Smartz:
# bake git in. Scout round nine: NO git package exists anywhere in
# the ROCKNIX tree. What bakes in is the CLIENT only — a learner's
# work has history from day one; hosting stays at the heart, and no
# server component is included in this package.)
#
# Evidence class: DESIGNED. Grammar modelled on the tree's own
# autotools tool packages (LibreELEC grammar as read across the
# mirror tree, Dec 10, 2026). Licence GPL-2.0 as scout round nine
# read it — owed to the floor papers §3 census to confirm read whole.
#
# PINNED Dec 10, 2026 (Run 5 commit-package prep — verified, not
# invented):
#   - PKG_VERSION 2.56.1: newest stable in kernel.org's published
#     git tree (sha256sums.asc read Dec 10, 2026; no 2.57 or newer
#     stable listed).
#   - PKG_SHA256: kernel.org's own recorded digest for
#     git-2.56.1.tar.xz in sha256sums.asc, corroborated by a local
#     download hashed here — both read f0b0bf89…4a607f.
#   - Still owed at commit time: confirm curl/expat package names
#     in-tree as spelled below.

PKG_NAME="git"
PKG_VERSION="2.56.1"
PKG_SHA256="f0b0bf89264b9bd2e1c640363e7529643989da76281600473c50745cd34a607f"
PKG_LICENSE="GPL-2.0"
PKG_SITE="https://git-scm.com/"
PKG_URL="https://www.kernel.org/pub/software/scm/git/git-${PKG_VERSION}.tar.xz"
PKG_DEPENDS_TARGET="toolchain zlib openssl curl expat"
PKG_LONGDESC="Git: free and open source distributed version control system. (SmartzOS floor: the client only — hosting stays at the heart.)"
PKG_TOOLCHAIN="autotools"

PKG_CONFIGURE_OPTS_TARGET="--with-openssl=${SYSROOT_PREFIX}/usr \
                           --with-curl=${SYSROOT_PREFIX}/usr \
                           --with-expat=${SYSROOT_PREFIX}/usr \
                           --without-tcltk \
                           ac_cv_fread_reads_directories=no \
                           ac_cv_snprintf_returns_bogus=no \
                           ac_cv_iconv_omits_bom=no"

# House note (Dec 21, 2026): git 2.56's Makefile builds a Rust component
# (libgitcore) unless NO_RUST is set, and the build container has no
# cargo (Build #7 evidence: "cargo: not found" at AR libgit.a). The floor
# bakes the C client only, same as NO_GETTEXT/NO_PERL/NO_PYTHON below.
pre_configure_target() {
  export CFLAGS="${CFLAGS} -I${SYSROOT_PREFIX}/usr/include"
  export LDFLAGS="${LDFLAGS} -L${SYSROOT_PREFIX}/usr/lib"
  export NO_GETTEXT=YesPlease
  export NO_PERL=YesPlease
  export NO_PYTHON=YesPlease
  export NO_RUST=YesPlease
}

configure_target() {
  cd ${PKG_BUILD}
  ${PKG_CONFIGURE_SCRIPT} ${TARGET_CONFIGURE_OPTS} ${PKG_CONFIGURE_OPTS_TARGET}
}

make_target() {
  cd ${PKG_BUILD}
  make ${PKG_MAKE_OPTS_TARGET}
}

makeinstall_target() {
  mkdir -p ${INSTALL}/usr/bin
  cp ${PKG_BUILD}/git ${INSTALL}/usr/bin/
}
