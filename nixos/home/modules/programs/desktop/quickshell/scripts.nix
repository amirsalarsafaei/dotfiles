{
  config,
  osConfig ? { },
  lib,
  pkgs,
  quickshell,
}:
let
  mkCavaConfig =
    name: framerate: bars:
    pkgs.writeText name ''
      [general]
      framerate = ${toString framerate}
      bars = ${toString bars}
      autosens = 1

      [input]
      method = pulse
      source = auto

      [output]
      method = raw
      channels = mono
      raw_target = /dev/stdout
      data_format = ascii
      ascii_max_range = 100
      bar_delimiter = 59
      frame_delimiter = 10

      [smoothing]
      monstercat = 1
      noise_reduction = 70
    '';

  cavaConfig = mkCavaConfig "sidebar-cava.conf" 40 32;
  cavaBarConfig = mkCavaConfig "bar-cava.conf" 30 12;

  hwDiscover = ''
    hwmon() {
      for hw in /sys/class/hwmon/hwmon*; do
        case " $* " in
          *" $(cat "$hw/name" 2>/dev/null || true) "*)
            echo "$hw"
            return
            ;;
        esac
      done
    }

    thermal() {
      local hw zone
      hw=$(hwmon coretemp k10temp zenpower)
      if [ -n "$hw" ] && [ -r "$hw/temp1_input" ]; then
        echo "$hw/temp1_input"
        return
      fi
      for zone in /sys/class/thermal/thermal_zone*; do
        if [ "$(cat "$zone/type" 2>/dev/null || true)" = x86_pkg_temp ]; then
          echo "$zone/temp"
          return
        fi
      done
      if [ -r /sys/class/thermal/thermal_zone0/temp ]; then
        echo /sys/class/thermal/thermal_zone0/temp
      fi
    }

    gpu_card() {
      local card
      for card in /sys/class/drm/card[0-9]; do
        if [ -r "$card/device/gpu_busy_percent" ] || [ -r "$card/gt/gt0/rc6_residency_ms" ] || [ -r "$card/device/tile0/gt0/gtidle/idle_residency_ms" ]; then
          echo "$card"
          return
        fi
      done
    }

    gpu_counter() {
      local card idle
      card=$(gpu_card)
      [ -n "$card" ] || return 0
      if [ -r "$card/device/gpu_busy_percent" ]; then
        echo "busy $card/device/gpu_busy_percent"
        return
      fi
      for idle in "$card/gt/gt0/rc6_residency_ms" "$card/device/tile0/gt0/gtidle/idle_residency_ms"; do
        if [ -r "$idle" ]; then
          echo "idle $idle"
          return
        fi
      done
    }

    gpu_scale() {
      local card
      card=$(gpu_card)
      [ -n "$card" ] || return 0
      set -- "$card/gt/gt0/rps_cur_freq_mhz" "$card/gt/gt0/rps_RP0_freq_mhz" \
        "$card/device/tile0/gt0/freq0/cur_freq" "$card/device/tile0/gt0/freq0/rp0_freq"
      while [ "$#" -ge 2 ]; do
        if [ -r "$1" ] && [ -r "$2" ]; then
          echo "$(cat "$2") $1"
          return
        fi
        shift 2
      done
    }
  '';

  barProbe = pkgs.writeShellApplication {
    name = "bar-probe";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
    ];
    text = ''
      ${hwDiscover}
      printf "%s\n" "$(thermal)"
      ${lib.getExe' pkgs.hyprland "hyprctl"} devices -j 2>/dev/null \
        | jq -r '([.keyboards[] | select(.main)][0] // .keyboards[0] // {}).active_keymap // ""' \
        || echo
      printf "%s\n" "$(gpu_counter)"
      printf "%s\n" "$(gpu_scale)"
    '';
  };

  hwProbe = pkgs.writeShellApplication {
    name = "hw-probe";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.gnused
      pkgs.jq
    ];
    text = ''
      ${hwDiscover}
      expand() {
        local part
        local IFS=,
        for part in $1; do
          case "$part" in
            *-*) seq "''${part%-*}" "''${part#*-}" ;;
            ?*) echo "$part" ;;
          esac
        done
      }

      read_first() {
        local file
        for file in "$@"; do
          if [ -r "$file" ]; then
            tr -s ' ' < "$file" | sed 's/ *$//'
            return
          fi
        done
      }

      performance=" $(expand "$(cat /sys/devices/cpu_core/cpus 2>/dev/null || true)" | tr '\n' ' ') "
      efficient=" $(expand "$(cat /sys/devices/cpu_atom/cpus 2>/dev/null || true)" | tr '\n' ' ') "
      threads=$(for dir in /sys/devices/system/cpu/cpu[0-9]*; do
        n=''${dir##*cpu}
        kind=""
        case "$performance" in *" $n "*) kind=p ;; esac
        case "$efficient" in *" $n "*) kind=e ;; esac
        echo "$n $(cat "$dir/topology/core_id" 2>/dev/null || echo "$n") $(cat "$dir/cache/index2/id" 2>/dev/null || echo -1) $(cat "$dir/cache/index2/size" 2>/dev/null || echo 0K) $(cat "$dir/cache/index3/id" 2>/dev/null || echo 0) $(cat "$dir/cache/index3/size" 2>/dev/null || echo 0K) $(cat "$dir/cpufreq/cpuinfo_max_freq" 2>/dev/null || echo 0) $kind"
      done | jq -Rn '
        def kb: rtrimstr("K") | tonumber? // 0;
        [inputs | split(" ") | {cpu: (.[0] | tonumber), core: (.[1] | tonumber), l2: (.[2] | tonumber), l2kb: (.[3] | kb), l3: (.[4] | tonumber), l3kb: (.[5] | kb), khz: (.[6] | tonumber? // 0), kind: (.[7] // "")}]
        | (map(.khz) | max // 0) as $top
        | map(.kind = (if .kind != "" then .kind elif $top > 0 and .khz > 0 and .khz < 0.85 * $top then "e" else "p" end) | del(.khz))
        | sort_by(.cpu)')

      fan=""
      fanHw=$(hwmon thinkpad asus dell_smm applesmc nct6775 nct6687 it87)
      for candidate in "$fanHw"/fan1_input /sys/class/hwmon/hwmon*/fan1_input; do
        if [ -r "$candidate" ]; then
          fan=$candidate
          break
        fi
      done

      nvme=$(hwmon nvme)
      card=$(gpu_card)
      gpuClock=""
      for candidate in "$card/gt_act_freq_mhz" "$card/gt/gt0/rps_act_freq_mhz"; do
        if [ -n "$card" ] && [ -r "$candidate" ]; then
          gpuClock="mhz $candidate"
          break
        fi
      done
      if [ -z "$gpuClock" ] && [ -n "$card" ]; then
        for candidate in "$card"/device/hwmon/hwmon*/freq1_input; do
          if [ -r "$candidate" ]; then
            gpuClock="hz $candidate"
            break
          fi
        done
      fi
      driver=""
      pci=""
      if [ -n "$card" ]; then
        driver=$(awk -F= '$1 == "DRIVER" { print $2 }' "$card/device/uevent" 2>/dev/null || true)
        pci=$(awk -F= '$1 == "PCI_ID" { print tolower($2) }' "$card/device/uevent" 2>/dev/null || true)
      fi

      battery=""
      ac=""
      for supply in /sys/class/power_supply/*; do
        case "$(cat "$supply/type" 2>/dev/null || true)" in
          Battery) [ -z "$battery" ] && [ -r "$supply/capacity" ] && battery=$supply ;;
          Mains) [ -z "$ac" ] && ac=$supply ;;
        esac
      done

      disk=""
      for block in /sys/block/nvme* /sys/block/sd* /sys/block/vd* /sys/block/mmcblk*; do
        if [ -e "$block/device" ]; then
          disk=''${block##*/}
          break
        fi
      done

      wifi=""
      for net in /sys/class/net/*; do
        if [ -d "$net/wireless" ]; then
          wifi=''${net##*/}
          break
        fi
      done

      generation=$(readlink /nix/var/nix/profiles/system 2>/dev/null | sed -n 's/^system-\([0-9]*\)-link$/\1/p' || true)

      jq -n \
        --arg vendor "$(awk -F': ' '/^vendor_id/ { print $2; exit }' /proc/cpuinfo)" \
        --arg model "$(awk -F': ' '/^model name/ { print $2; exit }' /proc/cpuinfo | sed 's/([^)]*)//g; s/ CPU / /; s/  */ /g')" \
        --argjson threads "$threads" \
        --arg temp "$(thermal)" \
        --arg fan "$fan" \
        --arg nvme "''${nvme:+$nvme/temp1_input}" \
        --arg gpu "$(gpu_counter)" \
        --arg gpuClock "$gpuClock" \
        --arg gpuScale "$(gpu_scale)" \
        --arg driver "$driver" \
        --arg pci "$pci" \
        --arg battery "$battery" \
        --arg ac "$ac" \
        --arg disk "$disk" \
        --arg diskModel "$(read_first "/sys/block/$disk/device/model")" \
        --arg wifi "$wifi" \
        --arg board "$(read_first /sys/class/dmi/id/product_version /sys/class/dmi/id/board_name)" \
        --arg boardVendor "$(read_first /sys/class/dmi/id/board_vendor)" \
        --arg bios "$(read_first /sys/class/dmi/id/bios_version)" \
        --arg kernel "$(uname -r)" \
        --arg generation "$generation" \
        '$ARGS.named'
    '';
  };

  stats = pkgs.writeShellApplication {
    name = "sidebar-stats";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
    ];
    text = ''
      ${hwDiscover}
      thermal_path="$(thermal)"
      prev_total=0
      prev_idle=0
      while :; do
        read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
        busy_idle=$((idle + iowait))
        total=$((user + nice + system + idle + iowait + irq + softirq + steal))
        cpu=0
        if [ "$prev_total" -gt 0 ] && [ "$total" -gt "$prev_total" ]; then
          delta=$((total - prev_total))
          cpu=$(((100 * (delta - (busy_idle - prev_idle))) / delta))
        fi
        prev_total=$total
        prev_idle=$busy_idle

        mem=$(awk '/^MemTotal:/ { total = $2 } /^MemAvailable:/ { avail = $2 } END { printf "%d", (total - avail) * 100 / total }' /proc/meminfo)
        temp=0
        if [ -n "$thermal_path" ] && [ -r "$thermal_path" ]; then
          temp=$(cat "$thermal_path" 2>/dev/null || echo 0)
        fi
        temp=$(( ''${temp:-0} / 1000 ))
        disk=$(df --output=pcent / | tail -n 1 | tr -dc '0-9')
        battery=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n 1 || true)
        status=$(cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -n 1 || true)

        echo "$cpu $mem $temp ''${disk:-0} ''${battery:--1} ''${status:-none}"
        sleep 2
      done
    '';
  };

  action = pkgs.writeShellApplication {
    name = "sidebar-action";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.systemd
      pkgs.networkmanager
      pkgs.bluez
      pkgs.brightnessctl
      pkgs.jcal
      pkgs.libnotify
      (osConfig.programs.uwsm.package or pkgs.uwsm)
      config.services.swaync.package
    ];
    text = ''
      user_active() {
        systemctl --user is-active --quiet "$1"
      }

      case "''${1:-}" in
        states)
          wifi=0
          [ "$(timeout 2 nmcli radio wifi 2>/dev/null || true)" = enabled ] && wifi=1
          bluetooth=0
          timeout 2 bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && bluetooth=1
          dnd=0
          [ "$(timeout 2 swaync-client -D 2>/dev/null || true)" = true ] && dnd=1
          night=0
          user_active hyprsunset.service && night=1
          caffeine=0
          user_active caffeine.service && caffeine=1
          focus=0
          ${config.custom.keys.commands.focusMode} status 2>/dev/null | grep -qx enabled && focus=1
          echo "$wifi $bluetooth $dnd $night $caffeine $focus"
          ;;
        info)
          jdate '+%d %B %Y' 2>/dev/null || echo
          read -r seconds _ < /proc/uptime
          seconds=''${seconds%.*}
          days=$((seconds / 86400))
          hours=$((seconds % 86400 / 3600))
          minutes=$((seconds % 3600 / 60))
          if [ "$days" -gt 0 ]; then
            echo "''${days}d ''${hours}h"
          elif [ "$hours" -gt 0 ]; then
            echo "''${hours}h ''${minutes}m"
          else
            echo "''${minutes}m"
          fi
          brightnessctl -m -c backlight 2>/dev/null | cut -d, -f4 | tr -d '%' | grep . || echo -1
          ;;
        brightness)
          brightnessctl -q -c backlight set "''${2:?percent}%"
          ;;
        caps)
          state=0
          for led in /sys/class/leds/*capslock*/brightness; do
            [ "$(cat "$led" 2>/dev/null || echo 0)" = 1 ] && state=1
          done
          echo "$state"
          ;;
        wifi)
          if [ "$(nmcli radio wifi)" = enabled ]; then nmcli radio wifi off; else nmcli radio wifi on; fi
          ;;
        bluetooth)
          if bluetoothctl show | grep -q 'Powered: yes'; then bluetoothctl power off; else bluetoothctl power on; fi
          ;;
        dnd)
          swaync-client -d -sw >/dev/null
          ;;
        night)
          if user_active hyprsunset.service; then
            systemctl --user stop hyprsunset.service
          else
            systemctl --user start hyprsunset.service
          fi
          ;;
        caffeine)
          systemctl --user start hypridle.service
          if user_active caffeine.service; then
            systemctl --user stop caffeine.service
            notify-send -t 2000 "Caffeine" "Idle timers back on"
          else
            systemd-run --user --quiet --collect --unit=caffeine \
              ${lib.getExe' pkgs.systemd "systemd-inhibit"} --what=idle --who=Caffeine \
              --why="Caffeine toggle" --mode=block ${lib.getExe' pkgs.coreutils "sleep"} infinity
            notify-send -t 2000 "Caffeine" "Screen stays awake"
          fi
          ;;
        focus)
          ${config.custom.keys.commands.focusMode}
          ;;
        lock)
          loginctl lock-session
          ;;
        suspend)
          systemctl suspend
          ;;
        logout)
          uwsm stop
          ;;
        reboot)
          systemctl reboot
          ;;
        poweroff)
          systemctl poweroff
          ;;
        *)
          echo "usage: sidebar-action <states|info|brightness N|caps|wifi|bluetooth|dnd|night|caffeine|focus|lock|suspend|logout|reboot|poweroff>" >&2
          exit 2
          ;;
      esac
    '';
  };

  agentsPick = pkgs.writeShellApplication {
    name = "agents-pick";
    text = ''
      exec ${quickshell} -c shell ipc call sidebar agents
    '';
  };

  agents = pkgs.writeShellApplication {
    name = "wall-agents";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.gnugrep
      pkgs.jq
      pkgs.util-linux
      config.programs.zellij.package
    ];
    text = ''
      hyprctl=${lib.getExe' pkgs.hyprland "hyprctl"}

      sessions() {
        { zellij list-sessions -n 2>/dev/null || true; } | awk 'sub(/ \[Created [^]]+ ago\] *(\(current\))?$/, "")'
      }

      clients() {
        { timeout 2 zellij -s "$1" action list-clients 2>/dev/null || true; } | tail -n +2 | grep -c . || true
      }

      focus() {
        local tab
        tab=$(timeout 2 zellij -s "$1" action list-panes -j 2>/dev/null \
          | jq -r --argjson id "$2" 'first(.[] | select((.is_plugin | not) and .id == $id) | .tab_id) // empty') || tab=""
        [ -n "$tab" ] || return 0
        timeout 2 zellij -s "$1" action go-to-tab-by-id "$tab" || true
        timeout 2 zellij -s "$1" action focus-pane-id "terminal_$2" || true
      }

      case "''${1:-}" in
        live)
          sessions | while IFS= read -r session; do
            { timeout 2 zellij -s "$session" action list-panes -j -a 2>/dev/null || true; } \
              | jq -c --arg session "$session" '
                  .[]?
                  | select((.is_plugin | not) and (.exited | not))
                  | (first(.program_status[]? | select(.app == "codex" and .id == null)) // null) as $program
                  | (((.pane_command // "") | capture("(^| )(?<variant>([^ ]*/bin/)?([-a-z0-9]*-)?(claude|codex|agy)(-sandbox)?)( |$)") | .variant | split("/") | last) // "") as $command
                  | (if $program != null and ($command | contains("codex") | not) then "codex" else $command end) as $variant
                  | select($variant != "")
                  | {key: "\($session)/\(.id)", value: {session: $session, pane: (.id | tostring), tab: (.tab_name // ""), title: (.title // ""), cwd: (.pane_cwd // ""), variant: $variant, program: $program}}' \
              || true
          done | jq -cs 'from_entries'
          ;;
        open)
          session=''${2:?session}
          pane=''${3:?pane}
          case "$pane" in
            "" | *[!0-9]*) exit 2 ;;
          esac
          running=$(sessions)
          grep -qxF -- "$session" <<<"$running" || exit 0
          window=$("$hyprctl" clients -j \
            | jq -r --arg session "$session" '
                [.[] | select(.title | ltrimstr("🔔 ") | ltrimstr("🔍 ") | . == $session or startswith($session + " | "))]
                | sort_by(.focusHistoryID) | first | .address // empty') || window=""
          if [ -n "$window" ]; then
            for _ in $(seq 20); do
              "$hyprctl" dispatch "hl.dsp.focus({ window = 'address:$window' })" >/dev/null
              [ "$("$hyprctl" activewindow -j | jq -r '.address // empty')" = "$window" ] && break
              sleep 0.05
            done
          else
            before=$(clients "$session")
            setsid -f ${lib.getExe (osConfig.programs.uwsm.package or pkgs.uwsm)} app -- \
              ${lib.getExe config.programs.ghostty.package} -e ${lib.getExe config.programs.zellij.package} attach "$session" >/dev/null 2>&1
            for _ in $(seq 60); do
              sleep 0.1
              [ "$(clients "$session")" -gt "$before" ] && break
            done
          fi
          focus "$session" "$pane"
          ;;
        *)
          echo "usage: wall-agents <live|open SESSION PANE>" >&2
          exit 2
          ;;
      esac
    '';
  };
in
{
  inherit
    cavaConfig
    cavaBarConfig
    barProbe
    hwProbe
    stats
    action
    agentsPick
    agents
    ;
}
