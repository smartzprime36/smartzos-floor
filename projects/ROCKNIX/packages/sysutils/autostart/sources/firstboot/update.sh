#!/bin/bash

. /etc/profile
. /usr/lib/rocknix/functions

hidecursor
ROM_DIR="/storage/roms"
RACFG="/storage/.config/retroarch/retroarch.cfg"

UPDATE_MODE="$1"

function Get_display_rotation() {
    local fbcon_rotate

    if [ -r /sys/class/graphics/fbcon/rotate ]; then
        read -r fbcon_rotate </sys/class/graphics/fbcon/rotate
        case "$fbcon_rotate" in
            1) echo 90; return ;;
            2) echo 180; return ;;
            3) echo 270; return ;;
        esac
    fi

    echo 0
}

function Test_Button_A(){
  evtest --query $event_dev $event_type $event_btn_a
}

function Test_Button_B(){
  evtest --query $event_dev $event_type $event_btn_b
}


function Set_system() {
    SYSCFG="/storage/.config/system/configs/system.cfg"
    sed -i -e '/system.hostname\=/c\system.hostname\='"${1}"'' ${SYSCFG}
    sed -i -e '/system\.display_mode_hdmi\=/d' ${SYSCFG}
    sed -i -e '/system\.display_mode\=/d' ${SYSCFG}

    if [ "$UPDATE_MODE" != "device_change" ]; then
        sed -i -e '/audio.volume\=/c\audio.volume\=60' ${SYSCFG}
        sed -i -e '/rotate.root.password\=/c\rotate.root.password\=0' ${SYSCFG}
        sed -i -e '/samba.enabled\=/c\samba.enabled\=0' ${SYSCFG}
        sed -i -e '/ssh.enabled\=/c\ssh.enabled\=0' ${SYSCFG}
        sed -i -e '/updates.enabled\=/c\updates.enabled\=0' ${SYSCFG}
        sed -i -e '/system.autohotkeys\=/c\system.autohotkeys\=0' ${SYSCFG}
        sed -i -e '/global.retroarch.menu_driver\=/c\global.retroarch.menu_driver\=ozone' ${SYSCFG}
    fi
}


function Set_system_cfg_entry() {
    local key="${1}"
    local value="${2}"
    local syscfg="/storage/.config/system/configs/system.cfg"
    local escaped_key="${key//./\.}"

    if grep -q "^${escaped_key}=" "${syscfg}"; then
        sed -i -e "/^${escaped_key}=/c\\${key}=${value}" "${syscfg}"
    else
        printf '%s=%s\n' "${key}" "${value}" >> "${syscfg}"
    fi
}

function Set_ra_ext() {
	gamecontrollerdb="/storage/.config/SDL-GameControllerDB/gamecontrollerdb.txt"

	# 通过joyguid获取GUID
	guid=$(joyguid 2>/dev/null | tr -d '\n')

	# 异常处理
	if [ -z "$guid" ]; then
		echo "错误：无法获取Joystick GUID，请检查joyguid工具" >&2
		exit 1
	fi

	# 查找匹配行
	mapping_line=$(grep -m1 "^${guid}," "$gamecontrollerdb")
	if [ -z "$mapping_line" ]; then
		echo "错误：未找到GUID $guid 对应的控制器配置" >&2
		exit 1
	fi

	# 解析并生成带前缀的变量
	eval "$(
	echo "$mapping_line" | awk -F, '
	{
		for(i=1; i<=NF; i++) {
			if($i ~ /^[a-zA-Z]+:b[0-9]+$/) {
				split($i, pair, ":")
				key = pair[1]
				value = substr(pair[2],2)  # 去掉b前缀
				printf "declare -g mapped_%s=%d\n", key, value  # 添加前缀
			}
		}
	}'
	)"

	if [ "$HOTKEY" = "guide" ] && [ ! -z "${mapped_guide}" ]; then
		sed -i -e '/input_enable_hotkey_btn\ \=/c\input_enable_hotkey_btn\ \=\ \"'${mapped_guide}'\"' ${RACFG}
	else
		sed -i -e '/input_enable_hotkey_btn\ \=/c\input_enable_hotkey_btn\ \=\ \"'${mapped_back}'\"' ${RACFG}
	fi
	sed -i -e '/input_menu_toggle_btn\ \=/c\input_menu_toggle_btn\ \=\ \"'${mapped_x}'\"' ${RACFG}
	sed -i -e '/input_exit_emulator_btn\ \=/c\input_exit_emulator_btn\ \=\ \"'${mapped_start}'\"' ${RACFG}
	sed -i -e '/input_toggle_fast_forward_btn\ \=/c\input_toggle_fast_forward_btn\ \=\ \"'${mapped_righttrigger}'\"' ${RACFG}
	sed -i -e '/input_toggle_slowmotion_btn\ \=/c\input_toggle_slowmotion_btn\ \=\ \"'${mapped_lefttrigger}'\"' ${RACFG}
	if [ ! -z "${mapped_leftstick}" ]; then
		sed -i -e '/input_rewind_btn\ \=/c\input_rewind_btn\ \=\ \"'${mapped_leftstick}'\"' ${RACFG}
	else
		sed -i -e '/input_rewind_btn\ \=/c\input_rewind_btn\ =' ${RACFG}
	fi
	sed -i -e '/input_pause_toggle_btn\ \=/c\input_pause_toggle_btn\ \=\ \"'${mapped_a}'\"' ${RACFG}
	sed -i -e '/input_load_state_btn\ \=/c\input_load_state_btn\ \=\ \"'${mapped_rightshoulder}'\"' ${RACFG}
	sed -i -e '/input_save_state_btn\ \=/c\input_save_state_btn\ \=\ \"'${mapped_leftshoulder}'\"' ${RACFG}
	sed -i -e '/input_state_slot_increase_btn\ \=/c\input_state_slot_increase_btn\ \=\ \"'${mapped_dpup}'\"' ${RACFG}
	sed -i -e '/input_state_slot_decrease_btn\ \=/c\input_state_slot_decrease_btn\ \=\ \"'${mapped_dpdown}'\"' ${RACFG}
	sed -i -e '/input_screenshot_btn\ \=/c\input_screenshot_btn\ \=\ \"'${mapped_b}'\"' ${RACFG}
	sed -i -e '/input_fps_toggle_btn\ \=/c\input_fps_toggle_btn\ \=\ \"'${mapped_y}'\"' ${RACFG}
	sed -i -e '/menu_scale_factor\ \=/c\menu_scale_factor\ \=\ \"'${1}'\"' ${RACFG}
	sed -i -e '/menu_widget_scale_factor\ \=/c\menu_widget_scale_factor\ \=\ \"'${2}'\"' ${RACFG}
	if grep -qE '^[[:space:]]*video_gpu_screenshot[[:space:]]*=' ${RACFG}; then
		sed -i -e 's/^[[:space:]]*video_gpu_screenshot[[:space:]]*=.*/video_gpu_screenshot = "true"/' ${RACFG}
	else
		printf 'video_gpu_screenshot = "true"\n' >> ${RACFG}
	fi
}

