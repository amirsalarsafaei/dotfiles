{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.custom.packages.embedded.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Install mobile and embedded hardware flashing tools.";
  };

  config.home.packages = [
    pkgs.android-tools
  ]
  ++ lib.optionals config.custom.packages.embedded.enable [
    pkgs.libimobiledevice
    pkgs.ifuse
    pkgs.platformio-core
    pkgs.esphome
    pkgs.esptool
  ];
}
