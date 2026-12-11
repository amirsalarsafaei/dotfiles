{ config, lib, ... }:
{
  sops = {
    defaultSopsFile = ../../secrets/secrets.yaml;
    age.keyFile = "/var/lib/sops-nix/keys.txt";

    secrets = {
      ntfy_token = lib.mkIf (config.custom.ntfy.enable or false) { };
      ssh_config = lib.mkIf (config.programs.ssh.enable && config.custom.personal.enable) {
        path = "${config.home.homeDirectory}/.ssh/config.d/sops";
      };
    };
  };
}