function Setup_drastic_cheat() {
  local drastic_dir="/storage/.config/drastic"
  local cheat_file="${drastic_dir}/usrcheat.dat"
  local chs_file="${drastic_dir}/usrcheat_chs.dat"
  local backup_file="${drastic_dir}/usrcheat.dat.bak"
  local language

  language="$(get_setting language 2>/dev/null)"
  case "${language}" in
    zh_*|zh-*)
      ;;
    *)
      return 0
      ;;
  esac

  mkdir -p "${drastic_dir}"

  if [ ! -e "${chs_file}" ] && [ -e "/usr/config/drastic/usrcheat_chs.dat" ]; then
    cp -f "/usr/config/drastic/usrcheat_chs.dat" "${chs_file}"
  fi

  if [ ! -e "${chs_file}" ]; then
    return 0
  fi

  if [ -L "${cheat_file}" ] && [ "$(readlink "${cheat_file}")" = "usrcheat_chs.dat" ]; then
    return 0
  fi

  if [ -f "${cheat_file}" ] && [ ! -L "${cheat_file}" ]; then
    mv -f "${cheat_file}" "${backup_file}"
  elif [ -e "${cheat_file}" ]; then
    rm -f "${cheat_file}"
  fi

  ln -sf usrcheat_chs.dat "${cheat_file}"
}


if [ "$UPDATE_MODE" != "device_change" ]; then
    TMP_IMG="/tmp/jdk_prompt.png"
    echo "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" | base64 -d > "$TMP_IMG"
    MPV_LOG="/var/log/mpv-firstboot.log"
    MPV_ROTATION="$(Get_display_rotation)"
    echo "$(date): firstboot: starting mpv drm prompt, rotate=${MPV_ROTATION}, log=${MPV_LOG}" >>/var/log/boot.log
    env -u WAYLAND_DISPLAY -u DISPLAY -u SDL_VIDEODRIVER \
        XDG_RUNTIME_DIR=/var/run/0-runtime-dir \
        mpv --no-config --osc=no --vo=drm --fullscreen --no-terminal --image-display-duration=10 \
            --video-rotate="${MPV_ROTATION}" --msg-level=all=info --log-file="${MPV_LOG}" "$TMP_IMG" >>/var/log/boot.log 2>&1 &
    MPV_PID=$!
    echo "$(date): firstboot: mpv pid=${MPV_PID}" >>/var/log/boot.log
fi

