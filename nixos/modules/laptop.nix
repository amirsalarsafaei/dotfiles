{ lib, config, ... }:
lib.mkIf config.custom.host.isLaptop {
  services.logind.settings = {
    Login.HandleLidSwitch = "suspend";
    Login.HandleLidSwitchExternalPower = "ignore";
  };
}
