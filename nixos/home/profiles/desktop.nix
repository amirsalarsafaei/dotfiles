{
  inputs,
  lib,
  ...
}:
{
  imports = [
    inputs.spicetify-nix.homeManagerModules.default
    ../modules/power-profile.nix
    ../modules/keys
    ../modules/secrets
    ../modules/programs/terminal
    ../modules/programs/desktop
    ../modules/programs/development/workstation.nix
    ../modules/packages/desktop-all.nix
    ../modules/services
    ../modules/systemd
    ../modules/scripts
  ];

  custom.vpsBackup.enable = lib.mkDefault true;
}
