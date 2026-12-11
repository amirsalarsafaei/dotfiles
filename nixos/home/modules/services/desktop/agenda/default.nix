{
  config,
  lib,
  pkgs,
  ...
}:
let
  planner = config.custom.claudeCode.planner.enable;
  hardening = import ../../../../../lib/systemd.nix { inherit lib; };
  vaultRel = config.custom.obsidian.vaultRel;

  network = [
    "AF_INET"
    "AF_INET6"
  ];

  agendaSandbox = {
    CacheDirectory = [ "agenda-os" ];
    CacheDirectoryMode = "0700";
    BindPaths = [ "%h/.local/share/gcalcli" ];
    BindReadOnlyPaths = [
      "-%h/.config/gcalcli"
      "-%h/${vaultRel}"
    ];
    InaccessiblePaths = [ "/run/dbus" ];
    RestrictAddressFamilies = network;
  };

  agenda = pkgs.writeShellApplication {
    name = "agenda-os";
    runtimeInputs = [ pkgs.python3 ];
    text = ''
      export AGENDA_GCALCLI=${lib.getExe pkgs.gcalcli}
      export AGENDA_NOTIFY_SEND=${lib.getExe pkgs.libnotify}
      export AGENDA_OAUTH_CLIENT=${config.sops.secrets.google_calendar_oauth_client.path}
      export AGENDA_TERMINAL=${lib.getExe config.programs.ghostty.package}
      export AGENDA_VAULT="$HOME/${vaultRel}"
      export AGENDA_SELF="$0"
      exec ${lib.getExe pkgs.python3} ${./agenda.py} "$@"
    '';
  };

  mcpPython = pkgs.python3.withPackages (ps: [
    ps.google-auth
    ps.mcp
    ps.requests
  ]);

  mcpServer = pkgs.writeShellApplication {
    name = "agenda-mcp";
    text = ''
      export PYTHONTZPATH=${pkgs.tzdata}/share/zoneinfo
      export AGENDA_BUSCTL=${lib.getExe' pkgs.systemd "busctl"}
      exec ${lib.getExe mcpPython} ${./agenda_mcp.py} "$@"
    '';
  };

  mcpSocket = "agenda/mcp.sock";

  mcpConnect = pkgs.writeShellApplication {
    name = "agenda-mcp-connect";
    text = ''
      exec ${lib.getExe pkgs.socat} STDIO "UNIX-CONNECT:''${XDG_RUNTIME_DIR:?}/${mcpSocket}"
    '';
  };

  mcpConfig = pkgs.writeText "agenda-mcp.json" (
    builtins.toJSON {
      mcpServers.calendar = {
        type = "stdio";
        command = lib.getExe mcpConnect;
      };
    }
  );

  agendaJobs = {
    agenda-refresh = {
      serviceDescription = "Refresh today's agenda and send upcoming event reminders";
      timerDescription = "Refresh today's agenda every three minutes";
      subcommand = "update";
      timer = {
        OnActiveSec = "45s";
        OnUnitActiveSec = "3m";
        AccuracySec = "30s";
      };
    };
    agenda-remind = {
      serviceDescription = "Send event reminders and daytime todo reviews";
      timerDescription = "Check upcoming events and todo review slots every minute";
      subcommand = "remind";
      timer = {
        OnCalendar = "minutely";
        AccuracySec = "5s";
      };
    };
    agenda-day = {
      serviceDescription = "Show today's agenda once each morning";
      timerDescription = "Show today's agenda after login and each morning";
      subcommand = "day";
      timer = {
        OnActiveSec = "2m";
        OnCalendar = "*-*-* 08:30:00";
        Persistent = true;
      };
    };
  };

  mkAgendaService = _: job: {
    Unit = {
      Description = job.serviceDescription;
      After = [ config.wayland.systemd.target ];
      PartOf = [ config.wayland.systemd.target ];
    };
    Service = lib.mkMerge [
      hardening.user
      agendaSandbox
      {
        Type = "oneshot";
        ExecStart = "${lib.getExe agenda} ${job.subcommand}";
      }
    ];
  };

  mkAgendaTimer = name: job: {
    Unit = {
      Description = job.timerDescription;
      After = [ config.wayland.systemd.target ];
      PartOf = [ config.wayland.systemd.target ];
    };
    Timer = job.timer // {
      Unit = "${name}.service";
    };
    Install.WantedBy = [ config.wayland.systemd.target ];
  };
in
{
  sops.secrets.google_calendar_oauth_client = { };

  home.packages = [ agenda ];

  custom.keys.commands = {
    agendaShow = "${lib.getExe agenda} show";
    agendaDone = "${lib.getExe agenda} done";
  };

  custom.claudeCode.planner.mcpConfigs = lib.mkIf planner [ "${mcpConfig}" ];

  custom.sessionBusProxy = {
    agenda = {
      services = builtins.attrNames agendaJobs;
      talk = [ "org.freedesktop.Notifications" ];
    };

    agenda-mcp = lib.mkIf planner {
      services = [ "agenda-mcp@" ];
      call = [
        "org.freedesktop.systemd1=org.freedesktop.systemd1.Manager.StartUnit@/org/freedesktop/systemd1"
      ];
    };
  };

  systemd.user = {
    tmpfiles.rules = [ "d %h/.local/share/gcalcli 0700 - - -" ];

    sockets.agenda-mcp = lib.mkIf planner {
      Unit.Description = "Google Calendar MCP socket for Claude Code";
      Socket = {
        ListenStream = "%t/${mcpSocket}";
        Accept = true;
        SocketMode = "0600";
        DirectoryMode = "0700";
        MaxConnections = 32;
      };
      Install.WantedBy = [ "sockets.target" ];
    };

    services = lib.mapAttrs mkAgendaService agendaJobs // {
      "agenda-mcp@" = lib.mkIf planner {
        Unit.Description = "Google Calendar MCP server for one Claude Code session";
        Service = lib.mkMerge [
          hardening.user
          {
            ExecStart = lib.getExe mcpServer;
            StandardInput = "socket";
            StandardOutput = "socket";
            StandardError = "journal";
            BindReadOnlyPaths = [ "-%h/.local/share/gcalcli" ];
            InaccessiblePaths = [ "/run/dbus" ];
            RestrictAddressFamilies = network;
          }
        ];
      };
    };

    timers = lib.mapAttrs mkAgendaTimer agendaJobs;
  };
}
