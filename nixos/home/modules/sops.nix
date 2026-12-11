{ config, lib, ... }:
{
  options.custom.sops.sshConfig.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Decrypt SOPS-managed SSH config include.";
  };

  config.sops = {
    defaultSopsFile = ../../secrets/secrets.yaml;
    age.keyFile = "/var/lib/sops-nix/keys.txt";

    secrets = {
      ntfy_token = lib.mkIf (config.custom.ntfy.enable or false) { };
      ssh_config = lib.mkIf (config.programs.ssh.enable && config.custom.sops.sshConfig.enable) {
        path = "${config.home.homeDirectory}/.ssh/config.d/sops";
      };
    };
  };
}
