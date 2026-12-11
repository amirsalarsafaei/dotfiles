{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.neovim;
  helpers = import ./lib.nix { inherit lib config; };
  inherit (helpers) mkKeymap normalKeymap;

  selectObj =
    key: query: desc:
    mkKeymap [ "x" "o" ] key {
      __raw = ''function() require("nvim-treesitter-textobjects.select").select_textobject("${query}", "textobjects") end'';
    } { inherit desc; };

  moveObj =
    key: fn: query: desc:
    mkKeymap [ "n" "x" "o" ] key {
      __raw = ''function() require("nvim-treesitter-textobjects.move").${fn}("${query}", "textobjects") end'';
    } { inherit desc; };
in
{
  config = lib.mkIf cfg.enable {
    programs.nixvim = {
      extraPlugins = [ pkgs.vimPlugins.vim-helm ];
      opts.foldlevelstart = 99;

      keymaps = [
        (selectObj "af" "@function.outer" "Select outer function")
        (selectObj "if" "@function.inner" "Select inner function")
        (selectObj "ac" "@class.outer" "Select outer class")
        (selectObj "ic" "@class.inner" "Select inner class")
        (selectObj "aa" "@parameter.outer" "Select outer argument")
        (selectObj "ia" "@parameter.inner" "Select inner argument")
        (selectObj "ai" "@conditional.outer" "Select outer conditional")
        (selectObj "ii" "@conditional.inner" "Select inner conditional")
        (selectObj "al" "@loop.outer" "Select outer loop")
        (selectObj "il" "@loop.inner" "Select inner loop")

        (moveObj "]m" "goto_next_start" "@function.outer" "Next function start")
        (moveObj "]]" "goto_next_start" "@class.outer" "Next class start")
        (moveObj "]a" "goto_next_start" "@parameter.inner" "Next argument")
        (moveObj "]M" "goto_next_end" "@function.outer" "Next function end")
        (moveObj "][" "goto_next_end" "@class.outer" "Next class end")
        (moveObj "[m" "goto_previous_start" "@function.outer" "Previous function start")
        (moveObj "[[" "goto_previous_start" "@class.outer" "Previous class start")
        (moveObj "[a" "goto_previous_start" "@parameter.inner" "Previous argument")
        (moveObj "[M" "goto_previous_end" "@function.outer" "Previous function end")
        (moveObj "[]" "goto_previous_end" "@class.outer" "Previous class end")

        (normalKeymap "<leader>sa" {
          __raw = ''function() require("nvim-treesitter-textobjects.swap").swap_next("@parameter.inner") end'';
        } { desc = "Swap with next argument"; })
        (normalKeymap "<leader>sA" {
          __raw = ''function() require("nvim-treesitter-textobjects.swap").swap_previous("@parameter.inner") end'';
        } { desc = "Swap with previous argument"; })
      ];

      plugins = {
        treesitter = {
          enable = true;
          nixvimInjections = false;
          highlight.enable = true;
          indent = {
            enable = true;
            disable.__raw = ''
              function(_, buf)
                return vim.api.nvim_buf_line_count(buf) > 10000
              end
            '';
          };
          folding.enable = true;
        };
        treesitter-context = {
          enable = true;
          settings = {
            max_lines = 3;
            multiline_threshold = 1;
            trim_scope = "inner";
          };
        };
        treesitter-textobjects.enable = true;
        ts-autotag.enable = true;
      };

      extraConfigLua = ''
        require("nvim-treesitter-textobjects").setup({
          select = {
            lookahead = true,
            selection_modes = {
              ["@parameter.outer"] = "v",
              ["@function.outer"] = "V",
              ["@class.outer"] = "V",
            },
            include_surrounding_whitespace = false,
          },
          move = {
            set_jumps = true,
          },
        })
      '';
    };
  };
}
