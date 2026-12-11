{
  config,
  osConfig ? { },
  lib,
  pkgs,
  themeLib,
  scenes,
  scripts,
}:
let
  theme = config.custom.theme.resolved;
  t = theme.colors;
  s = theme.surfaces;
  a = theme.accents;

  fingerprint = osConfig.services.fprintd.enable or false;
  compactOutput = lib.defaultTo "" (osConfig.custom.hyprland.compactOutput or null);
  powerProfiles = osConfig.services.power-profiles-daemon.enable or false;
  idleTimeouts = map (listener: listener.timeout) (
    lib.optionals config.services.hypridle.enable (config.services.hypridle.settings.listener or [ ])
  );
  idleTimeout =
    if idleTimeouts == [ ] then 300 else lib.foldl' lib.min (lib.head idleTimeouts) idleTimeouts;

  argb = alpha: color: "#${alpha}${themeLib.stripHash color}";

  pamModules = "${pkgs.linux-pam}/lib/security";

  pamDir = pkgs.runCommand "quickshell-pam" { } ''
    mkdir -p $out
    cat > $out/password <<EOF
    auth required ${pamModules}/pam_unix.so
    account required ${pamModules}/pam_unix.so
    EOF
    cat > $out/fingerprint <<EOF
    auth required ${osConfig.services.fprintd.package or pkgs.fprintd}/lib/security/pam_fprintd.so
    account required ${pamModules}/pam_unix.so
    EOF
  '';

  themeQml = pkgs.writeText "Theme.qml" ''
    pragma Singleton
    import QtQuick
    import Quickshell
    import Quickshell.Io

    Singleton {
        id: theme

        property var mood: ({
                active: false
            })

        readonly property color basePrimary: "${a.primary}"
        readonly property color baseSecondary: "${a.secondary}"

        readonly property color ink: "${s.ink}"
        readonly property color inkGlass: "${argb "f5" s.ink}"
        readonly property color raisedGlass: "${argb "ff" s.raised}"
        readonly property color hover: "${argb "59" t.base02}"
        readonly property color line: "${s.line}"
        readonly property color fg: "${t.base05}"
        readonly property color fgBright: "${t.base07}"
        readonly property color muted: "${t.base04}"
        readonly property color faint: "${t.base03}"
        readonly property color blue: "${t.base0D}"
        readonly property color cyan: "${t.base0C}"
        readonly property color yellow: "${t.base0A}"
        property color primary: mood.active ? mood.primary : basePrimary
        property color secondary: mood.active ? mood.secondary : baseSecondary

        Behavior on primary {
            ColorAnimation {
                duration: 1200
                easing.type: Easing.InOutQuad
            }
        }

        Behavior on secondary {
            ColorAnimation {
                duration: 1200
                easing.type: Easing.InOutQuad
            }
        }

        FileView {
            path: Quickshell.env("XDG_RUNTIME_DIR") + "/${config.custom.mood.stateDir}/palette.json"
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: {
                try {
                    theme.mood = JSON.parse(text());
                } catch (error) {
                    theme.mood = {
                        active: false
                    };
                }
            }
            onLoadFailed: theme.mood = {
                active: false
            }
        }

        readonly property color heat: "${a.heat}"
        readonly property color warm: "${a.warm}"
        readonly property color danger: "${t.base08}"
        readonly property color good: "${t.base0B}"
        readonly property string sans: "${theme.fonts.sans}"
        readonly property string display: "${theme.fonts.display}"
        readonly property string mono: "${theme.fonts.mono}"
        readonly property string serif: "${config.stylix.fonts.serif.name}"
        readonly property string persian: "Vazirmatn"
        readonly property int radius: 14
        readonly property int topGap: 52
        readonly property int quick: 120
        readonly property int brisk: 200
        readonly property int calm: 320
        readonly property int ambient: 1400
        readonly property var standard: [0.2, 0, 0, 1, 1, 1]
        readonly property var drift: [0.37, 0, 0.63, 1, 1, 1]
        readonly property var enter: [0.05, 0.7, 0.1, 1, 1, 1]
        readonly property var exit: [0.3, 0, 0.8, 0.15, 1, 1]
        readonly property real pressScale: 0.95

        function alpha(c: color, value: real): color {
            return Qt.rgba(c.r, c.g, c.b, value);
        }

        function fontFor(text: string, fallback: string): string {
            return /[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]/.test(text) ? persian : fallback;
        }
    }
  '';

  sysQml = pkgs.writeText "Sys.qml" ''
    pragma Singleton
    import QtQuick
    import Quickshell

    Singleton {
        readonly property string stats: "${lib.getExe scripts.stats}"
        readonly property string action: "${lib.getExe scripts.action}"
        readonly property string cava: "${lib.getExe pkgs.cava}"
        readonly property string cavaConfig: "${scripts.cavaConfig}"
        readonly property string cavaBarConfig: "${scripts.cavaBarConfig}"
        readonly property string barProbe: "${lib.getExe scripts.barProbe}"
        readonly property string hwProbe: "${lib.getExe scripts.hwProbe}"
        readonly property string systemctl: "${lib.getExe' pkgs.systemd "systemctl"}"
        readonly property string swaync: "${lib.getExe' config.services.swaync.package "swaync-client"}"
        readonly property string compactOutput: "${compactOutput}"
        readonly property bool powerProfiles: ${lib.boolToString powerProfiles}
        readonly property int idleTimeout: ${toString idleTimeout}
        readonly property string pamDir: "${pamDir}"
        readonly property bool fingerprint: ${lib.boolToString fingerprint}
        readonly property string touch: "${lib.getExe' pkgs.coreutils "touch"}"
        readonly property string hyprctl: "${lib.getExe' pkgs.hyprland "hyprctl"}"
        readonly property string lyricsDir: "${config.custom.lyrics.stateDir}"
        readonly property string agentsDir: "${config.custom.claudeCode.agentStatus.dir}"
        readonly property string agents: "${lib.getExe scripts.agents}"
        readonly property string airpodsDir: "${config.custom.airpods.stateDir}"
        readonly property string workNetDir: "${lib.optionalString config.custom.work.enable config.custom.work.networkStateDir}"
        readonly property string workDir: "${lib.optionalString config.custom.work.enable config.custom.work.workspaceDir}"
        readonly property string defguard: "${lib.getExe pkgs.local.defguard-client}"
        readonly property var defguardStatus: ["${lib.getExe' pkgs.coreutils "timeout"}", "5s", defguard, "status", "--json"]
        readonly property string uwsm: "${lib.getExe (osConfig.programs.uwsm.package or pkgs.uwsm)}"
        readonly property string terminal: "${lib.getExe config.programs.ghostty.package}"
        readonly property string xdgOpen: "${lib.getExe' pkgs.xdg-utils "xdg-open"}"
        readonly property bool work: ${lib.boolToString config.custom.work.enable}
        readonly property string user: "${config.home.username}"
        readonly property string host: "${osConfig.networking.hostName or "nixos"}"
        readonly property var scenes: ${builtins.toJSON scenes.names}
        readonly property string scene: "${config.custom.desktop.scene}"
        readonly property string prefsFile: "${scenes.prefsFile}"
    }
  '';

  shaders =
    pkgs.runCommand "quickshell-shaders"
      {
        nativeBuildInputs = [ pkgs.qt6.qtshadertools ];
      }
      ''
        mkdir -p $out
        for shader in ${./shaders}/*.frag; do
          qsb --qt6 -o "$out/$(basename "$shader").qsb" "$shader"
        done
      '';

  mkConfig =
    name: root:
    pkgs.runCommand "quickshell-${name}"
      {
        nativeBuildInputs = [ pkgs.qt6.qtdeclarative ];
      }
      ''
        mkdir -p $out/shaders $out/textures
        cp ${./qml}/*.qml $out/
        rm -f $out/shell.qml
        cp ${root} $out/shell.qml
        cp ${themeQml} $out/Theme.qml
        cp ${sysQml} $out/Sys.qml
        cp ${shaders}/*.qsb $out/shaders/
        cp ${./assets}/*.jpg ${./assets}/*.png $out/textures/

        export HOME=$TMPDIR
        lint=$TMPDIR/lint
        cp -r $out $lint
        chmod -R u+w $lint
        cd $lint
        {
          echo "module Shell"
          for file in *.qml; do
            if grep -q "^pragma Singleton" "$file"; then
              echo "singleton ''${file%.qml} 1.0 $file"
            else
              echo "''${file%.qml} 1.0 $file"
            fi
          done
        } > qmldir
        qmllint --only-explicit-categories --import error --syntax error \
          -I ${config.programs.quickshell.package}/lib/qt-6/qml \
          -I ${pkgs.qt6.qtdeclarative}/lib/qt-6/qml \
          -I "$lint" \
          "$lint"/*.qml
      '';
in
{
  shellConfig = mkConfig "shell" ./qml/shell.qml;
  lockConfig = mkConfig "lock" ./lock/shell.qml;
}
