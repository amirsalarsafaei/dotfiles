{ lib, pkgs }:
let
  hardening = import ../../../../../lib/systemd.nix { inherit lib; };
in
{
  mkGateway =
    {
      name,
      description,
      port,
      stateDirName,
      stateHome,
      settings,
      ipGuard ? null,
      extraServiceConfig ? { },
    }:
    let
      stateDir = "${stateHome}/${stateDirName}";
      authDir = "${stateDir}/auth";
      configPath = "${stateDir}/config.yaml";
      url = "http://127.0.0.1:${toString port}";
      proxyBin = lib.getExe pkgs.cliproxyapi;

      settingsFile = pkgs.writeText "${name}-proxy.json" (builtins.toJSON settings);

      prepare = pkgs.writeShellApplication {
        name = "${name}-prepare";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.jq
          pkgs.util-linux
        ];
        text = ''
          umask 077
          install -d -m 700 ${lib.escapeShellArg stateDir} ${lib.escapeShellArg authDir}
          cd ${lib.escapeShellArg stateDir}
          exec 9>config.lock
          flock -x 9
          tmp=$(mktemp .config.XXXXXXXX)
          trap 'rm -f "$tmp"' EXIT
          if [[ ! -s client-key ]]; then
            uuidgen --random > "$tmp"
            mv -fT "$tmp" client-key
            tmp=$(mktemp .config.XXXXXXXX)
          fi
          jq --rawfile key client-key '.access."api-keys" = [($key | rtrimstr("\n"))]' ${settingsFile} > "$tmp"
          mv -fT "$tmp" config.yaml
        '';
      };

      start = pkgs.writeShellApplication {
        name = "${name}-start";
        text = ''
          ${lib.optionalString (ipGuard != null) (lib.getExe ipGuard)}
          ${lib.getExe prepare}
          exec ${proxyBin} -config ${lib.escapeShellArg configPath}
        '';
      };

      service = {
        Unit.Description = description;
        Service = lib.mkMerge [
          hardening.user
          {
            Type = "exec";
            ExecStart = lib.getExe start;
            WorkingDirectory = stateDir;
            StateDirectory = stateDirName;
            StateDirectoryMode = "0700";
            BindPaths = [ stateDir ];
            RestrictAddressFamilies = [
              "AF_INET"
              "AF_INET6"
            ];
          }
          extraServiceConfig
        ];
      };
    in
    {
      inherit
        stateDir
        authDir
        configPath
        url
        proxyBin
        prepare
        start
        service
        ;
    };
}
