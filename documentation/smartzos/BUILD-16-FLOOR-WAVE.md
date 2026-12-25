# Build #16 floor wave

Target device: R36 Ultra X (RK3326, 1 GB RAM, 1024x768).
Baseline: Build workflow run #15 (run id 51370898835), green 23 Dec 2026 on commit `33bee2e1cf`, about 8 h 22 min end to end.
This document is the floor spec. Patches follow as separate commits, one item each.

Public-repo rule: this tree is public. Refer only to the kit contract. Do not record private systems, people, accounts, or unpublished product code.

Out of scope for this wave (owned elsewhere): updater release source, renaming of image/boot labels, splash artwork, and resize-screen artwork.

CI note: opening a pull request starts the Build workflow. Image jobs run only when the PR body contains a `build:` line with a device name. A PR with an empty `build:` line does not start the full image build. Pushing a branch does not start the Build workflow. Changing `projects/ROCKNIX/devices/RK3326/packages/rk3326-dtb-select/**` on push starts the Windows DtbselectWin64 workflow, which is not the full image build.

---

## (a) ffmpeg CLI with libfreetype and drawtext

### What Build #15 actually configures

The ROCKNIX project override is the recipe Build #15 uses:

- `projects/ROCKNIX/packages/multimedia/ffmpeg/package.mk`
- version 6.0.1
- `PKG_LICENSE="LGPLv2.1+"` with `--enable-version3` and without `--enable-gpl`
- `--disable-programs` unless `FFMPEG_TESTING=yes` (nothing in this tree sets that)
- `--disable-libfreetype`
- `--enable-filters` (filters are on; drawtext still needs libfreetype)
- RK devices: `V4L2_SUPPORT=yes` because `GRAPHIC_DRIVERS` includes `mali` (`config/graphic`), so configure gets `--enable-v4l2_m2m --enable-libdrm --enable-libudev --enable-v4l2-request`
- RK devices also add `rkmpp` to `PKG_DEPENDS_TARGET`, but configure never passes `--enable-rkmpp`

The unused upstream recipe `packages/multimedia/ffmpeg/package.mk` is a different 7.1.1 LibreELEC file. This wave does not edit `packages/**`.

mpv on this floor starts with `--hwdec=auto-safe` (`projects/ROCKNIX/packages/multimedia/mpv/scripts/start_mplayer.sh`). The RK3326 playback path kept for library users is the existing V4L2 request / v4l2_m2m / libdrm set. Do not add `--enable-rkmpp` in this wave.

Teammate report, confirmed from the recipe: the ffmpeg libraries are built; the `ffmpeg` program is switched off by `--disable-programs`; text drawing is switched off by `--disable-libfreetype`.

### Required result

- `/usr/bin/ffmpeg` is installed.
- Configure enables libfreetype and the drawtext filter.
- After `--disable-encoders`, `--disable-muxers`, and `--disable-indevs`, configure also enables `--enable-indev=lavfi`, `--enable-encoder=rawvideo`, `--enable-muxer=rawvideo`, and `--enable-muxer=image2`. Those four components are required by the kit-contract render commands below.
- The `FFMPEG_TESTING=yes` branch still adds `--enable-encoder=wrapped_avframe --enable-muxer=null` after those disable lines.
- Sysroot order: freetype, then harfbuzz, then ffmpeg configure. FFmpeg 6.0.1 has `--enable-libfreetype` and has no `--enable-libharfbuzz`. Harfbuzz still builds after freetype because harfbuzz depends on freetype; ffmpeg itself links freetype for drawtext.
- Keep the existing shared-library, encoder, muxer, V4L2, dav1d, and RK patch set so current library users (mpv, vlc, retroarch, and the other ffmpeg dependents) keep the same playback path.
- Font pinned at `/usr/share/fonts/liberation/LiberationSans-Regular.ttf` (from `liberation-fonts-ttf`, pulled by `corefonts`).
- Licence flags stay `--enable-version3` without `--enable-gpl`. Resulting licence: LGPL version 3 or later.

### Earlier host build, and why it was not enough

The first host build of 6.0.1 used a default-component configure: `--prefix=/tmp/ffmpeg-out --disable-static --enable-shared --enable-version3 --disable-doc --disable-programs --enable-ffmpeg --enable-libfreetype --disable-libx264 --disable-libx265 --disable-libxvid --disable-x86asm`. That build listed `drawtext` and rendered one frame. It did not apply the recipe's `--disable-devices`, `--disable-indevs`, `--disable-encoders`, or `--disable-muxers` lists, so it could not show that lavfi, rawvideo, and image2 were off.

