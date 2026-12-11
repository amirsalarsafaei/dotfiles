{
  config,
  lib,
  pkgs,
  ...
}:
{
  home.packages =
    lib.optionals pkgs.stdenv.hostPlatform.isx86_64 [
      pkgs.insomnia
      pkgs.google-chrome
      pkgs.android-studio
    ]
    ++ lib.optionals (pkgs.stdenv.hostPlatform.isx86_64 && config.custom.personal.enable) [
      pkgs.zoom-us
      pkgs.discord
      pkgs.blender
    ];
}
