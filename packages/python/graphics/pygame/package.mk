# SPDX-License-Identifier: GPL-2.0
# Copyright (C) 2026 SmartzOS house build
#
# SMARTZOS RUN 5 — NEW PACKAGE (ruled Dec 9, 2026, 22:27 ET — Smartz:
# bake pygame into the E′ floor; the Restore Drill's Phase 4 died at
# 4.1 on its absence aboard, and the Dependency Census reproduces
# `pygame · ABSENT` from the sealed Atlas package's imports).
#
# Evidence class: DESIGNED. Modelled on the tree's own Python-package
# grammar (packages/lang/Python3 — Python 3.13.5 in the mirror tree,
# read from smartzos-house Dec 10, 2026 — and the packages/python/*
# module packages). Tree search confirms NO pygame package exists
# anywhere in the mirror tree (0 results, Dec 10, 2026).
#
# PINNED Dec 10, 2026 (Run 5 commit-package prep — verified, not
# invented):
#   - PKG_VERSION 2.6.1: current stable on PyPI (info.version read
#     from pypi.org/pypi/pygame/json, Dec 10, 2026).
#   - PKG_SHA256: PyPI's own recorded digest for the 2.6.1 sdist,
#     corroborated by a local download of the sdist hashed here —
#     both read 56fb02ea…c9feb1f.
#   - PKG_URL CORRECTION: the originally staged GitHub
#     releases/download URL returns "Not Found" for 2.6.1 (verified
#     Dec 10, 2026 — no such release asset exists). The recipe now
#     fetches the PyPI sdist, the release this package pins.
#   - Still owed on the first build: the setup.py cross-build env
#     (SDL2 config paths) must be proven; the Atlas viewer is the
#     witness.
#     → CAME DUE on the first build (Build #12, Dec 22, 2026):
#     the bare `python3 setup.py build` presented the HOST to
#     buildconfig — host sdl2-config, host SDL_config.h (which
#     defines HAVE_IMMINTRIN_H, arming the immintrin.h include
#     that killed the aarch64 compile), host sysconfig identity,
#     and a dep hunt that never searched the sysroot (SDL2_ttf/
#     image/mixer silently not found). Fix designed from source:
#     pygame-fix-design-2026-12-22.md.

PKG_NAME="pygame"
PKG_VERSION="2.6.1"
PKG_SHA256="56fb02ead529cee00d415c3e007f75e0780c655909aaa8e8bf616ee09c9feb1f"
PKG_LICENSE="LGPL-2.1-or-later"
PKG_SITE="https://www.pygame.org/"
PKG_URL="https://files.pythonhosted.org/packages/49/cc/08bba60f00541f62aaa252ce0cfbd60aebd04616c0b9574f755b583e45ae/pygame-2.6.1.tar.gz"
PKG_DEPENDS_TARGET="toolchain Python3 SDL2 SDL2_image SDL2_mixer SDL2_ttf freetype libjpeg-turbo libpng"
PKG_LONGDESC="pygame: a set of Python modules designed for writing video games, built on SDL2. (SmartzOS floor: the Atlas viewer's runtime.)"
PKG_TOOLCHAIN="python"

pre_configure_target() {
  # Present the TARGET to pygame's buildconfig, through the two
  # env levers buildconfig itself honours (pygame 2.6.1 source:
  # buildconfig/config_unix.py).
  #
  # SDL_CONFIG is the sdl2-config command DependencyProg runs
  # (config_unix.py:24, 222). Unset, PATH serves the toolchain's
  # HOST copy and every SDL flag is the host's. The sysroot copy
  # is relocatable by construction — SDL 2.32's sdl2-config.in
  # computes its prefix from its own path — so it answers with
  # sysroot -I/-L and the target's SDL_config.h.
  export SDL_CONFIG="${SYSROOT_PREFIX}/usr/bin/sdl2-config"
  #
  # PYGAME_EXTRA_BASE bases are prepended to the header/lib
  # search for the file-based deps (config_unix.py:11-18,
  # 251-256): SDL2_ttf, SDL2_image, SDL2_mixer, libpng and
  # libjpeg are found in the sysroot, first in search order,
  # instead of nowhere (Build #12: all five "not found").
  export PYGAME_EXTRA_BASE="${SYSROOT_PREFIX}/usr"
}

# No make_target / makeinstall_target overrides. PKG_TOOLCHAIN=
# "python" already carries the tree's cross grammar: scripts/
# build runs the build under python_target_env (target
# sysconfigdata — linux-aarch64 platform, aarch64 extension
# suffixes) as a wheel, installs it with python3 -m installer,
# and python_fix_abi strips the PEP3149 tags. The bare setup.py
# calls this recipe used before ran under the HOST interpreter's
# identity (build/lib.linux-x86_64, x86_64-tagged extensions).
# PYGAME_DETECT_AVX2 stays UNSET on purpose: pygame's detector
# reads the host interpreter's platform.machine() (setup.py:
# 81-128) and would add -mavx2 to an aarch64 compile.