if [ ! -e "/roms/bios/jdk" ]; then
  echo "Installing JDK." >/dev/tty0
  unzip -oq /usr/share/java/jdk.zip -d /roms/bios &>/dev/null
  chmod +x /roms/bios/jdk/bin/*
fi
ln -sf /roms/bios/jdk /storage/jdk

# User manuals (PDF shipped in squashfs) -> persistent roms path for ebook reader
DOC_PDF_SRC="/usr/share/misc/doc/rocknix-user-man"
if [ -d "${DOC_PDF_SRC}" ] && compgen -G "${DOC_PDF_SRC}"/*.pdf >/dev/null 2>&1; then
  echo "Installing user manual PDFs to /roms/ebook." >/dev/tty0
  mkdir -p /roms/ebook
  cp -f "${DOC_PDF_SRC}"/*.pdf /roms/ebook/
fi

if [ ! -e "/storage/bezels" ]; then
  echo "Copy bezels." >/dev/tty0
  mkdir -p /storage/bezels
  cp /usr/share/misc/bezels_*.zip /storage/bezels/
fi

# 处理 ppsspp 字体软链接
PPSSPP_FONTS="/storage/.config/ppsspp/assets"
if [ -d "$PPSSPP_FONTS" ]; then
  for font in Roboto_Condensed-Bold.ttf Roboto_Condensed-Italic.ttf Roboto_Condensed-Light.ttf Roboto_Condensed-Regular.ttf; do
    rm -f "$PPSSPP_FONTS/$font"
    ln -s Roboto-Condensed.ttf "$PPSSPP_FONTS/$font"
  done
fi

unzip -oq /usr/share/misc/datas.zip -d /storage

if [ "$UPDATE_MODE" != "device_change" ] && { [ "$HW_DEVICE" = "RK3566" ] || [ "$HW_DEVICE" = "RK356X" ]; } && [ -f "/usr/config/modules/MOD_TOOLS/FixShutdown.sh" ]; then
  bash "/usr/config/modules/MOD_TOOLS/FixShutdown.sh"
fi

if [ -f "/usr/config/modules/MOD_TOOLS/Reset Drastic Cfg.sh" ]; then
  bash "/usr/config/modules/MOD_TOOLS/Reset Drastic Cfg.sh"
fi

if [ "$UPDATE_MODE" != "device_change" ]; then
    if [ -n "$MPV_PID" ]; then
        wait "$MPV_PID" 2>/dev/null
    fi
    rm -f "$TMP_IMG"
fi

event_type="EV_KEY"
event_btn_a="BTN_EAST"
event_btn_b="BTN_SOUTH"

event_dev=""

if [ -e /dev/input/by-path/platform-*event-joystick ]; then
    joystick_dev=$(eval echo /dev/input/by-path/platform-*event-joystick)
    if [ -e "$joystick_dev" ]; then
        event_dev=$(readlink -f "$joystick_dev")
    fi
elif [ -e /dev/input/by-path/platform-*-event-mouse ]; then
    mouse_dev=$(eval echo /dev/input/by-path/platform-*-event-mouse)
    if [ -e "$mouse_dev" ]; then
        event_dev=$(readlink -f "$mouse_dev")
    fi
else
    echo "No suitable input device found." >/dev/tty0
fi

if [ "$UPDATE_MODE" != "device_change" ]; then
    if [ -z "$event_dev" ]; then
        if [ -e "/flash/zh_CN" ]; then
            echo -e "No input device. Default to \033[32mSimple Chinese\033[0m" >/dev/tty0
            sed -i -e '/system\.language\=/c system\.language\=zh_CN' /storage/.config/system/configs/system.cfg
            sed -i -e '/system\.timezone\=/c system\.timezone\=Asia/Shanghai' /storage/.config/system/configs/system.cfg
            sync
        else
            echo -e "No input device. Default to \033[32mEnglish\033[0m" >/dev/tty0
            sed -i -e '/system\.language\=/c system\.language\=en_US' /storage/.config/system/configs/system.cfg
            sync
            exit 0
        fi
    else
        printf "\n " >/dev/tty0
        printf "\n==> Please set the system default language:" >/dev/tty0
        printf "\n " >/dev/tty0
        echo -e "\nPress \033[31mA\033[0m to \033[32mSimple Chinese\033[0m. \033[33mB\033[0m to \033[32mEnglish\033[0m.\n" >/dev/tty0
        time_start=$(date --date=`date +'%H:%M:%S'` +%s)
        while true
        do
           Test_Button_A
           if [ "$?" -eq "10" ]; then
             sed -i -e '/system\.language\=/c system\.language\=zh_CN' /storage/.config/system/configs/system.cfg
             sed -i -e '/system\.timezone\=/c system\.timezone\=Asia/Shanghai' /storage/.config/system/configs/system.cfg
             echo -e "\033[31mA\033[0m - \033[32mSimple Chinese\033[0m" >/dev/tty0
             break
           fi
           Test_Button_B
           if [ "$?" -eq "10" ]; then
             sed -i -e '/system\.language\=zh_CN/c system\.language\=en_US' /storage/.config/system/configs/system.cfg
             echo -e "\033[33mB\033[0m - \033[32mEnglish\033[0m" >/dev/tty0
             break
           fi
           time_end=$(date --date=`date +'%H:%M:%S'` +%s) && let "time_time=${time_end} - ${time_start}"
           if [ $time_time -ge 59 ]; then
             echo -e "Timeout $event_dev. Default to \033[32mEnglish\033[0m" >/dev/tty0
             sed -i -e '/system\.language\=/c system\.language\=en_US' /storage/.config/system/configs/system.cfg
             break
           fi
        done
    fi
fi

Setup_drastic_cheat

# 获取当前输出分辨率并交换宽高的功能
TARGET_RES="1920x1080 1080x1920 1024x768 1280x720 720x1280 960x720 720x960 854x480 480x854 544x960 960x544 720x720 480x640 640x480 480x320 320x480"
RESOLUTION_RE='(1920x1080|1080x1920|1280x720|1024x768|960x720|720x960|720x1280|854x480|480x854|960x544|544x960|720x720|640x480|480x640|480x320|320x480)'

normalize_resolution() {
    local res="$1"
    local width height

    [ -n "$res" ] || return 1

    case " $TARGET_RES " in
        *" $res "*) ;;
        *) return 1 ;;
    esac

    IFS='x' read -r width height <<< "$res"
    if (( width < height )); then
        res="${height}x${width}"
    fi

    echo "$res"
}

detect_current_resolution() {
    local width height res state candidate

    if [ -r /sys/class/display/vinfo ]; then
        width="$(sed -n 's/^[[:space:]]*width:[[:space:]]*//p' /sys/class/display/vinfo | head -n1)"
        height="$(sed -n 's/^[[:space:]]*height:[[:space:]]*//p' /sys/class/display/vinfo | head -n1)"
        if [[ "$width" =~ ^[0-9]+$ && "$height" =~ ^[0-9]+$ ]] &&
           res="$(normalize_resolution "${width}x${height}")"; then
            echo "$res"
            return
        fi
    fi

    for state in /sys/kernel/debug/dri/*/state; do
        [ -r "$state" ] || continue
        while read -r candidate; do
            if res="$(normalize_resolution "$candidate")"; then
                echo "$res"
                return
            fi
        done < <(sed -n 's/.*name:\[\([0-9]\+x[0-9]\+\)p[0-9].*/\1/p' "$state")
    done

    for candidate in $(grep -oE "$RESOLUTION_RE" /sys/class/graphics/fb0/modes 2>/dev/null); do
        if res="$(normalize_resolution "$candidate")"; then
            echo "$res"
            return
        fi
    done
}

