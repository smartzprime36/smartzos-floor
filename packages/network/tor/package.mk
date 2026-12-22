# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 SmartzOS house build
#
# SMARTZOS RUN 5 — NEW PACKAGE (ruled Dec 9, 2026, 22:37 ET — Smartz:
# bake tor in; the door's daemon is born in the build. Scout round
# eight found NO tor package anywhere in the ROCKNIX tree; the
# golden's tor 0.4.1.5 is hand-carried, and that tuition is not
# repeated on E′.)
#
# THE RULING'S CONDITIONS, CARRIED IN THIS RECIPE: the daemon ships
# with NO onion service defined and NO authorized_clients register —
# the door is CLOSED by default and the register is EMPTY (defaults
# are design; Restore Drill 5.2). This package installs the daemon
# and a client-only default torrc. The door's service definition,
# its register, and the team's credentials are seated BY CEREMONY on
# the built floor, never by this recipe, never baked.
#
# Evidence class: DESIGNED. Grammar modelled on the tree's own
# network packages (packages/network/syncthing/package.mk, read from
# smartzos-house Dec 10, 2026). Licence BSD-3-Clause as scout round
# eight read it (Tor Project; Buildroot TOR_LICENSE record) — owed
# to the floor papers §3 census to confirm read whole.
#
# PINNED Dec 10, 2026 (Run 5 commit-package prep — verified, not
# invented):
#   - PKG_VERSION 0.4.9.18: newest stable tarball published at
#     dist.torproject.org (root listing read Dec 10, 2026; the
#     laptop's hand-carried daemon is 0.4.9.17, one patch behind).
#   - PKG_SHA256: the Tor Project's own per-release checksum record
#     (tor-0.4.9.18.tar.gz.sha256sum on dist.torproject.org),
#     corroborated by a local download hashed here — both read
#     d40321e3…6cdc59.
#   - PKG_URL CORRECTION: the originally staged torbrowser/<ver>/
#     path no longer hosts tor source tarballs (that tree now holds
#     Tor Browser releases only; verified Dec 10, 2026). Source
#     tarballs publish at the dist root, as below.
#   - Still owed at commit time: confirm the tree carries libevent
#     / libcap / zstd package names as spelled in
#     PKG_DEPENDS_TARGET.

PKG_NAME="tor"
PKG_VERSION="0.4.9.18"
PKG_SHA256="d40321e3b9fadd8783e2c9d1606586592f2c65184b1c6e81d1fbe3fd586cdc59"
PKG_LICENSE="BSD-3-Clause"
PKG_SITE="https://www.torproject.org/"
PKG_URL="https://dist.torproject.org/tor-${PKG_VERSION}.tar.gz"
PKG_DEPENDS_TARGET="toolchain zlib openssl libevent libcap zstd"
PKG_LONGDESC="Tor: free and open-source software for enabling anonymous communication. (SmartzOS floor: the door's daemon — client only as shipped; onion services are seated by ceremony, never baked.)"
PKG_TOOLCHAIN="autotools"

PKG_CONFIGURE_OPTS_TARGET="--enable-gpl \
                           --disable-html-manual \
                           --with-libevent-dir=${SYSROOT_PREFIX}/usr \
                           --with-openssl-dir=${SYSROOT_PREFIX}/usr \
                           --with-zlib-dir=${SYSROOT_PREFIX}/usr"

# House scoping (Dec 22, 2026): build only the binaries makeinstall ships;
# plain `make` also builds tor's noinst test programs, which nothing installs.
# The three targets below are tor 0.4.9.18's bin_PROGRAMS (verified in the
# pinned tarball's src/app + src/tools include.am; tor-gencert is the
# non-NSS branch, which is our configure). NOTE: the Build #10 link failure
# first seen at src/test/test-timers was NOT a test-program problem —
# Build #11 proved the daemon's own link dies identically. Root cause:
# tor links PIE and statically pulls libevent.a, whose objects were built
# without -fPIC (R_AARCH64_ADR_PREL_PG_HI21 against stderr). The cure is
# libevent's +pic build flag (landed alongside this note); this scoping
# stays as build economy, not as the cure.
PKG_MAKE_OPTS_TARGET="src/app/tor src/tools/tor-resolve src/tools/tor-gencert"

# House note (Dec 21, 2026): the tree's default optimization flags carry
# -DNDEBUG (config/optimize), and tor 0.4.9's util_bug.h hard-refuses to
# build with NDEBUG defined (Build #6 evidence: the aarch64 job's first
# tor compile). Strip it for this package only; every other package keeps
# the tree's flags.
pre_configure_target() {
  export CFLAGS="${CFLAGS//-DNDEBUG/}"
  export CXXFLAGS="${CXXFLAGS//-DNDEBUG/}"
}

makeinstall_target() {
  mkdir -p ${INSTALL}/usr/bin
  cp src/app/tor ${INSTALL}/usr/bin/
  cp src/tools/tor-resolve ${INSTALL}/usr/bin/ 2>/dev/null || true
  cp src/tools/tor-gencert ${INSTALL}/usr/bin/ 2>/dev/null || true
  # Client-only default configuration: NO HiddenService lines exist
  # in this file by design (see header). The door opens by ceremony.
  mkdir -p ${INSTALL}/etc/tor
  cp ${PKG_DIR}/sources/torrc.default ${INSTALL}/etc/tor/torrc
}
