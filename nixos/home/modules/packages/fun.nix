{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.custom.packages.fun.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Install terminal novelty and toy packages.";
  };

  config.home.packages = lib.optionals config.custom.packages.fun.enable [
    pkgs.fortune
    pkgs.cowsay
    pkgs.ponysay
    pkgs.lolcat
    pkgs.figlet
    pkgs.toilet
    pkgs.boxes
    pkgs.cmatrix
    pkgs.sl
    pkgs.asciiquarium
    pkgs.xcowsay
    pkgs.cbonsai
    pkgs.tty-clock
    pkgs.pipes-rs
    pkgs.oneko
  ];
}
