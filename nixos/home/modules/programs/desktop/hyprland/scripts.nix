{
  pkgs,
  lib,
  osConfig ? { },
  config,
  monitorEntries,
  compactOutput,
}:
let
  uwsmPkg = osConfig.programs.uwsm.package or pkgs.uwsm;
  monitorsJson = builtins.toJSON monitorEntries;

  pinnedJq = ''
    def pinned($p):
      if ($p | startswith("desc:"))
      then ((.description // "") | ascii_downcase | contains($p[5:] | ascii_downcase))
      else .name == $p
      end;

    def match_rule($rules):
      . as $m
      | first($rules[] | select($m | pinned(.output))) // {};
  '';

  screenshot = pkgs.writeShellApplication {
    name = "screenshot";
    runtimeInputs = [
      pkgs.grim
      pkgs.slurp
      pkgs.coreutils
      pkgs.findutils
      pkgs.local.clip-image
    ];
    text = ''
      dir="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/screenshots"
      mkdir -p "$dir"
      find "$dir" -name '*.png' -mmin +1440 -delete
      region=$(slurp) || exit 0
      file="$dir/screenshot-$(date +%Y-%m-%d_%H-%M-%S).png"
      grim -g "$region" "$file"
      exec clip-image "$file"
    '';
  };

  hyprMonitor = pkgs.writeShellApplication {
    name = "hypr-monitor";
    runtimeInputs = [
      pkgs.hyprland
      pkgs.jq
    ];
    text = ''
      q() {
        jq -Rn --arg s "$1" '$s | @json'
      }
      case "''${1:-}" in
        on)
          extra=""
          if [ -n "''${7:-}" ]; then
            extra="$extra, bitdepth = $7"
          fi
          if [ -n "''${8:-}" ]; then
            extra="$extra, cm = $(q "$8")"
          fi
          hyprctl eval "hl.monitor({ output = $(q "$2"), mode = $(q "$3"), position = $(q "$4"), scale = $(q "$5"), disabled = false, mirror = $(q "$6")$extra })" >/dev/null
          ;;
        off)
          hyprctl eval "hl.monitor({ output = $(q "$2"), disabled = true })" >/dev/null
          ;;
        *)
          echo "usage: hypr-monitor on OUTPUT MODE POSITION SCALE MIRROR [BITDEPTH] [CM] | off OUTPUT" >&2
          exit 2
          ;;
      esac
    '';
  };

  displayLid = pkgs.writeShellApplication {
    name = "display-lid";
    runtimeInputs = [
      pkgs.hyprland
      pkgs.jq
      pkgs.coreutils
      pkgs.gnugrep
      hyprMonitor
    ];
    text = ''
      lid_closed() {
        grep -qs closed /proc/acpi/button/lid/*/state
      }

      restore_panel() {
        hyprctl monitors all -j \
          | jq -r --argjson rules ${lib.escapeShellArg monitorsJson} '
            ${pinnedJq}
            .[] | select(.name | startswith("eDP"))
            | match_rule($rules) as $r
            | "\(.name)|\($r.mode // "preferred")|\($r.position // "auto")|\($r.scale // "auto")|\($r.bitdepth // "")|\($r.cm // "")"
          ' \
          | while IFS='|' read -r panel mode position scale bitdepth cm; do
              hypr-monitor on "$panel" "$mode" "$position" "$scale" "" "$bitdepth" "$cm"
            done
      }

      disable_panel() {
        hyprctl monitors -j \
          | jq -r '.[] | select(.name | startswith("eDP")) | .name' \
          | while read -r panel; do
              hypr-monitor off "$panel"
            done
      }

      external_count() {
        hyprctl monitors -j | jq '[.[] | select(.name | startswith("eDP") | not)] | length'
      }

      case "''${1:-sync}" in
        sync)
          if [ "$(external_count)" -eq 0 ]; then
            if ! hyprctl monitors -j | jq -e '.[] | select(.name | startswith("eDP"))' >/dev/null; then
              restore_panel
            fi
          elif lid_closed; then
            disable_panel
          fi
          ;;
        open)
          restore_panel
          ;;
        *)
          echo "usage: display-lid [sync|open]" >&2
          exit 2
          ;;
      esac
    '';
  };

  workspaceSplit = pkgs.writeShellApplication {
    name = "workspace-split";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.hyprland
      pkgs.jq
    ];
    text = ''
      order='sort_by([(.name | startswith("eDP") | not), .name]) | map(.name)'

      base() {
        hyprctl monitors all -j \
          | jq -r "($order) as \$o | (.[] | select(.focused) | .name) as \$f | (\$o | index(\$f)) * 10"
      }

      home() {
        local monitors workspaces batch
        monitors=$(hyprctl monitors all -j)
        batch=$(jq -r "
          ($order) as \$o
          | [.[] | select((.disabled | not) and .mirrorOf == \"none\")] as \$live
          | (\$live[] | .name as \$n | (\$o | index(\$n)) * 10 as \$b
              | (range(1; 11) | \"eval hl.workspace_rule({ workspace = '\(\$b + .)', monitor = '\(\$n)'\(if . == 1 then \", default = true\" else \"\" end) })\"),
                (select(.activeWorkspace.id <= \$b or .activeWorkspace.id > \$b + 10)
                  | \"dispatch hl.dsp.focus({ monitor = '\(\$n)' })\", \"dispatch hl.dsp.focus({ workspace = '\(\$b + 1)' })\")),
            (.[] | select(.focused) | \"dispatch hl.dsp.focus({ monitor = '\(.name)' })\")
        " <<< "$monitors" | paste -sd ';')
        [ -n "$batch" ] && hyprctl --batch "$batch" >/dev/null

        workspaces=$(hyprctl workspaces -j)
        batch=$(jq -r --argjson m "$monitors" "
          (\$m | $order) as \$o
          | [\$m[] | select((.disabled | not) and .mirrorOf == \"none\") | .name] as \$live
          | .[] | select(.id > 0)
          | \$o[((.id - 1) / 10 | floor)] as \$owner
          | select(\$owner != null and (\$live | index(\$owner)) != null and .monitor != \$owner)
          | \"dispatch hl.dsp.workspace.move({ workspace = '\(.id)', monitor = '\(\$owner)' })\"
        " <<< "$workspaces" | paste -sd ';')
        [ -n "$batch" ] && hyprctl --batch "$batch" >/dev/null
        true
      }

      case "''${1:-}" in
        focus)
          hyprctl dispatch "hl.dsp.focus({ workspace = '$(($(base) + $2))', on_current_monitor = true })" >/dev/null
          ;;
        move)
          target=$(($(base) + $2))
          hyprctl --batch "dispatch hl.dsp.window.move({ workspace = '$target', follow = false }); dispatch hl.dsp.focus({ workspace = '$target', on_current_monitor = true })" >/dev/null
          ;;
        home)
          home
          ;;
        *)
          echo "usage: workspace-split focus|move N | home" >&2
          exit 2
          ;;
      esac
    '';
  };

  displayWatch = pkgs.writeShellApplication {
    name = "display-watch";
    runtimeInputs = [
      pkgs.socat
      displayLid
      workspaceSplit
    ];
    text = ''
      display-lid sync || true
      workspace-split home || true
      socat -u UNIX-CONNECT:"$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock" - \
        | while IFS= read -r event; do
            case "$event" in
              monitoradded\>\>*|monitorremoved\>\>*|configreloaded\>\>*)
                display-lid sync || true
                workspace-split home || true
                ;;
            esac
          done
    '';
  };

  displayMenu = pkgs.writeShellApplication {
    name = "display-menu";
    runtimeInputs = [
      pkgs.hyprland
      pkgs.jq
      pkgs.rofi
      pkgs.libnotify
      displayLid
      hyprMonitor
    ];
    text = ''
      monitors=$(hyprctl monitors all -j)
      panel=$(jq -r '[.[] | select(.name | startswith("eDP")) | .name][0] // empty' <<< "$monitors")
      mapfile -t externals < <(jq -r '.[] | select(.name | startswith("eDP") | not) | .name' <<< "$monitors")

      enable_external() {
        local output=$1 position=$2 mode bitdepth cm
        IFS='|' read -r mode bitdepth cm < <(
          jq -r --arg name "$output" --argjson rules ${lib.escapeShellArg monitorsJson} '
            ${pinnedJq}
            (first(.[] | select(.name == $name)) // {})
            | match_rule($rules) as $r
            | "\($r.mode // "preferred")|\($r.bitdepth // "")|\($r.cm // "")"
          ' <<< "$monitors"
        )
        hypr-monitor on "$output" "$mode" "$position" auto "" "$bitdepth" "$cm"
      }

      if [ "''${#externals[@]}" -eq 0 ]; then
        display-lid open
        notify-send "Displays" "Laptop display restored; no external monitor connected"
        exit 0
      fi

      external="''${externals[0]}"
      if [ "''${#externals[@]}" -gt 1 ]; then
        external=$(printf '%s\n' "''${externals[@]}" | rofi -dmenu -i -no-custom -p "Display") || exit 0
      fi

      choice=$(
        {
          printf '%s\n' "Extend right" "Extend left" "Extend above" "Extend below"
          if [ -n "$panel" ]; then
            printf '%s\n' "Mirror laptop" "External only" "Laptop only"
          fi
          printf '%s\n' "Reset"
        } | rofi -dmenu -i -no-custom -p "󰍹  $external"
      ) || exit 0

      case "$choice" in
        "Extend right"|"Extend left"|"Extend above"|"Extend below")
          display-lid open
          case "$choice" in
            "Extend right") position=auto-right ;;
            "Extend left") position=auto-left ;;
            "Extend above") position=auto-up ;;
            "Extend below") position=auto-down ;;
          esac
          enable_external "$external" "$position"
          display-lid sync
          ;;
        "Mirror laptop")
          display-lid open
          hypr-monitor on "$external" preferred auto auto "$panel"
          ;;
        "External only")
          enable_external "$external" auto
          hypr-monitor off "$panel"
          ;;
        "Laptop only")
          display-lid open
          for output in "''${externals[@]}"; do
            hypr-monitor off "$output"
          done
          ;;
        "Reset")
          display-lid open
          for output in "''${externals[@]}"; do
            enable_external "$output" auto
          done
          display-lid sync
          ;;
      esac >/dev/null
    '';
  };

  spotifySpace = pkgs.writeShellApplication {
    name = "spotify-space";
    runtimeInputs = [
      pkgs.hyprland
      pkgs.jq
      pkgs.coreutils
      pkgs.libnotify
      pkgs.util-linux
      pkgs.socat
      uwsmPkg
    ];
    text = ''
      find_spotify() {
        hyprctl clients -j \
          | jq -r 'first(.[] | select((.class + " " + .initialClass) | test("spotify"; "i")) | "\(.address) \(.workspace.name)") // empty'
      }

      shown() {
        hyprctl monitors -j \
          | jq -e 'any(.[]; .focused and .specialWorkspace.name == "special:spotify")' >/dev/null
      }

      toggle() {
        if ! command -v spotify >/dev/null 2>&1; then
          notify-send "Spotify" "Spotify is not installed in this profile."
          return 0
        fi
        local found fresh=0 address workspace
        found=$(find_spotify)
        if [ -z "$found" ]; then
          setsid -f uwsm app -- spotify >/dev/null 2>&1
          for _ in $(seq 80); do
            sleep 0.25
            found=$(find_spotify)
            [ -n "$found" ] && break
          done
          [ -z "$found" ] && exit 0
          fresh=1
        fi

        address=''${found%% *}
        workspace=''${found#* }
        if [ "$workspace" != "special:spotify" ]; then
          hyprctl dispatch "hl.dsp.window.move({ workspace = 'special:spotify', follow = false, window = 'address:$address' })" >/dev/null
          fresh=1
        fi
        if [ "$fresh" -eq 1 ] && shown; then
          exit 0
        fi
        hyprctl dispatch "hl.dsp.workspace.toggle_special('spotify')" >/dev/null
      }

      watch() {
        socat -u UNIX-CONNECT:"$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock" - \
          | while IFS= read -r event; do
              case "$event" in
                workspacev2\>\>*)
                  if shown; then
                    hyprctl dispatch "hl.dsp.workspace.toggle_special('spotify')" >/dev/null
                  fi
                  ;;
              esac
            done
      }

      case "''${1:-toggle}" in
        toggle)
          toggle
          ;;
        watch)
          watch
          ;;
        *)
          echo "usage: spotify-space [toggle|watch]" >&2
          exit 2
          ;;
      esac
    '';
  };

  focusMode = pkgs.writeShellApplication {
    name = "focus-mode";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.hyprland
      pkgs.libnotify
    ];
    text = ''
      state="''${XDG_RUNTIME_DIR:-/tmp}/hypr-focus-mode"

      normal() {
        hyprctl reload >/dev/null
        ${lib.getExe displayLid} sync
        ${config.custom.keys.commands.barShow}
        rm -f "$state"
        notify-send \
          -a Hyprland \
          -h string:x-canonical-private-synchronous:hypr-focus-mode \
          "Focus mode off" \
          "Corners, spacing, and the bar are back"
      }

      focused() {
        hyprctl --batch "eval hl.config({ general = { gaps_in = 0, gaps_out = 0 }, decoration = { rounding = 0 } })${
          lib.optionalString (
            compactOutput != null
          ) "; eval hl.workspace_rule({ workspace = 'm[${compactOutput}]', gaps_in = 0, gaps_out = 0 })"
        }" >/dev/null
        touch "$state"
        ${config.custom.keys.commands.barHide}
        notify-send \
          -a Hyprland \
          -h string:x-canonical-private-synchronous:hypr-focus-mode \
          "Focus mode on" \
          "Edge-to-edge windows · press Super+Shift+G to restore the desktop"
      }

      case "''${1:-toggle}" in
        on)
          focused
          ;;
        off)
          normal
          ;;
        toggle)
          if [ -e "$state" ]; then
            normal
          else
            focused
          fi
          ;;
        status)
          if [ -e "$state" ]; then
            echo enabled
          else
            echo disabled
          fi
          ;;
        *)
          echo "usage: focus-mode [on|off|toggle|status]" >&2
          exit 2
          ;;
      esac
    '';
  };
in
{
  inherit
    screenshot
    hyprMonitor
    displayLid
    workspaceSplit
    displayWatch
    displayMenu
    spotifySpace
    focusMode
    ;
}
