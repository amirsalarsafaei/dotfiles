{ lib, ... }:
{
  imports = [
    ../modules/theme/palette.nix
    ../modules/neovim
  ];

  custom.neovim.enable = lib.mkDefault true;
}
