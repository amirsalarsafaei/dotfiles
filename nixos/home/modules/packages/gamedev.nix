{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.custom.gamedev.enable = lib.mkEnableOption "Game development tools (Godot, Aseprite, Unity Hub)";

  config = lib.mkIf config.custom.gamedev.enable {
    home.packages = [
      pkgs.aseprite
      pkgs.godot
      (pkgs.unityhub.override { extraLibs = ps: [ ps.ncurses ]; })
    ];
  };
}
