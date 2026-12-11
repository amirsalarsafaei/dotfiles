{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.theme;
  resolved = cfg.resolved;

  iconTheme = {
    package = pkgs.papirus-icon-theme;
    dark = "Papirus-Dark";
    light = "Papirus-Light";
  };

  cssVariables = builtins.concatStringsSep "\n" (
    lib.mapAttrsToList (name: value: "  --${name}: ${value};") resolved.colors
  );
in
{
  imports = [
    ./theme/palette.nix
    ./theme/qt.nix
  ];

  config = {
    gtk.gtk4.theme = lib.mkForce null;

    gtk.gtk2.force = true;

    stylix = {
      enable = true;
      autoEnable = true;
      overlays.enable = false;
      image = cfg.wallpaper;
      inherit (cfg) polarity;
      base16Scheme = resolved.scheme;

      fonts = {
        sansSerif = {
          package = pkgs.inter;
          name = cfg.fonts.sans;
        };
        monospace = {
          package = pkgs.nerd-fonts.jetbrains-mono;
          name = cfg.fonts.mono;
        };
        serif = {
          package = pkgs.noto-fonts;
          name = "Noto Serif";
        };
        emoji = {
          package = pkgs.noto-fonts-color-emoji;
          name = "Noto Color Emoji";
        };
        sizes = {
          applications = 12;
          desktop = 12;
          popups = 12;
          terminal = 13;
        };
      };

      cursor = {
        package = pkgs.bibata-cursors;
        name = "Bibata-Modern-Ice";
        size = 24;
      };

      icons = iconTheme // {
        enable = true;
      };

      opacity = {
        applications = 1.0;
        desktop = 1.0;
        popups = 0.95;
        terminal = 1.0;
      };

      targets = {
        hyprland.enable = false;
        hyprlock.enable = false;
        rofi.enable = false;
        dunst.enable = false;
        swaync.enable = false;
        neovim.enable = false;
        nixvim.enable = false;
        starship.enable = false;
        tmux.enable = false;
        kde.enable = true;
      };
    };

    xdg.configFile."theme/current.json".text = builtins.toJSON resolved;
    xdg.configFile."theme/current.css".text = ''
      :root {
      ${cssVariables}
      }
    '';
  };
}