A later host configure of 6.0.1 with the recipe component flags, zlib, and libfreetype turned `CONFIG_LAVFI_INDEV`, `CONFIG_RAWVIDEO_ENCODER`, `CONFIG_RAWVIDEO_MUXER`, and `CONFIG_IMAGE2_MUXER` on. The four kit-contract commands were then run on 64x48 synthetic inputs.

### Kit-contract commands tested on the host build

1. `ffmpeg -f lavfi -i color=c=<hex>:s=WxH:r=1 -filter_complex '...drawbox/drawtext...,split=2[va][vb]' -map [va] -frames:v 1 out.png -map [vb] -frames:v 1 -f rawvideo -pix_fmt bgra out.bgra`
2. `ffmpeg -loop 1 -i base.png` with the same graph and the same two outputs
3. `ffmpeg -ss 1.5 -i loop.mp4 -frames:v 1 -pix_fmt rgb24 out.png`
4. `ffmpeg -i in.png -vf format=bgra -frames:v 1 -f rawvideo out.bgra`

Host result: each command exited 0; each `.bgra` was exactly `W*H*4` bytes; each PNG opened and decoded to `W*H*3` rgb24 bytes.

### Not verified for item (a)

- target/sysroot ffmpeg on a full image
- the same four commands on the handheld
- mpv playback on the handheld

---

## (b) Battery design capacity 3587 mAh

### Confirmed on `33bee2e1cf`

`projects/ROCKNIX/devices/RK3326/linux/dts/rockchip/rk3326-smartzos-r36ultrax.dts` line 91:

```
charge-full-design-microamp-hours = <3587000>;
```

The same file uses `supports-rk915` (line 884) and `model = "UDT R36UltraX"` (line 31). The DTS itself needs no capacity edit.

### The image does not currently select that DTB for this unit

Verified finding: the device menu entry `UDT R36 Ultra X` still selects the neighbour DTB.

- `projects/ROCKNIX/devices/RK3326/packages/rk3326-dtb-select/dtb_selector.py` line 199 maps `"UDT R36 Ultra X"` to `rk3326-gameconsole-r36ultrax.dtb`
- That neighbour DTS has `charge-full-design-microamp-hours = <3000000>` (line 68) and `supports-rk912` (line 815)
- The Linux `dtbselect` wrapper and the Windows `DtbselectWin64.exe` both run this same `dtb_selector.py`
- Other tables that still report 3000 mAh if the neighbour DTB is loaded: the neighbour DTS itself. Many other RK3326 boards also use 3000000; those are different units and stay unchanged

### Our DTB is built and copied

- `projects/ROCKNIX/config.xml` line 55 lists `rk3326-smartzos-r36ultrax`
- RK3326 `KERNEL_MAKE_EXTRACMD` is `get_kernel_make_extracmd`, which emits every `config.xml` `<file>` as a `.dtb` make target
- `projects/ROCKNIX/packages/linux/package.mk` copies built RK3326 DTBs to `usr/share/bootloader/device_trees`
- `projects/ROCKNIX/bootloader/mkimage` copies those DTBs onto the boot FAT
- Host compile against kernel 6.12.79 plus `000-rk3326-dts.patch` produced a smartzos DTB whose decompiled battery value is `0x36bbb8` (3587000) and whose SDIO flag is `supports-rk915`

Whether Build #15's published image actually contains that DTB is not verified here: the full image was not rebuilt.

### Default boot path

The shipped RK3326 `extlinux.conf` uses `FDTDIR /`. `b_boot.ini` picks `fdtfile` from ADC / hwrev and has no R36 Ultra X case; an unexpected ADC falls back to `rk3326-odroid-go2.dtb`. The path that names this unit is the dtbselect menu (Linux and Windows). Changing the unified-image default FDT would change boot for every other RK3326 device, so the default FDTDIR line stays. After this wave, choosing `UDT R36 Ultra X` writes `FDT /rk3326-smartzos-r36ultrax.dtb`. Other menu entries keep their current DTB files.

Quirks currently key off the neighbour model string `Game Console R36Ultra X`. Our DTB model is `UDT R36UltraX`. A matching quirks directory is required so LED and audio quirks still apply after the selector change.

### Required result

