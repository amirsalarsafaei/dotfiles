{
  config,
  lib,
  pkgs,
  ...
}:
let
  oledCfg = config.custom.desktop.oledPowerSync;

  tehranTime = pkgs.writeShellApplication {
    name = "tehran-time";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      TZ=Asia/Tehran TZDIR=${pkgs.tzdata}/share/zoneinfo exec date "''${@:-+%H:%M}"
    '';
  };

  oledSet = pkgs.writeShellApplication {
    name = "oled-set";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.hyprland
      pkgs.jq
      pkgs.libnotify
    ];
    text = ''
      state="''${XDG_RUNTIME_DIR:-/tmp}/oled-display"
      panels() {
        hyprctl monitors -j \
          | jq -r '.[] | select(.name | startswith("eDP")) | "\(.name)|\(.width)x\(.height)@\(.refreshRate)|\(.x)x\(.y)|\(.scale)"'
      }
      case "''${1:-}" in
        on)
          if [ -s "$state" ]; then
            while IFS='|' read -r output mode position scale; do
              hyprctl eval "hl.monitor({ output = '$output', mode = '$mode', position = '$position', scale = '$scale', disabled = false, mirror = \"\" })" >/dev/null
            done < "$state"
          elif ! hyprctl monitors -j | jq -e '.[] | select(.name | startswith("eDP"))' >/dev/null; then
            output=$(hyprctl monitors all -j | jq -r '[.[] | select(.name | startswith("eDP"))][0].name // empty')
            if [ -z "$output" ]; then
              echo "No internal panel found" >&2
              exit 1
            fi
            hyprctl eval "hl.monitor({ output = '$output', mode = 'preferred', position = 'auto', scale = 'auto', disabled = false, mirror = \"\" })" >/dev/null
          fi
          notify-send "Internal Display" "Enabled"
          ;;
        off)
          pending=$(mktemp)
          panels > "$pending"
          if [ ! -s "$pending" ]; then
            rm -f "$pending"
            notify-send "Internal Display" "Already disabled"
            exit 0
          fi
          mv "$pending" "$state"
          while IFS='|' read -r output _ _ _; do
            hyprctl eval "hl.monitor({ output = '$output', disabled = true })" >/dev/null
          done < "$state"
          notify-send "Internal Display" "Disabled"
          ;;
        *)
          echo "Usage: oled-set {on|off}" >&2
          exit 1
          ;;
      esac
    '';
  };

  oledPowerSync = pkgs.writeShellApplication {
    name = "oled-power-sync";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.hyprland
      pkgs.jq
      oledSet
    ];
    text = ''
      online=$(cat /sys/class/power_supply/${lib.escapeShellArg oledCfg.acSupply}/online 2>/dev/null || echo 0)
      if [ "$online" = "1" ]; then
        if hyprctl monitors -j | jq -e '.[] | select(.name | startswith("eDP") | not)' >/dev/null; then
          oled-set off
        fi
      elif ! hyprctl monitors -j | jq -e '.[] | select(.name | startswith("eDP"))' >/dev/null; then
        oled-set on
      fi
    '';
  };

  oledToggle = pkgs.writeShellApplication {
    name = "oled-toggle";
    runtimeInputs = [
      pkgs.hyprland
      pkgs.jq
      oledSet
    ];
    text = ''
      if hyprctl monitors -j | jq -e '.[] | select(.name | startswith("eDP"))' > /dev/null; then
        oled-set off
      else
        oled-set on
      fi
    '';
  };

  volume = pkgs.writeShellApplication {
    name = "volume";
    runtimeInputs = [
      pkgs.gnused
      pkgs.libnotify
      pkgs.quickshell
      pkgs.wireplumber
    ];
    text = ''
      get_volume() {
        wpctl get-volume @DEFAULT_AUDIO_SINK@ | sed -e 's/[^0-9]*\([0-9]\+\)\.\([0-9]\+\)[^0-9]*/\1\2/g'
      }

      is_mute() {
        [[ "$(wpctl get-volume @DEFAULT_AUDIO_SINK@)" == *"MUTED"* ]]
      }

      send_notification() {
        if quickshell -c shell ipc call osd volume >/dev/null 2>&1; then
          return
        fi
        if is_mute; then
          notify-send -h string:x-canonical-private-synchronous:volume "Muted"
        else
          notify-send -h string:x-canonical-private-synchronous:volume -h int:value:"$(get_volume)" "Volume"
        fi
      }

      case "''${1:-}" in
        up)
          wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+ -l 1
          send_notification
          ;;
        down)
          wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
          send_notification
          ;;
        mute)
          wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
          send_notification
          ;;
        *)
          echo "Usage: volume {up|down|mute}" >&2
          exit 1
          ;;
      esac
    '';
  };

  brightness = pkgs.writeShellApplication {
    name = "brightness";
    runtimeInputs = [
      pkgs.brightnessctl
      pkgs.coreutils
      pkgs.gawk
      pkgs.libnotify
      pkgs.quickshell
    ];
    text = ''
      case "''${1:-}" in
        up)
          set_to="+10%"
          ;;
        down)
          set_to="10%-"
          ;;
        *)
          echo "Usage: brightness {up|down}" >&2
          exit 1
          ;;
      esac

      mapfile -t devices < <(brightnessctl -l -m | awk -F',' '$2 == "backlight" {print $1}')

      for dev in "''${devices[@]}"; do
        brightnessctl -d "$dev" set "$set_to" > /dev/null
      done

      if [ "''${#devices[@]}" -gt 0 ]; then
        current=$(brightnessctl -d "''${devices[0]}" -m | cut -d',' -f4 | tr -d '%')
        quickshell -c shell ipc call osd brightness "$current" >/dev/null 2>&1 ||
          notify-send -h string:x-canonical-private-synchronous:brightness -h int:value:"$current" "Brightness: $current%"
      fi
    '';
  };

  td = pkgs.writeShellApplication {
    name = "td";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.gnugrep
      pkgs.gnused
      pkgs.libnotify
      tehranTime
    ];
    text = ''
      vault="$HOME/${config.custom.obsidian.vaultRel}"
      dir="$vault/daily notes"
      today="$(tehran-time +%F)"
      note="$dir/$today.md"

      mkdir -p "$dir"

      ensure_note() {
        if [ ! -f "$note" ]; then
          sed "s/{{date}}/$today/" "$vault/Templates/Daily note.md" > "$note"
        fi
      }

      add_task() {
        awk -v line="$1" '
          function flush() { for (; blanks > 0; blanks--) print "" }
          /^## / {
            if (today && !done) { if (!filled) print ""; print line; done = 1 }
            flush()
            today = index($0, "## 📅 Today") == 1
            filled = 0
            print
            next
          }
          /^[[:space:]]*$/ { blanks++; next }
          today && !done && /^- \[ \][[:space:]]*$/ { flush(); print line; done = 1; next }
          { flush(); print; if (today) filled = 1 }
          END { if (!done) { flush(); print line } }
        ' "$note" > "$note.tmp"
        mv "$note.tmp" "$note"
      }

      case "''${1:-}" in
        -e|--edit)
          ensure_note
          exec "''${EDITOR:-nvim}" "$note"
          ;;
        "")
          if [ -f "$note" ]; then
            grep -nE '^\s*- \[ \] *\S' "$note" || echo "No open tasks for $today."
          else
            echo "No daily note for $today yet. Add one with: td <task>"
          fi
          ;;
        *)
          ensure_note
          task="$*"
          add_task "$(printf -- '- [ ] %s ➕ %s' "$task" "$today")"
          notify-send -a Obsidian -i obsidian "Task added" "$task"
          ;;
      esac
    '';
  };

  kbdbacklight = pkgs.writeShellApplication {
    name = "kbdbacklight";
    runtimeInputs = [
      pkgs.brightnessctl
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.libnotify
    ];
    text = ''
      case "''${1:-}" in
        up)
          set_to="+20%"
          ;;
        down)
          set_to="20%-"
          ;;
        *)
          echo "Usage: kbdbacklight {up|down}" >&2
          exit 1
          ;;
      esac

      kbd_dev=$(brightnessctl -l | grep -i kbd | head -1 | cut -d"'" -f2)

      if [ -z "$kbd_dev" ]; then
        notify-send "Keyboard Backlight" "No keyboard backlight found"
        exit 1
      fi

      brightnessctl -d "$kbd_dev" set "$set_to" > /dev/null
      current=$(brightnessctl -d "$kbd_dev" -m | cut -d',' -f4 | tr -d '%')
      notify-send -h int:value:"$current" "Keyboard Backlight"
    '';
  };

  yubikeyTotp = pkgs.writeShellApplication {
    name = "yubikey-totp";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.libnotify
      pkgs.rofi
      pkgs.wtype
      pkgs.yubikey-manager
    ];
    text = ''
      error_file=$(mktemp)
      trap 'rm -f "$error_file"' EXIT
      password=""

      fail() {
        notify-send -u critical "YubiKey TOTP" "$1"
        exit 1
      }

      oath() {
        if [[ -n "$password" ]]; then
          printf '%s\n' "$password" | ykman oath "$@" 2>"$error_file"
        else
          ykman oath "$@" </dev/null 2>"$error_file"
        fi
      }

      ask_password() {
        local args=(-dmenu -password -p "  YubiKey password" -theme-str 'listview { enabled: false; }')
        if [[ -n "$1" ]]; then
          args+=(-mesg "$1")
        fi
        rofi "''${args[@]}" </dev/null
      }

      if ! info=$(oath info); then
        error=$(<"$error_file")
        fail "''${error:-Unable to read OATH status}"
      fi

      needs_password=false
      if [[ "$info" == *"Password protection: enabled"* && "$info" != *"remembered by ykman"* ]]; then
        needs_password=true
      fi

      message=""
      while true; do
        if [[ "$needs_password" == true ]]; then
          password=$(ask_password "$message") || exit 0
          [[ -n "$password" ]] || exit 0
        fi
        if accounts=$(oath accounts list --remember); then
          break
        fi
        error=$(<"$error_file")
        if [[ "$needs_password" == true && "$error" == *"Wrong password"* ]]; then
          message="Wrong password, try again"
          continue
        fi
        fail "''${error:-Unable to read OATH accounts}"
      done

      if [[ -z "$accounts" ]]; then
        notify-send "YubiKey TOTP" "No OATH accounts found"
        exit 0
      fi

      choice=$(printf '%s\n' "$accounts" | rofi -dmenu -i -no-custom -p "  YubiKey TOTP") || exit 0
      [[ -n "$choice" ]] || exit 0

      notify-send -t 5000 "YubiKey TOTP" "Touch your YubiKey if it flashes"
      if ! code=$(oath accounts code --single "$choice"); then
        error=$(<"$error_file")
        fail "''${error:-Unable to generate code}"
      fi

      sleep 0.15
      printf '%s' "$code" | wtype -
    '';
  };
in
{
  options.custom.desktop.oledPowerSync = {
    enable = lib.mkEnableOption "Sync internal OLED panel state with AC power";
    acSupply = lib.mkOption {
      type = lib.types.str;
      default = "ACAD";
      description = "Power supply name under /sys/class/power_supply.";
    };
  };

  config = {
    systemd.user.services.oled-power-sync = lib.mkIf oledCfg.enable {
      Unit.Description = "Sync internal OLED panel to AC power state";
      Service = {
        Type = "oneshot";
        ExecStart = lib.getExe oledPowerSync;
      };
    };

    home.packages = [
      tehranTime
      oledSet
      oledToggle
      volume
      brightness
      td
      kbdbacklight
      yubikeyTotp
    ]
    ++ lib.optional oledCfg.enable oledPowerSync;
  };
}
