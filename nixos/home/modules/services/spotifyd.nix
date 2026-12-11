{
  lib,
  osConfig ? { },
  ...
}:
{
  services.spotifyd = {
    enable = lib.mkDefault true;
    settings = {
      device_name = osConfig.networking.hostName or "nixos";
      device_type = "computer";
    };
  };
}