Choosing R36 Ultra X selects `rk3326-smartzos-r36ultrax.dtb` on the menu and on the Windows dtbselect tool. No cosmetic edit of the already-correct smartzos DTS. Other devices keep their current DTB files.

---

## (c) First boot must not look frozen during resize

### Pre-sized partitions

`distributions/ROCKNIX/options` sets `SYSTEM_SIZE=2048` and `STORAGE_SIZE=32`. `scripts/mkimage` always writes `/storage/.please_resize_me` and builds a storage partition of 32 MiB. A neighbour report of an 11-minute first boot is that resize of a ~2.05 GB image onto a ~14.7 GB card.

Pre-sizing at build time is impractical here:

- card sizes vary (16 / 32 / 64 / 128 GB and others)
- a 16 GB raw image exceeds a practical CI artifact
- the current image is intentionally small and grows on first boot

Keep first-boot resize. Make the wait visible.

### Which fs-resize ships

ROCKNIX busybox installs `projects/ROCKNIX/packages/sysutils/busybox/scripts/fs-resize` to `/usr/lib/rocknix/fs-resize` (`projects/ROCKNIX/packages/sysutils/busybox/package.mk` lines 135-137). The unused upstream copy is `packages/sysutils/busybox/scripts/fs-resize`. The shipped script already prints:

```
PARTITION RESIZING IN PROGRESS
Please do not reboot or turn off your @DISTRONAME@ device!
```

### Why that warning may not be visible on this panel

Establish this before adding another message:

1. Initramfs `load_splash` runs `/usr/bin/rocknix-splash` whenever `/dev/fb0` exists (`projects/ROCKNIX/packages/sysutils/busybox/scripts/init` lines 467-474). The splash paints the framebuffer. This wave does not change splash artwork.
2. Kernel cmdline is `quiet console=ttyS2,1500000 console=tty0 systemd.debug_shell=ttyS2` (`projects/ROCKNIX/devices/RK3326/options`). `quiet` hides kernel logs. It does not hide userspace writes. `console=tty0` is last, so the panel framebuffer console is the intended display.
3. `CONFIG_VT=y`, `CONFIG_FRAMEBUFFER_CONSOLE=y`, `CONFIG_DRM_FBDEV_EMULATION=y`. Text can appear on the panel if it is written to tty0 / fbcon after the splash.
4. `fs-resize.service` uses `StandardOutput=inherit` and `StandardError=inherit` and sets no `TTYPath`. Inherit follows systemd's own stdout. That is not a guaranteed write to the panel after splash.
5. The existing warning is therefore printed by the script and still may not be visible on this 1024x768 panel.

### Required result

Keep the existing warning. Also print exactly:

```
RESIZING STORAGE — DO NOT POWER OFF
```

Write that line to `/dev/tty0` and `/dev/console`. Point the service stdout/stderr at `/dev/tty0`. Do not change splash or resize artwork.

---

## (d) WiFi power-save off by default

RK3326 leaves `WIRELESS_DAEMON` unset. The network metapackage then installs iwd, not wpa_supplicant. `iw` is on the image. Kernel `CONFIG_CFG80211_DEFAULT_PS=y`, so power-save starts on.

Our DTB brings up RK915 (`supports-rk915`). The neighbour DTB asks for RK912. The power-save setting must use nl80211/`iw`, which is the interface RK915 presents, and must not depend on an RK912-only control.

iwd 3.10 `main.conf` in this tree has no power-save key. Persistence needs:

- apply on every wlan interface appearance and change (reconnect)
- apply after resume (`sleep.d/post`)
- a short watch so iwd cannot leave power-save on after connect

Scope: RK3326 platform only.

---

## (e) zram and MGLRU — bench plan only

No config change in this wave.

Current RK3326 state (`projects/ROCKNIX/devices/RK3326/options` and `linux.aarch64.conf`):

- `ZRAM_COMPRESSION_ALGO=lzo-rle`
- `ZRAM_SWAP_SIZE=Auto`
- `SWAP_FILE_SIZE=512`
- `CONFIG_ZRAM=m`
- `CONFIG_ZRAM_BACKEND_LZ4=y`
- `CONFIG_ZRAM_BACKEND_LZO=y`
- `CONFIG_ZRAM_DEF_COMP_LZORLE=y`
- `CONFIG_ZRAM_DEF_COMP="lzo-rle"`
- `CONFIG_LZ4_COMPRESS=m`
- `CONFIG_LZ4_DECOMPRESS=y`
- `CONFIG_LRU_GEN=y`
- `CONFIG_LRU_GEN_ENABLED=y`

