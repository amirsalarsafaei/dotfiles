{
  lib,
  pkgs,
  hostname,
  ...
}:
{
  imports = [
    ../../modules/options.nix
  ];

  networking.hostName = lib.mkDefault hostname;
  time.timeZone = lib.mkDefault "Asia/Tehran";
  i18n.defaultLocale = lib.mkDefault "en_US.UTF-8";

  environment.systemPackages = [
    pkgs.tzdata
  ];

  programs.zsh.enable = lib.mkDefault true;

  zramSwap.enable = lib.mkDefault true;

  documentation.nixos.enable = lib.mkDefault false;

  nix = {
    settings = {
      experimental-features = lib.mkDefault [
        "nix-command"
        "flakes"
      ];
      trusted-users = lib.mkDefault [
        "root"
        "@wheel"
      ];
    };
    gc = {
      automatic = lib.mkDefault true;
      dates = lib.mkDefault "weekly";
      persistent = lib.mkDefault true;
      options = lib.mkDefault "--delete-older-than 30d";
    };
  };
}
