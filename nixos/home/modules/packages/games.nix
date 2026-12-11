{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.custom.packages.games.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Install desktop game launchers and compatibility tools.";
  };

  config.home.packages = lib.optionals config.custom.packages.games.enable [
    pkgs.hmcl
    pkgs.heroic
    (pkgs.bottles.override { removeWarningPopup = true; })
  ];
}