The zram question is lz4 versus the current lzo-rle. zram stays on. MGLRU stays at the current enabled state.

### Bench plan (practice card only)

Run only on a practice card. Do not use a daily card.

Workload, same image, two boots that differ only by zram compressor (`lzo-rle` then `lz4`):

1. Cold boot to the frontend, idle 60 s
2. Launch one 20-minute session of a title the kit contract already uses on this unit
3. Return to the frontend, idle 60 s
4. Suspend, wait 30 s, resume, idle 60 s

Measure each run:

- `zramctl` compressor, disksize, data, compr, total
- `/proc/meminfo` `MemAvailable`, `SwapTotal`, `SwapFree`
- time from launch to first frame
- any OOM or zram writeback event in dmesg
- resume-to-frontend time

Proposed pass/fail limits (proposed, not measured on the handheld yet):

- Pass: lz4 boot-to-frontend within +2.0 s of lzo-rle, and 20-minute session average `MemAvailable` not more than 32 MiB below lzo-rle, and no OOM
- Fail: any OOM, or launch-to-first-frame more than +3.0 s versus lzo-rle, or resume-to-frontend more than +3.0 s versus lzo-rle
- If lz4 fails and lzo-rle passes, keep lzo-rle
- MGLRU: leave `CONFIG_LRU_GEN_ENABLED=y`; a later bench may compare enabled versus disabled on the same practice card with the same workload. Proposed fail: OOM or `MemAvailable` more than 48 MiB worse than the current enabled state

---

## (f) Root-only `sudo` for the kit contract

### What Build #15 installs

RK3326 builds `PROJECT=ROCKNIX`. Package lookup prefers a project package over the global package, and `projects/ROCKNIX/devices/RK3326/packages` has no busybox override. The recipe that builds is `projects/ROCKNIX/packages/sysutils/busybox/package.mk` (busybox 1.36.1).

That recipe's `makeinstall_target` does not install `/usr/bin/sudo`. The global recipe `packages/sysutils/busybox/package.mk` copies `packages/sysutils/busybox/scripts/sudo`, a stub that prints that sudo is not supported and exits 1. That global recipe is not selected for this image, so a change only in the global stub does not reach the card.

No other package recipe in this tree copies a file to `/usr/bin/sudo`. The ROCKNIX busybox target config has no sudo applet. Interactive shells that source `/etc/profile.d/098-busybox` still define `alias sudo=''`. A non-interactive launcher that looks up `sudo` on `PATH` does not expand that alias.

Existing image-side mentions of sudo are comments. Nothing in this repository calls the missing binary and depends on exit 1. The host CI script `.github/scripts/prepare-s905-zh-cn-img.sh` uses the build host's sudo and is outside the image.

### Required result

- Install `projects/ROCKNIX/packages/sysutils/busybox/scripts/sudo` to `/usr/bin/sudo` with mode 0755. The file is not setuid.
- Leave `packages/sysutils/busybox` unchanged.
- When the effective user is root, `sudo -n <command> [args...]` runs the command with arguments unchanged and returns its exit code.
- Accept `-n` and `--`. Refuse every other option with a message and a nonzero exit. With no command, exit nonzero.
- If the effective user is not root, print an error and exit 1. Never raise privileges.
- Use `exec` so a background PID, signals, and `pgrep -f` see the command itself.
- Preserve arguments that contain spaces, quotes, empty strings, and glob characters.
- POSIX `sh`.

The kit contract starts a controller-input program with `sudo -n` and stops it with `sudo -n pkill`. Those files are hash-pinned, so the floor supplies this `sudo`.

### Not verified for item (f)

- `/usr/bin/sudo` on a full image
- the kit-contract launcher on the handheld
- interactive shells that still alias `sudo` to an empty command

---

## Verification without the full image

- package metadata readable
- `bash -n` on changed shell
- `python3 -m py_compile` on the selector
- DTS compile of both Ultra X trees against kernel 6.12.79 plus the RK3326 DTS patch
- host FFmpeg 6.0.1 configure/build with the recipe component flags, zlib, and libfreetype
- the four kit-contract ffmpeg commands on small synthetic inputs
- host tests of the root-only sudo script with busybox sh, run by script path
- the ROCKNIX busybox `makeinstall_target` step, checking that `/usr/bin/sudo` appears in the package install tree with mode 0755 and without the setuid bit

Anything that needs the full image or the handheld is not verified in this wave.
