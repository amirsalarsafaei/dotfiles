{
  config,
  lib,
  ...
}:
let
  cfg = config.custom.atuin;
in
{
  options.custom.atuin = {
    autoSync = lib.mkOption {
      type = lib.types.bool;
      default = config.custom.personal.enable;
      description = "Enable automatic history sync with the personal Atuin server.";
    };

    syncAddress = lib.mkOption {
      type = lib.types.str;
      default = "http://atuin.raspberry.lan";
      description = "Atuin sync server URL.";
    };
  };

  config.programs.atuin = {
    enable = true;
    enableZshIntegration = true;
    flags = [ "--disable-up-arrow" ];
    settings = {
      sync_address = cfg.syncAddress;
      sync_frequency = "5m";
      auto_sync = cfg.autoSync;
      network_timeout = 3;
      search_mode = "fuzzy";
      filter_mode = "global";
      filter_mode_shell_up_key_binding = "session";
      style = "compact";
      show_preview = true;
      exit_mode = "return-original";
      keymap_mode = "emacs";
      enter_accept = true;
      history_filter = [
        "^secret "
        "^export.*KEY"
        "^export.*TOKEN"
        "^export.*PASSWORD"
        "^export.*SECRET"
      ];
    };
  };
}