detected_res="$(detect_current_resolution)"

# Default scale factors
MENU_SCALE_FACTOR="0.400000"
MENU_WIDGET_SCALE_FACTOR="0.300000"

case "$detected_res" in
    "1920x1080")
        echo "1920x1080"
        sed -i -e '/gba.shaderset\=/c\gba.shaderset\=zfast_lcd_standard.glslp' /storage/.config/system/configs/system.cfg
        sed -i -e '/gbah.shaderset\=/c\gbah.shaderset\=zfast_lcd_standard.glslp' /storage/.config/system/configs/system.cfg
        ;;
    "1280x720")
        echo "1280x720"
        sed -i -e '/gba.shaderset\=/c\gba.shaderset\=zfast_lcd_standard.glslp' /storage/.config/system/configs/system.cfg
        sed -i -e '/gbah.shaderset\=/c\gbah.shaderset\=zfast_lcd_standard.glslp' /storage/.config/system/configs/system.cfg
        ;;
    "1024x768")
        echo "1024x768"
        Set_system_cfg_entry "famicom.ratio" "8/7"
        Set_system_cfg_entry "famicom.integerscale" "1"
        Set_system_cfg_entry "fds.ratio" "8/7"
        Set_system_cfg_entry "fds.integerscale" "1"
        Set_system_cfg_entry "nes.ratio" "8/7"
        Set_system_cfg_entry "nes.integerscale" "1"
        Set_system_cfg_entry "nesh.ratio" "8/7"
        Set_system_cfg_entry "nesh.integerscale" "1"
        Set_system_cfg_entry "ngp.integerscale" "1"
        Set_system_cfg_entry "ngpc.integerscale" "1"
        Set_system_cfg_entry "sfc.ratio" "8/7"
        Set_system_cfg_entry "sfc.integerscale" "1"
        Set_system_cfg_entry "snes.ratio" "8/7"
        Set_system_cfg_entry "snes.integerscale" "1"
        Set_system_cfg_entry "snesh.ratio" "8/7"
        Set_system_cfg_entry "snesh.integerscale" "1"
        Set_system_cfg_entry "wonderswancolor.integerscale" "1"
        ;;
    "960x720")
        echo "960x720"
        MENU_SCALE_FACTOR="0.550000"
        MENU_WIDGET_SCALE_FACTOR="0.550000"
        Set_system_cfg_entry "famicom.ratio" "8/7"
        Set_system_cfg_entry "famicom.integerscale" "1"
        Set_system_cfg_entry "fds.ratio" "8/7"
        Set_system_cfg_entry "fds.integerscale" "1"
        Set_system_cfg_entry "nes.ratio" "8/7"
        Set_system_cfg_entry "nes.integerscale" "1"
        Set_system_cfg_entry "nesh.ratio" "8/7"
        Set_system_cfg_entry "nesh.integerscale" "1"
        Set_system_cfg_entry "ngp.integerscale" "1"
        Set_system_cfg_entry "ngpc.integerscale" "1"
        Set_system_cfg_entry "sfc.ratio" "8/7"
        Set_system_cfg_entry "sfc.integerscale" "1"
        Set_system_cfg_entry "snes.ratio" "8/7"
        Set_system_cfg_entry "snes.integerscale" "1"
        Set_system_cfg_entry "snesh.ratio" "8/7"
        Set_system_cfg_entry "snesh.integerscale" "1"
        Set_system_cfg_entry "wonderswancolor.integerscale" "1"
        ;;
    "854x480")
        echo "854x480"
        Set_system_cfg_entry "famicom.ratio" "8/7"
        Set_system_cfg_entry "famicom.integerscale" "1"
        Set_system_cfg_entry "fds.ratio" "8/7"
        Set_system_cfg_entry "fds.integerscale" "1"
        Set_system_cfg_entry "nes.ratio" "8/7"
        Set_system_cfg_entry "nes.integerscale" "1"
        Set_system_cfg_entry "nesh.ratio" "8/7"
        Set_system_cfg_entry "nesh.integerscale" "1"
        Set_system_cfg_entry "ngp.integerscale" "1"
        Set_system_cfg_entry "ngpc.integerscale" "1"
        Set_system_cfg_entry "sfc.ratio" "8/7"
        Set_system_cfg_entry "sfc.integerscale" "1"
        Set_system_cfg_entry "snes.ratio" "8/7"
        Set_system_cfg_entry "snes.integerscale" "1"
        Set_system_cfg_entry "snesh.ratio" "8/7"
        Set_system_cfg_entry "snesh.integerscale" "1"
        Set_system_cfg_entry "wonderswancolor.integerscale" "1"
        ;;
    "960x544")
        echo "960x544"
        ;;
    "720x720")
        echo "720x720"
        Set_system_cfg_entry "atarilynx.ratio" "custom"
        Set_system_cfg_entry "atarilynx.integerscale" "0"
        Set_system_cfg_entry "dreamcast.ratio" "custom"
        Set_system_cfg_entry "dreamcast.integerscale" "0"
        Set_system_cfg_entry "famicom.ratio" "custom"
        Set_system_cfg_entry "famicom.integerscale" "0"
        Set_system_cfg_entry "fds.ratio" "custom"
        Set_system_cfg_entry "fds.integerscale" "0"
        Set_system_cfg_entry "gb.ratio" "core"
        Set_system_cfg_entry "gb.integerscale" "1"
        Set_system_cfg_entry "gbc.ratio" "core"
        Set_system_cfg_entry "gbc.integerscale" "1"
        Set_system_cfg_entry "gbch.ratio" "core"
        Set_system_cfg_entry "gbch.integerscale" "1"
        Set_system_cfg_entry "gbh.ratio" "core"
        Set_system_cfg_entry "gbh.integerscale" "1"
        Set_system_cfg_entry "genesis.ratio" "custom"
        Set_system_cfg_entry "genesis.integerscale" "0"
        Set_system_cfg_entry "genh.ratio" "custom"
        Set_system_cfg_entry "genh.integerscale" "0"
        Set_system_cfg_entry "megadrive.ratio" "custom"
        Set_system_cfg_entry "megadrive.integerscale" "0"
        Set_system_cfg_entry "nes.ratio" "custom"
        Set_system_cfg_entry "nes.integerscale" "0"
        Set_system_cfg_entry "nesh.ratio" "custom"
        Set_system_cfg_entry "nesh.integerscale" "0"
        Set_system_cfg_entry "ngp.ratio" "core"
        Set_system_cfg_entry "ngp.integerscale" "1"
        Set_system_cfg_entry "ngpc.ratio" "core"
        Set_system_cfg_entry "ngpc.integerscale" "1"
        Set_system_cfg_entry "pc.ratio" "custom"
        Set_system_cfg_entry "pc.integerscale" "0"
        Set_system_cfg_entry "psx.ratio" "custom"
        Set_system_cfg_entry "psx.integerscale" "0"
        Set_system_cfg_entry "saturn.ratio" "custom"
        Set_system_cfg_entry "saturn.integerscale" "0"
        Set_system_cfg_entry "segacd.ratio" "custom"
        Set_system_cfg_entry "segacd.integerscale" "0"
        Set_system_cfg_entry "sfc.ratio" "custom"
        Set_system_cfg_entry "sfc.integerscale" "0"
        Set_system_cfg_entry "snes.ratio" "custom"
        Set_system_cfg_entry "snes.integerscale" "0"
        Set_system_cfg_entry "snesh.ratio" "custom"
        Set_system_cfg_entry "snesh.integerscale" "0"
        Set_system_cfg_entry "wonderswan.ratio" "custom"
        Set_system_cfg_entry "wonderswan.integerscale" "0"
        Set_system_cfg_entry "wonderswancolor.ratio" "custom"
        Set_system_cfg_entry "wonderswancolor.integerscale" "0"
        ;;
    "640x480")
        echo "640x480"
        Set_system_cfg_entry "msx.ratio" "custom"
        Set_system_cfg_entry "msx.integerscale" "0"
        Set_system_cfg_entry "pico-8.ratio" "custom"
        Set_system_cfg_entry "pico-8.integerscale" "0"
        Set_system_cfg_entry "pokemini.ratio" "custom"
        Set_system_cfg_entry "pokemini.integerscale" "0"
        Set_system_cfg_entry "psp.ratio" "custom"
        Set_system_cfg_entry "psp.integerscale" "0"
        Set_system_cfg_entry "virtualboy.ratio" "custom"
        Set_system_cfg_entry "virtualboy.integerscale" "0"
        Set_system_cfg_entry "gbc.integerscale" "1"
        Set_system_cfg_entry "gb.integerscale" "1"
        ;;
    "480x320")
        echo "480x320"
        ;;
    *)
        echo "$detected_res"
        ;;
