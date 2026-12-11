{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.neovim;
  helpers = import ./lib.nix { inherit lib config; };
  inherit (helpers) normalKeymap;
in
{
  config = lib.mkIf (cfg.enable && cfg.features.embedded) {
    programs.nixvim = {
      extraPlugins = [ pkgs.local.nvim-platformio-lua ];
      plugins.hex.enable = true;

      keymaps = [
        (normalKeymap "<leader>pb" "<cmd>Piorun<CR>" { desc = "PlatformIO: Build"; })
        (normalKeymap "<leader>pu" "<cmd>Pioupload<CR>" { desc = "PlatformIO: Upload"; })
        (normalKeymap "<leader>pm" "<cmd>Piomonitor<CR>" { desc = "PlatformIO: Serial Monitor"; })
        (normalKeymap "<leader>pl" "<cmd>Piolog<CR>" { desc = "PlatformIO: Log"; })
        (normalKeymap "<leader>pd" "<cmd>Piodebug<CR>" { desc = "PlatformIO: Debug (OpenOCD)"; })
        (normalKeymap "<leader>hx" "<cmd>HexToggle<CR>" { desc = "Toggle hex view"; })
      ];

      extraConfigLua = ''
        do
          local ok, pio = pcall(require, "platformio")
          if ok and pio.setup then
            pio.setup({})
          end
        end
      '';
    };
  };
}
