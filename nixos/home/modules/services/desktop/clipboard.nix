{
  config,
  lib,
  pkgs,
  ...
}:
let
  hardening = import ../../../../lib/systemd.nix { inherit lib; };

  wayland = {
    BindReadOnlyPaths = [
      "-%t/wayland-0"
      "-%t/wayland-1"
    ];
    InaccessiblePaths = [ "/run/dbus" ];
    PrivateNetwork = true;
  };

  cliphistSandbox = lib.mkMerge [
    hardening.user
    wayland
    {
      Environment = [ "XDG_CACHE_HOME=%t" ];
      RuntimeDirectory = "cliphist";
      RuntimeDirectoryMode = "0700";
      # Both watchers share this directory; keep it across independent restarts.
      RuntimeDirectoryPreserve = "yes";
    }
  ];

  clipboardMenu = pkgs.writeShellApplication {
    name = "clipboard-menu";
    runtimeInputs = [
      pkgs.cliphist
      pkgs.coreutils
      pkgs.hyprland
      pkgs.jq
      pkgs.rofi
      pkgs.wl-clipboard
      pkgs.wtype
    ];
    text = ''
      active=$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // empty')
      cl() { XDG_CACHE_HOME="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" cliphist "$@"; }
      sel=$(cl list | rofi -dmenu -i -display-columns 2 -p "󰅍 Clipboard") || exit 0
      if [ -z "$sel" ]; then exit 0; fi
      printf '%s\n' "$sel" | cl decode | wl-copy
      sleep 0.12
      case "$active" in
        com.mitchellh.ghostty|*[Aa]lacritty*|*[Kk]itty*|*[Ff]oot*|org.wezfurlong.wezterm)
          wtype -M ctrl -M shift -k v -m shift -m ctrl ;;
        *)
          wtype -M ctrl -k v -m ctrl ;;
      esac
    '';
  };
in
{
  services.cliphist.enable = true;

  systemd.user.tmpfiles.rules = [
    "R %h/.cache/cliphist - - - -"
  ];

  home.packages = [ clipboardMenu ];

  custom.keys.commands.clipboard = lib.getExe clipboardMenu;

  systemd.user.services = {
    cliphist.Service = cliphistSandbox;
    cliphist-images = lib.mkIf config.services.cliphist.allowImages { Service = cliphistSandbox; };

    wl-clip-persist = {
      Unit = {
        Description = "Persist Wayland clipboard after the source app exits";
        PartOf = [ config.wayland.systemd.target ];
        After = [ config.wayland.systemd.target ];
      };
      Service = lib.mkMerge [
        hardening.user
        wayland
        {
          ExecStart = "${lib.getExe pkgs.wl-clip-persist} --clipboard regular";
          Restart = "always";
          RestartSec = 2;
        }
      ];
      Install.WantedBy = [ config.wayland.systemd.target ];
    };
  };
}