esac

if [ -f "/usr/config/modules/MOD_TOOLS/Bezels Installer.sh" ]; then
    bash "/usr/config/modules/MOD_TOOLS/Bezels Installer.sh" --skip-existing "${detected_res}"
fi



if [ "$HW_DEVICE" = "RK3326" ] || [ "$HW_DEVICE" = "RK3326S" ] || [ "$HW_DEVICE" = "S905" ]; then
    sed -i -e '/gba.shaderset\=/c\gba.shaderset\=handheld/dot.glslp' /storage/.config/system/configs/system.cfg
    sed -i -e '/gbah.shaderset\=/c\gbah.shaderset\=handheld/dot.glslp' /storage/.config/system/configs/system.cfg
fi

# 获取 QUIRK_DEVICE
if [ -z "$QUIRK_DEVICE" ]; then
    QUIRK_DEVICE="$(tr -d '\0' </sys/firmware/devicetree/base/model 2>/dev/null)"
    if [ -z "$QUIRK_DEVICE" ]; then
        QUIRK_DEVICE="$(tr -d '\0' </sys/class/dmi/id/sys_vendor 2>/dev/null) $(tr -d '\0' </sys/class/dmi/id/product_name 2>/dev/null)"
    fi
    QUIRK_DEVICE="$(echo ${QUIRK_DEVICE} | sed -e "s#[/]#-#g")"
