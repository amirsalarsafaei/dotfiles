{
  config,
  lib,
  pkgs,
  ...
}:
{
  programs.ssh = {
    enable = true;

    enableDefaultConfig = false;

    includes = [ "~/.ssh/config.d/sops" ];

    settings."*" = {
      ControlMaster = "auto";
      ControlPath = "~/.ssh/sockets/%r@%h-%p";
      ControlPersist = "10m";

      ServerAliveInterval = 60;
      ServerAliveCountMax = 3;

      AddKeysToAgent = "yes";

      HashKnownHosts = "yes";
      UserKnownHostsFile = "~/.ssh/known_hosts";

      IdentitiesOnly = "yes";
    };
  };

  home.activation.sshDirectories = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${lib.getExe' pkgs.coreutils "mkdir"} -p "${config.home.homeDirectory}/.ssh/config.d" "${config.home.homeDirectory}/.ssh/sockets"
  '';
}
