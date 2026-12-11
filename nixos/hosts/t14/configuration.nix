{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  hardening = import ../../lib/systemd.nix { inherit lib; };
in
{
  imports = [
    inputs.lanzaboote.nixosModules.lanzaboote
    ./disko.nix
    ../../modules/laptop.nix
    ../../modules/work.nix
    ../../private/hosts/t14
    ../../private/work/security.nix
    ../../modules/logitech.nix
    ../../modules/virtualization.nix
  ];

  custom = {
    host = {
      isLaptop = true;
      isWork = true;
    };
    dynamicPowerProfiles = true;
    powerProfile = "performance";
    batteryPowerProfile = "power-saver";
    hyprland = {
      monitorConfig = "desc:LG Electronics LG Ultra HD,2560x1440@60,auto,auto";
      xwaylandDpi = 144;
      compactOutput = "eDP-1";
    };
  };

  home-manager.users.amirsalar.custom.desktop.javaUiScale = "1.5";

  systemd.services.rapl-power-limit = {
    description = "Raise the package power limit on AC in the performance profile";
    wantedBy = [ "graphical.target" ];
    after = [ "power-profiles-daemon.service" ];
    path = [ pkgs.coreutils ];
    serviceConfig = lib.mkMerge [
      hardening.system
      {
        Restart = "on-failure";
        RestartSec = 10;
        ReadWritePaths = [ "-/sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw" ];
        RestrictAddressFamilies = [ "none" ];
      }
    ];
    script = ''
      limit=/sys/class/powercap/intel-rapl-mmio:0/constraint_0_power_limit_uw
      target=28000000
      saved=""
      [ -e "$limit" ] || exit 0
      while :; do
        read -r current < "$limit"
        read -r online < /sys/class/power_supply/AC/online
        read -r profile < /sys/firmware/acpi/platform_profile
        if [ "$online" = 1 ] && [ "$profile" = performance ]; then
          if [ "$current" -lt "$target" ]; then
            saved=$current
            echo "$target" > "$limit" || true
          fi
        elif [ -n "$saved" ]; then
          if [ "$current" = "$target" ]; then
            echo "$saved" > "$limit" || true
          fi
          saved=""
        fi
        sleep 10
      done
    '';
  };

  services.thinkfan = {
    enable = true;
    sensors = [
      {
        type = "hwmon";
        query = "/sys/class/hwmon";
        name = "coretemp";
        indices = [ 1 ];
      }
    ];
    levels = [
      [
        0
        0
        42
      ]
      [
        1
        40
        50
      ]
      [
        3
        48
        56
      ]
      [
        5
        54
        62
      ]
      [
        7
        60
        72
      ]
      [
        "level full-speed"
        70
        32767
      ]
    ];
  };

  services.fprintd.enable = true;
  systemd.services.fprintd.serviceConfig.TimeoutStopSec = "5s";
  powerManagement.resumeCommands = "${lib.getExe' config.systemd.package "systemctl"} --no-block try-restart fprintd.service";
  services.logind.settings.Login = {
    HandlePowerKey = "ignore";
    HandlePowerKeyLongPress = "poweroff";
  };
  services.journald.settings.Journal.SyncIntervalSec = "5s";

  virtualisation.docker.enableOnBoot = false;
  services.printing.browsed.enable = false;

  boot = {
    # Before the first rebuild: nix shell nixpkgs#sbctl -c sudo sbctl create-keys
    # After rebuilding, run sudo sbctl verify before enabling Secure Boot.
    # Follow the enrollment guide; preserve dbx when entering firmware Setup Mode:
    # https://nix-community.github.io/lanzaboote/getting-started/enable-secure-boot.html
    loader.systemd-boot.enable = lib.mkForce false;
    lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
    };
    kernel.sysctl = {
      "kernel.softlockup_panic" = 1;
      "kernel.hardlockup_panic" = 1;
    };
  };

  environment.systemPackages = with pkgs; [
    sbctl
    libfido2
    s-tui
    stress-ng
    powertop
    linuxPackages_latest.cpupower
    linuxPackages_latest.turbostat
  ];

  system.stateVersion = "25.11";
}
