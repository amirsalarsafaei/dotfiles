{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.custom.packages.media.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Install media capture, streaming, and ambient lighting packages.";
  };

  config.home.packages = lib.optionals config.custom.packages.media.enable [
    pkgs.yt-dlp
    pkgs.ffmpeg_7-full
    pkgs.obs-studio
    pkgs.hyperhdr
    pkgs.ledfx
  ];
}