fi

case "${QUIRK_DEVICE}" in
    "Anbernic RG ARC-D")
        echo "${QUIRK_DEVICE}"
        Set_system "RGARC-D"
    ;;
    "Anbernic RG ARC-S")
        echo "${QUIRK_DEVICE}"
        Set_system "RGARC-S"
    ;;
    "Anbernic RG353P")
        echo "${QUIRK_DEVICE}"
        Set_system "RG353P"
    ;;
    "Anbernic RG353PS")
        echo "${QUIRK_DEVICE}"
        Set_system "RG353PS"
        Set_system "RG353M"
    ;;
    "Anbernic RG353M"|RG353Mm)
        echo "${QUIRK_DEVICE}"
    ;;
    "Anbernic RG353V")
        echo "${QUIRK_DEVICE}"
        Set_system "RG353V"
    ;;
    "Anbernic RG353VS")
        echo "${QUIRK_DEVICE}"
        Set_system "RG353VS"
    ;;
    "Anbernic RG503")
        echo "${QUIRK_DEVICE}"
        Set_system "RG503"
    ;;
    "Anbernic RG552")
        echo "${QUIRK_DEVICE}"
        Set_system "RG552"
    ;;
    "Anbernic Win600")
        echo "${QUIRK_DEVICE}"
        Set_system "Win600"
    ;;
    "Powkiddy RK2023")
        echo "${QUIRK_DEVICE}"
        Set_system "RK2023"
    ;;
    "Powkiddy RGB20P")
        echo "${QUIRK_DEVICE}"
        Set_system "RGB20PRO"
    ;;
    "Powkiddy RGB30")
        echo "${QUIRK_DEVICE}"
        Set_system "RGB30"
    ;;
    "Powkiddy RGB20SX")
        echo "${QUIRK_DEVICE}"
        Set_system "RGB20SX"
    ;;
    "Powkiddy RGB10 MAX 3 Pro")
        echo "${QUIRK_DEVICE}"
        Set_system "RGB10MAX3PRO"
    ;;
    "Powkiddy RGB10 Max 3")
        echo "${QUIRK_DEVICE}"
        Set_system "X55"
    ;;
    "Powkiddy x35s")
        echo "${QUIRK_DEVICE}"
        Set_system "X35H"
    ;;
    "RGBMAX4")
        echo "${QUIRK_DEVICE}"
        Set_system "RGBMAX4"
    ;;
    "MINILOONG Pocket1")
        echo "${QUIRK_DEVICE}"
        Set_system "MINILOONG"
	set_setting key.hotkey.b=BTN_MODE
    ;;
