{
  config,
  lib,
  ...
}:
let
  cfg = config.custom.neovim;
  helpers = import ./lib.nix { inherit lib config; };
  inherit (helpers) mkKeymap normalKeymap;
in
{
  config = lib.mkIf cfg.enable {
    programs.nixvim = {
      plugins.toggleterm = {
        enable = true;
        settings = {
          size.__raw = ''
            function(term)
              if term.direction == "horizontal" then
                return 15
              elseif term.direction == "vertical" then
                return vim.o.columns * 0.4
              end
            end
          '';
          hide_numbers = true;
          shade_terminals = true;
          shading_factor = 2;
          start_in_insert = true;
          insert_mappings = true;
          persist_size = true;
          close_on_exit = true;
          shell.__raw = "vim.o.shell";
          float_opts = {
            border = "curved";
            winblend = 0;
          };
          winbar.enabled = false;
        };
      };

      keymaps = [
        (normalKeymap "<leader>tt" "<cmd>ToggleTerm direction=horizontal<CR>" {
          desc = "Terminal horizontal";
        })
        (normalKeymap "<leader>tv" "<cmd>ToggleTerm direction=vertical size=80<CR>" {
          desc = "Terminal vertical";
        })
        (normalKeymap "<leader>tf" "<cmd>ToggleTerm direction=float<CR>" { desc = "Terminal float"; })
        (mkKeymap [ "n" "t" ] "<C-\\>" "<cmd>ToggleTerm<CR>" { desc = "Toggle terminal"; })
      ];

      extraConfigLua = ''
        vim.api.nvim_create_autocmd("TermOpen", {
          pattern = "term://*toggleterm#*",
          callback = function()
            local buf_opts = { buffer = 0 }
            vim.keymap.set("t", "<Esc><Esc>", [[<C-\><C-n>]], buf_opts)
            local splits = require("smart-splits")
            vim.keymap.set("t", "<C-h>", splits.move_cursor_left, buf_opts)
            vim.keymap.set("t", "<C-j>", splits.move_cursor_down, buf_opts)
            vim.keymap.set("t", "<C-k>", splits.move_cursor_up, buf_opts)
            vim.keymap.set("t", "<C-l>", splits.move_cursor_right, buf_opts)
          end,
        })
      '';
    };
  };
}
