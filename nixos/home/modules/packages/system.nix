{ pkgs, ... }:
{
  home.packages = [
    pkgs.parted
    pkgs.tparted
    pkgs.jemalloc
    pkgs.lm_sensors
  ];
}