#----------------------------------------以下已验证-------------------------------------#
# H700设备
    "Anbernic RG34XX")
        echo "${QUIRK_DEVICE}"
        Set_system "RG34XX"
    ;;
    "Anbernic RG CubeXX")
        echo "${QUIRK_DEVICE}"
        Set_system "RGCUBEXX"
    ;;
    "Anbernic RG40XX V")
        echo "${QUIRK_DEVICE}"
        Set_system "RG40XX-V"
    ;;
    "Anbernic RG40XX H")
        echo "${QUIRK_DEVICE}"
        Set_system "RG40XX-H"
    ;;
    "Anbernic RG28XX")
        echo "${QUIRK_DEVICE}"
        Set_system "RG28XX"
    ;;
    "Anbernic RG35XX 2024")
        echo "${QUIRK_DEVICE}"
        Set_system "RG35XX-2024"
    ;;
    "Anbernic RG35XX H")
        echo "${QUIRK_DEVICE}"
        Set_system "RG35XX-H"
    ;;
    "Anbernic RG35XX Plus")
        echo "${QUIRK_DEVICE}"
        Set_system "RG35XX-P"
    ;;
    "Anbernic RG35XX SP")
        echo "${QUIRK_DEVICE}"
        Set_system "RG35XX-SP"
    ;;
    "Anbernic RG34XX-SP")
        echo "${QUIRK_DEVICE}"
        Set_system "RG40XX-H"
    ;;
    "Anbernic RG35XX Pro")
        echo "${QUIRK_DEVICE}"
        Set_system "RG35XX-Pro"
    ;;
# 3326设备
# 稀范科技
    "XiFan MyMini")
        echo "${QUIRK_DEVICE}"
        Set_system "MyMini"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "XiFan Mini40")
        echo "${QUIRK_DEVICE}"
        Set_system "Mini40"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "XiFan XF35H")
        echo "${QUIRK_DEVICE}"
        Set_system "XF35H"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "XiFan R36Max")
        echo "${QUIRK_DEVICE}"
        Set_system "R36Max"
    ;;
    "XiFan R36Pro")
        echo "${QUIRK_DEVICE}"
        Set_system "R36Pro"
    ;;
    "XiFan XF40H")
        echo "${QUIRK_DEVICE}"
        Set_system "XF40H"
    ;;
    "XiFan XF40V")
        echo "${QUIRK_DEVICE}"
        Set_system "XF40V"
    ;;
    "XiFan XF28")
        echo "${QUIRK_DEVICE}"
        Set_system "XF28H"
    ;;
    "XiFan DC35V")
        echo "${QUIRK_DEVICE}"
        Set_system "DC35V"
    ;;
    "XiFan DC40V")
        echo "${QUIRK_DEVICE}"
        Set_system "DC40V"
    ;;
    "XiFan DC45V")
        echo "${QUIRK_DEVICE}"
        Set_system "DC45V"
    ;;
    "XiFan R36Max2")
        echo "${QUIRK_DEVICE}"
        Set_system "R36Max2"
    ;;
    "XiFan RF35H")
        echo "${QUIRK_DEVICE}"
        Set_system "RF35H"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "XiFan RF40H")
        echo "${QUIRK_DEVICE}"
        Set_system "RF40H"
    ;;
    "XiFan RF45V")
        echo "${QUIRK_DEVICE}"
        Set_system "RF45V"
    ;;
    "XiFan XF45V")
        echo "${QUIRK_DEVICE}"
        Set_system "XF45V"
    ;;
# 安伯尼克
    "Anbernic RG351M")
        echo "${QUIRK_DEVICE}"
        Set_system "RG351M"
    ;;
    "Anbernic RG351V")
        echo "${QUIRK_DEVICE}"
        Set_system "RG351V"
    ;;
# 亿米创
    "YMC A10Mini")
        echo "${QUIRK_DEVICE}"
        Set_system "A10mini"
    ;;
    "YMC A10Mini V4")
        echo "${QUIRK_DEVICE}"
        Set_system "A10miniv2"
    ;;
# 迪优米
    "Diium D-R28S")
        echo "${QUIRK_DEVICE}"
        Set_system "DR28S"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "Diium D007")
        echo "${QUIRK_DEVICE}"
        Set_system "D007"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
# Magicx
    "MagicX XU10")
        echo "${QUIRK_DEVICE}"
        Set_system "XU10"
    ;;
    "MagicX XU Mini M")
        echo "${QUIRK_DEVICE}"
        Set_system "XUMiniM"
    ;;
