{
  lib,
  pkgs,
  secrets,
  config,
  inputs,
  ...
}:
let
  primaryUser = config.custom.user.name;
  browserPolicy = builtins.toJSON { DefaultBrowserSettingEnabled = false; };

  dataPython = pkgs.python312.withPackages (
    ps: with ps; [
      matplotlib
      numpy
      pandas
    ]
  );

  pythonData = pkgs.stdenvNoCC.mkDerivation {
    pname = "python-data";
    version = pkgs.python312.version;
    dontUnpack = true;
    installPhase = ''
      mkdir -p $out/bin
      ln -s ${lib.getExe' dataPython "python"} $out/bin/python-data
      ln -s ${lib.getExe' dataPython "python3"} $out/bin/python-data3
    '';
  };

  sshAskpassSkAware = pkgs.writeShellApplication {
    name = "ssh-askpass-sk-aware";
    runtimeInputs = [
      pkgs.libnotify
      pkgs.glib
      pkgs.lxqt.lxqt-openssh-askpass
    ];
    text = ''
      msg="''${1:-Touch your security key to continue}"

      if [ "''${SSH_ASKPASS_PROMPT:-}" = "none" ]; then
        id="$(notify-send -p -u critical -a SSH -i auth-fingerprint-symbolic \
          -h string:x-canonical-private-synchronous:ssh-sk-touch \
          "Touch your YubiKey" "$msg")" || id=""

        cleanup() {
          if [ -n "$id" ]; then
            gdbus call --session \
              --dest org.freedesktop.Notifications \
              --object-path /org/freedesktop/Notifications \
              --method org.freedesktop.Notifications.CloseNotification \
              "$id" >/dev/null 2>&1 || true
          fi
          exit 0
        }
        trap cleanup TERM INT HUP

        while true; do sleep 86400 & wait $!; done
      fi

      exec lxqt-openssh-askpass "$@"
    '';
  };
in
{
  imports = [
    inputs.stylix.nixosModules.stylix
    ./greeter.nix
    ../../modules/defguard-client.nix
    ../../modules/desktop-networking.nix
    ../../modules/docker.nix
    ../../modules/home-network.nix
    ../../modules/local-kubernetes.nix
    ../../modules/local-postgresql.nix
    ../../modules/personal.nix
    ../../modules/power-profile.nix
    ../../modules/ubuntu-vm.nix
  ];

  config = {
    boot = {
      loader.efi.canTouchEfiVariables = lib.mkDefault true;
      kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
    };

    virtualisation.docker.enable = lib.mkDefault true;
    custom = {
      defguardClient.enable = lib.mkDefault true;
      localKubernetes.enable = lib.mkDefault true;
      localPostgresql.enable = lib.mkDefault true;
      ubuntuVm.enable = lib.mkDefault true;
    };

    environment.pathsToLink = [
      "/share/xdg-desktop-portal"
      "/share/applications"
    ];

    programs.wireshark = {
      enable = true;
      package = pkgs.wireshark;
    };

    services.xserver.enable = true;

    services.xserver.xkb = {
      layout = "us,ir";
      options = "grp:alt_shift_toggle,caps:none";
      variant = "";
    };

    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      wireplumber = {
        enable = true;
        extraConfig."51-airpods" = {
          "wireplumber.settings"."bluetooth.autoswitch-to-headset-profile" = true;
          "monitor.bluez.rules" = [
            {
              matches = [ { "device.name" = "bluez_card.CC_22_FE_69_EF_55"; } ];
              actions.update-props."session.dont-restore-off-profile" = true;
            }
          ];
        };
      };
    };

    services.libinput.enable = true;

    users.users.${primaryUser} = {
      isNormalUser = true;
      extraGroups = [
        "wheel"
        "input"
        "video"
        "kvm"
        "audio"
        "networkmanager"
        "dialout"
        "render"
        "podman"
        "wireshark"
      ];
      packages = [ pkgs.firefox ];
      shell = pkgs.zsh;
    };

    hardware = {
      graphics.enable = true;

      bluetooth = {
        enable = true;
        powerOnBoot = true;
        settings.General.DeviceID = "bluetooth:004C:0000:0000";
      };
    };

    services.usbmuxd.enable = true;

    environment.sessionVariables = {
      NIXOS_OZONE_WL = "1";
    };

    environment.etc."opt/chrome/policies/managed/default-browser.json".text = browserPolicy;
    environment.etc."chromium/policies/managed/default-browser.json".text = browserPolicy;

    programs.hyprland = {
      enable = true;
      withUWSM = true;
    };

    programs.zsh = {
      enable = true;
      enableCompletion = false;
      enableGlobalCompInit = false;
    };

    programs.nix-ld.enable = true;
    programs.dconf.enable = true;
    programs.thunar = {
      enable = true;
      plugins = [ pkgs.thunar-archive-plugin ];
    };
    services.gvfs.enable = true;
    services.tumbler.enable = true;
    services.upower.enable = true;
    services.fwupd.enable = true;

    nix = {
      settings = {
        extra-substituters = [
          "https://devenv.cachix.org"
        ];
        extra-trusted-public-keys = [
          "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
        ];
        keep-outputs = true;
        keep-derivations = true;
        max-jobs = lib.mkDefault 3;
        cores = lib.mkDefault 4;
        tarball-ttl = 2419200;
        min-free = 1073741824;
        max-free = 5368709120;
      };
      daemonCPUSchedPolicy = lib.mkDefault "batch";
      daemonIOSchedClass = lib.mkDefault "idle";
    };

    services.blueman.enable = true;
    hardware.keyboard.qmk.enable = true;

    fonts.fontDir.enable = true;
    fonts.fontconfig.enable = true;

    services.acpid.enable = true;
    xdg.autostart.enable = true;
    systemd.user.settings.Manager.DefaultTimeoutStopSec = "10s";

    xdg.portal = {
      enable = true;
      extraPortals = [
        pkgs.xdg-desktop-portal-gtk
      ];
      config = {
        common = {
          default = [ "gtk" ];
          "org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
        };
        hyprland = {
          default = [
            "hyprland"
            "gtk"
          ];
          "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
        };
      };
    };

    swapDevices = [
      {
        device = "/swapfile";
        size = 16 * 1024;
      }
    ];

    services.displayManager = {
      defaultSession = "hyprland-uwsm";
    };

    services.printing.enable = true;

    security.polkit.enable = true;

    security.pam.services = {
      login = {
        enableGnomeKeyring = true;
        fprintAuth = false;
      };
      passwd = {
        enableGnomeKeyring = true;
        rules.password.unix.control = lib.mkForce "required";
      };
      hyprlock = {
        enable = true;
        enableGnomeKeyring = true;
      };
    };

    services.gnome.gnome-keyring.enable = true;
    services.gnome.gcr-ssh-agent.enable = false;
    programs.seahorse.enable = true;

    programs.ssh = {
      startAgent = true;
      askPassword = lib.getExe sshAskpassSkAware;
      extraConfig = ''
        AddKeysToAgent yes
      '';
    };

    environment.systemPackages = with pkgs; [
      pythonData
      git
      vim
      wget
      zsh
      brightnessctl
      xdg-utils
      iwd
      alsa-utils
      wireplumber
      kdePackages.qtmultimedia
      (pkgs.runCommand "ssh-askpass-default" { } ''
        mkdir -p "$out/bin"
        ln -s ${lib.getExe sshAskpassSkAware} "$out/bin/ssh-askpass"
      '')
    ];

    programs.gnupg.agent = {
      enable = true;
      enableSSHSupport = false;
      pinentryPackage = pkgs.pinentry-qt;
      settings = {
        default-cache-ttl = 3600;
        max-cache-ttl = 86400;
      };
    };

    services.dbus.packages = [
      pkgs.gcr_4
    ];

    environment.variables = lib.mkIf (!config.custom.host.isWork) {
      GOOGLE_DEFAULT_CLIENT_ID = secrets.google.clientId;
      GOOGLE_DEFAULT_CLIENT_SECRET = secrets.google.clientSecret;
      GOOGLE_API_KEY = secrets.google.apiKey;
    };

    services.pcscd.enable = true;

    services.udev.packages = [
      pkgs.yubikey-personalization
      (pkgs.writeTextFile {
        name = "rog-azoth-udev-rules";
        destination = "/etc/udev/rules.d/70-rog-azoth.rules";
        text = ''
          SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", ATTR{idVendor}=="0b05", ATTR{idProduct}=="1a83", TAG+="uaccess"
        '';
      })
    ];
  };
}
