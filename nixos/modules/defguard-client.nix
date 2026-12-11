{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.defguardClient;
  client = pkgs.local.defguard-client;
in
{
  options.custom.defguardClient.enable = lib.mkEnableOption "Defguard VPN client daemon";

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ client ];
    users.groups.defguard = { };
    users.users.${config.custom.user.name}.extraGroups = [ "defguard" ];

    systemd.packages = [ client ];
    systemd.services.defguard-service = {
      overrideStrategy = "asDropin";
      wantedBy = [ "multi-user.target" ];
      path = [
        pkgs.iproute2
        config.systemd.package
      ];
      serviceConfig = {
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectControlGroups = true;
        ProtectKernelModules = true;
        RestrictRealtime = true;
        LockPersonality = true;
      };
    };
  };
}
