{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.custom.work = {
    enable = lib.mkEnableOption "work-only programs, services and credentials";

    networkStateDir = lib.mkOption {
      type = lib.types.str;
      default = "work-net";
      description = "Directory under $XDG_RUNTIME_DIR where work-net-status publishes status.json.";
    };

    workspaceDir = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Directory name under $HOME holding work projects.";
    };
  };

  config = lib.mkIf config.custom.work.enable {
    home.activation.workCredentialPermissions = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      for directory in "$HOME/.aws" "$HOME/.kube"; do
        if [ -d "$directory" ] && [ ! -L "$directory" ]; then
          run ${lib.getExe' pkgs.findutils "find"} "$directory" -type d -exec ${lib.getExe' pkgs.coreutils "chmod"} 700 {} +
          run ${lib.getExe' pkgs.findutils "find"} "$directory" -type f -exec ${lib.getExe' pkgs.coreutils "chmod"} go-rwx {} +
          run ${lib.getExe' pkgs.findutils "find"} "$directory" -maxdepth 1 -type f \
            '(' -name 'config*' -o -name 'credentials*' ')' -exec ${lib.getExe' pkgs.coreutils "chmod"} 600 {} +
        fi
      done
    '';
  };
}
