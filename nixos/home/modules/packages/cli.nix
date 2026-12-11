{ pkgs, ... }:
{
  imports = [ ./cli-core.nix ];

  home.packages = [
    pkgs.bubblewrap
    pkgs.cockroachdb
    pkgs.coreutils-full
    pkgs.fastfetch
    pkgs.acpi
    pkgs.w3m
    pkgs.television
    pkgs.jcal
    pkgs.hyperfine
    pkgs.valgrind
  ];
}
