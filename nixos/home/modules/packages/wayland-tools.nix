{ pkgs, ... }:
{
  home.packages = [
    pkgs.grim
    pkgs.slurp
    pkgs.hyprpicker
    pkgs.wl-clipboard
    pkgs.wtype
    pkgs.libnotify
    pkgs.pavucontrol
    pkgs.xwininfo
  ];
}
