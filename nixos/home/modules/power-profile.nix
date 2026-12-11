{ lib, ... }:
let
  powerProfileLib = import ../../lib/power-profile.nix { inherit lib; };
in
{
  options.custom.powerProfile = lib.mkOption {
    type = powerProfileLib.type;
    default = "normal";
    description = "Power profile passed down from the NixOS host.";
  };
}
