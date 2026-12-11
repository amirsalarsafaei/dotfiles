{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.lyrics;
  hardening = import ../../../../../lib/systemd.nix { inherit lib; };

  python = pkgs.python3.withPackages (ps: [ ps.dbus-next ]);

  lyricsd = pkgs.writeShellApplication {
    name = "lyricsd";
    text = ''
      export LYRICS_STATE_DIR=${lib.escapeShellArg cfg.stateDir}
      export LYRICS_LEAD=${toString cfg.lead}
      exec ${lib.getExe python} ${./lyricsd.py} "$@"
    '';
  };
in
{
  options.custom.lyrics = {
    stateDir = lib.mkOption {
      type = lib.types.str;
      default = "lyrics";
      description = "Directory under $XDG_RUNTIME_DIR where lyricsd publishes track.json and line.json.";
    };
    lead = lib.mkOption {
      type = lib.types.float;
      default = 0.3;
      description = "Seconds each lyric line is shown ahead of its timestamp.";
    };
  };

  config = {
    custom.sessionBusProxy.lyricsd = {
      services = [ "lyricsd" ];
      call = hardening.mprisCalls [ ];
      broadcast = hardening.mprisSignals;
    };

    systemd.user.tmpfiles.rules = [ "d %t/${cfg.stateDir} 0700 - - -" ];

    systemd.user.services.lyricsd = {
      Unit = {
        Description = "Synced lyrics for the active MPRIS player";
        After = [ config.wayland.systemd.target ];
        PartOf = [ config.wayland.systemd.target ];
      };
      Service = lib.mkMerge [
        hardening.user
        {
          ExecStart = lib.getExe lyricsd;
          Restart = "on-failure";
          RestartSec = 5;
          RuntimeDirectory = [ cfg.stateDir ];
          RuntimeDirectoryMode = "0700";
          RuntimeDirectoryPreserve = "yes";
          CacheDirectory = [ "lyrics" ];
          CacheDirectoryMode = "0700";
          InaccessiblePaths = [ "/run/dbus" ];
          RestrictAddressFamilies = [
            "AF_INET"
            "AF_INET6"
          ];
        }
      ];
      Install.WantedBy = [ config.wayland.systemd.target ];
    };
  };
}
