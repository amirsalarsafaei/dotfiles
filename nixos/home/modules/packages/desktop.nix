{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.custom.packages.desktopExtras.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Install optional desktop communication, publishing, and sync apps.";
  };

  config.home.packages = [
    pkgs.vlc
    pkgs.chromium
    pkgs.tigervnc
    pkgs.remmina
    pkgs.nwg-displays
    pkgs.input-leap
    pkgs.postman
    pkgs.mattermost-desktop
    pkgs.libreoffice
  ]
  ++ lib.optionals config.custom.packages.desktopExtras.enable [
    pkgs.texstudio
    pkgs.xournalpp
    pkgs.masterpdfeditor
    pkgs.telegram-desktop
    pkgs.spotify-player
    pkgs.syncthing
  ];
}
