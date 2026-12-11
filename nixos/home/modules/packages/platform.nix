{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.custom.packages.creative.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Install x86_64 social and 3D creative applications.";
  };

  config.home.packages =
    lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
      pkgs.insomnia
      pkgs.google-chrome
      pkgs.android-studio
    ]
    ++ lib.optionals (pkgs.stdenv.hostPlatform.isx86_64 && config.custom.packages.creative.enable) [
      pkgs.zoom-us
      pkgs.discord
      pkgs.blender
    ];
}
