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
      monitorConfig = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Hyprland monitor rule as output,mode,position,scale.";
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
