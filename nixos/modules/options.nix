{ lib, ... }:
{
  options.custom = {
    user.name = lib.mkOption {
      type = lib.types.str;
      default = "amirsalar";
      description = "Primary interactive user account for this host.";
    };

    host = {
      isLaptop = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable laptop-specific configuration.";
      };

      isWork = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable work-specific configuration.";
      };
    };

    hyprland = {
      monitors = lib.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule {
            options = {
              mode = lib.mkOption {
                type = lib.types.str;
                default = "preferred";
                description = "Monitor resolution and refresh rate.";
              };

              position = lib.mkOption {
                type = lib.types.str;
                default = "auto";
                description = "Monitor position.";
              };

              scale = lib.mkOption {
                type = lib.types.str;
                default = "auto";
                description = "Monitor scale factor.";
              };

              bitdepth = lib.mkOption {
                type = lib.types.nullOr (
                  lib.types.enum [
                    8
                    10
                  ]
                );
                default = null;
                description = "Monitor color bit depth.";
              };

              cm = lib.mkOption {
                type = lib.types.nullOr (
                  lib.types.enum [
                    "auto"
                    "srgb"
                    "dcip3"
                    "dp3"
                    "adobe"
                    "wide"
                    "hdr"
                    "edid"
                    "hdredid"
                  ]
                );
                default = null;
                description = "Monitor color management preset.";
              };
            };
          }
        );
        default = { };
        description = "Per-output Hyprland monitor rules keyed by output name or desc: matcher.";
      };

      compactOutput = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        example = "eDP-1";
        description = "Output name that gets tighter desktop chrome.";
      };

      xwaylandDpi = lib.mkOption {
        type = lib.types.nullOr lib.types.int;
        default = null;
        description = "Xft.dpi value xrdb-merged at Hyprland startup.";
      };
    };
  };
}
