{
  config,
  osConfig ? { },
  lib,
  pkgs,
  themeLib,
  ...
}:
let
  quickshell = lib.getExe config.programs.quickshell.package;
  scenes = import ../../../../../lib/scenes.nix;

  scripts = import ./scripts.nix {
    inherit
      config
      osConfig
      lib
      pkgs
      quickshell
      ;
  };

  qmlGen = import ./qml-gen.nix {
    inherit
      config
      osConfig
      lib
      pkgs
      themeLib
      scenes
      scripts
      ;
  };

  hyprlock = lib.getExe config.programs.hyprlock.package;

  lockScreen = pkgs.writeShellApplication {
    name = "lock-screen";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.util-linux
      pkgs.procps
    ];
    text = ''
      runtime="''${XDG_RUNTIME_DIR:?}"
      exec 9>"$runtime/lock-screen.lock"
      flock -n 9 || exit 0
      if pidof hyprlock >/dev/null; then
        exit 0
      fi

      fallback() {
        for _ in $(seq 5); do
          ${hyprlock} && return 0
          sleep 1
        done
        return 1
      }

      ready="$runtime/lock-screen.ready"
      rm -f "$ready"
      LOCK_READY="$ready" ${quickshell} -p ${qmlGen.lockConfig} &
      shell=$!

      for _ in $(seq 100); do
        [ -e "$ready" ] && break
        kill -0 "$shell" 2>/dev/null || break
        sleep 0.05
      done

      if [ ! -e "$ready" ]; then
        kill "$shell" 2>/dev/null || true
        wait "$shell" 2>/dev/null || true
        fallback
        exit 0
      fi

      status=0
      wait "$shell" || status=$?
      rm -f "$ready"
      if [ "$status" -ne 0 ]; then
        fallback
        exit 0
      fi
    '';
  };
in
{
  options.custom.desktop.scene = lib.mkOption {
    type = lib.types.enum scenes.names;
    default = "planet";
    description = "Default live wallpaper and lock-screen scene, used until a login session picks one.";
  };

  config = {
    programs.quickshell = {
      enable = true;
      configs.shell = qmlGen.shellConfig;
      activeConfig = "shell";
      systemd.enable = true;
    };

    systemd.user.services.quickshell = {
      Unit = {
        PartOf = [ config.programs.quickshell.systemd.target ];
        ConditionEnvironment = "WAYLAND_DISPLAY";
        X-Restart-Triggers = [ "${qmlGen.shellConfig}" ];
      };
      Service.RestartSec = 2;
    };

    custom.claudeCode.agentStatus.enable = true;

    custom.keys.commands = {
      barToggle = "${quickshell} -c shell ipc call bar toggle";
      barShow = "${quickshell} -c shell ipc call bar show";
      barHide = "${quickshell} -c shell ipc call bar hide";
      perfCycle = "${quickshell} -c shell ipc call perf cycle";
      lyricsToggle = "${quickshell} -c shell ipc call lyrics toggle";
      sidebarToggle = "${quickshell} -c shell ipc call sidebar toggle";
      widgetsToggle = "${quickshell} -c shell ipc call widgets toggle";
      agentsPick = lib.getExe scripts.agentsPick;
      lockScreen = lib.getExe lockScreen;
    };
  };
}
