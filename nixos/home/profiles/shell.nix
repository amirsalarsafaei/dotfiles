{ lib, ... }:
{
  imports = [
    ../modules/shell
    ../modules/packages/cli-core.nix
    ../modules/programs/development/git.nix
    ../modules/programs/development/ssh.nix
    ../modules/programs/development/zoxide.nix
    ../modules/programs/development/tealdeer.nix
  ];

  custom.fortunes.enable = lib.mkDefault true;
}
