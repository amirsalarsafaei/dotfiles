{ config, pkgs, ... }:
let
  client = pkgs.callPackage ../pkgs/defguard-client.nix { };
in
{
  environment.systemPackages = [ client ];
  users.groups.defguard = { };
  users.users.amirsalar.extraGroups = [ "defguard" ];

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
}