# 泡机堂
    "Powkiddy RGB10")
        echo "${QUIRK_DEVICE}"
        Set_system "RGB10"
        amixer -c 0 -M cset name="Playback Mux" HP
	set_setting key.dpad.events 1
    ;;
    "Powkiddy RGB20S")
        echo "${QUIRK_DEVICE}"
        amixer -c 0 -M cset name="Playback Mux" HP
        Set_system "RGB20S"
    ;;
    "Powkiddy RGB10X")
        echo "${QUIRK_DEVICE}"
        amixer -c 0 -M cset name="Playback Mux" HP
        Set_system "RGB10X"
    ;;
# 曼特科技
    "GameMT E6")
        echo "${QUIRK_DEVICE}"
        Set_system "E6"
        amixer -c 0 -M cset name="${DEVICE_PLAYBACK_PATH}" $DEVICE_PLAYBACK_PATH_SPK
    ;;
    "GameMT E6Plus")
        echo "${QUIRK_DEVICE}"
        Set_system "E6Plus"
    ;;
    "GameMT E5Plus")
        echo "${QUIRK_DEVICE}"
        Set_system "e5plus"
    ;;
# Odroid
    "ODROID-GO Super")
        echo "${QUIRK_DEVICE}"
        Set_system "OGS"
    ;;
# Game Console
    "Game Console R36S")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
    ;;
    "Game Console R36S Panel1")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
    ;;
    "Game Console R36S Panel2")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
    ;;
    "Game Console R36S Panel3")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
    ;;
    "Game Console R36S Panel4")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
    ;;
    "Game Console R50S")
        echo "${QUIRK_DEVICE}"
        Set_system "R50S"
    ;;
    "Game Console R33S")
        echo "${QUIRK_DEVICE}"
        Set_system "R33S"
    ;;
    "Game Console R36sPlus")
        echo "${QUIRK_DEVICE}"
        Set_system "R36sPlus"
    ;;
    "Game Console R45H")
        echo "${QUIRK_DEVICE}"
        Set_system "R45H"
    ;;
    "Game Console R46H")
        echo "${QUIRK_DEVICE}"
        Set_system "R46H"
    ;;
    "Game Console R40XX")
        echo "${QUIRK_DEVICE}"
        Set_system "R40XX"
    ;;
    "Game Console R40XX ProMax")
        echo "${QUIRK_DEVICE}"
        Set_system "R40xxProMax"
    ;;
# R36s克隆机
    "Clone R36s Type 2 With Amplifier")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "Clone R36s Type 2 Without Amplifier")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
    "Clone R36s Type 3 Panel1")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
    "Clone R36s Type 3 Panel2")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
    "Clone R36s Type 4")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
# R36s酱油机
    "Sauce R36s Panel1")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "Sauce R36s Panel2")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "Sauce R36s Panel3")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "Sauce R36s Panel4")
        echo "${QUIRK_DEVICE}"
        Set_system "R36S"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
# K36
    "Game Console K36")
        echo "${QUIRK_DEVICE}"
        Set_system "K36"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
# AISLPC
    "AISLPC K36S")
        echo "${QUIRK_DEVICE}"
        Set_system "K36S"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
    "AISLPC R36T")
        echo "${QUIRK_DEVICE}"
        Set_system "R36T"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
    "AISLPC R36TMax")
        echo "${QUIRK_DEVICE}"
        Set_system "R36TMax"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
# BatleXP
    "BatleXP G350")
        echo "${QUIRK_DEVICE}"
        Set_system "G350"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
# 其他无牌
    "Game Console XGB36")
        echo "${QUIRK_DEVICE}"
        Set_system "XGB36"
        amixer -c 0 -M cset name="Playback Mux" HP
    ;;
    "Game Console R36Ultra")
        echo "${QUIRK_DEVICE}"
        Set_system "R36Ultra"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
    "Game Console T16Max")
        echo "${QUIRK_DEVICE}"
        Set_system "T16Max"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
    "Game Console HG36")
        echo "${QUIRK_DEVICE}"
        Set_system "HG36"
        amixer -c 0 -M cset name="Playback Mux" SPK
    ;;
    "Game Console U8")
        echo "${QUIRK_DEVICE}"
        Set_system "U8"
    ;;
    "Game Console RX6H")
        echo "${QUIRK_DEVICE}"
        Set_system "RX6H"
    ;;
    "Game Console R40S")
        echo "${QUIRK_DEVICE}"
        Set_system "R40S"
    ;;
    "Game Console RG36")
        echo "${QUIRK_DEVICE}"
        Set_system "RG36"
    ;;
    "Game Console RG36PRO")
        echo "${QUIRK_DEVICE}"
        Set_system "RG36PRO"
    ;;
# 兜底
    *)
        echo "${QUIRK_DEVICE}"
        Set_system "SmartzOS"
    ;;
esac

cp -f /usr/config/retroarch/retroarch.cfg ${RACFG}
Set_ra_ext "$MENU_SCALE_FACTOR" "$MENU_WIDGET_SCALE_FACTOR"

if [ "$(systemctl is-active input)" = "active" ]
then
  systemctl restart input
fi

sync
