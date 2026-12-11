{
  config,
  osConfig ? { },
  ...
}:
{
  services.spotifyd = {
    enable = config.custom.personal.enable;
    settings = {
      device_name = osConfig.networking.hostName or "nixos";
      device_type = "computer";
    };
  };
}
