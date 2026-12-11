{ pkgs, ... }:
{
  home.packages = [
    pkgs.nurl
    pkgs.nix-init
    pkgs.nix-update
  ];
}
