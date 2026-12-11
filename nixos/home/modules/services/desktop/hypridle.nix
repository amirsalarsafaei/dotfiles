{
  config,
  lib,
  pkgs,
  ...
}:
let
  dpms =
    action:
    pkgs.writeShellApplication {
      name = "dpms-${action}";
      runtimeInputs = [
        pkgs.coreutils
        pkgs.hyprland
      ];
      text = ''
        date +%s%3N > "''${XDG_RUNTIME_DIR:?}/dpms.state"
        exec hyprctl dispatch 'hl.dsp.dpms({ action = "${action}" })'
      '';
    };

  afterSleep = pkgs.writeShellApplication {
    name = "hypridle-after-sleep";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.hyprland
      pkgs.jq
    ];
    text = ''
      sleep 2
      if ! hyprctl monitors -j | jq -e 'length > 0' >/dev/null; then
        output=$(hyprctl monitors all -j | jq -r '[.[] | select(.name | startswith("eDP"))][0].name // empty')
        if [ -n "$output" ]; then
          hyprctl eval "hl.monitor({ output = '$output', mode = 'preferred', position = 'auto', scale = 'auto', disabled = false, mirror = \"\" })" >/dev/null || true
        fi
      fi
      ${lib.getExe (dpms "off")}
      sleep 1
      exec ${lib.getExe (dpms "on")}
    '';
  };

  loginctl = lib.getExe' pkgs.systemd "loginctl";
  systemctl = lib.getExe' pkgs.systemd "systemctl";
  brightnessctl = lib.getExe pkgs.brightnessctl;
in
{
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        before_sleep_cmd = "${loginctl} lock-session";
        after_sleep_cmd = lib.getExe afterSleep;
        ignore_dbus_inhibit = false;
        lock_cmd =
          config.custom.keys.commands.lockScreen
            or "${lib.getExe' pkgs.procps "pidof"} hyprlock || ${lib.getExe pkgs.hyprlock}";
      };
      listener = [
        {
          timeout = 150;
          on-timeout = "${brightnessctl} -c backlight -s set 10%";
          on-resume = "${brightnessctl} -c backlight -r";
        }
        {
          timeout = 500;
          on-timeout = "${loginctl} lock-session";
        }
        {
          timeout = 600;
          on-timeout = lib.getExe (dpms "off");
          on-resume = lib.getExe (dpms "on");
        }
        {
          timeout = 1200;
          on-timeout = "${systemctl} suspend";
        }
      ];
    };
  };
}
