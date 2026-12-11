{
  config,
  lib,
  ...
}:
let
  cfg = config.custom.neovim;
  claudeEnabled = cfg.features.ai && (config.custom.claudeCode.enable or false);
  helpers = import ./lib.nix { inherit lib config; };
  inherit (helpers) mkKeymap normalKeymap;
in
{
  config = lib.mkIf cfg.enable {
    programs.nixvim = {
      keymaps = [
        (normalKeymap "<leader>R" { __raw = ''function() require("spectre").toggle() end''; } {
          desc = "Toggle Spectre";
        })
        (normalKeymap "<leader>Rw" {
          __raw = ''function() require("spectre").open_visual({ select_word = true }) end'';
        } { desc = "Search current word"; })
        (mkKeymap "v" "<leader>Rw" {
          __raw = ''function() require("spectre").open_visual() end'';
        } { desc = "Search current word"; })
        (normalKeymap "<leader>Rf" {
          __raw = ''function() require("spectre").open_file_search({ select_word = true }) end'';
        } { desc = "Search on current file"; })

        (normalKeymap "<leader>bd" {
          __raw = ''function() require("mini.bufremove").delete(0, false) end'';
        } { desc = "Delete buffer"; })
        (normalKeymap "<leader>bD" {
          __raw = ''function() require("mini.bufremove").delete(0, true) end'';
        } { desc = "Delete buffer (force)"; })

        (normalKeymap "<leader>?" {
          __raw = ''function() require("which-key").show({ global = false }) end'';
        } { desc = "Buffer keymaps"; })
      ];

      plugins = {
        web-devicons.enable = true;

        mini = {
          enable = true;
          modules = {
            bufremove = { };
            icons = { };
          };
        };

        which-key = {
          enable = true;
          settings = {
            delay = 200;
            icons = {
              mappings = true;
              keys = { };
            };
            spec =
              lib.optional claudeEnabled {
                __unkeyed-1 = "<leader>a";
                group = "AI";
              }
              ++ [
                {
                  __unkeyed-1 = "<leader>b";
                  group = "buffer";
                }
                {
                  __unkeyed-1 = "<leader>c";
                  group = "code";
                }
                {
                  __unkeyed-1 = "<leader>e";
                  group = "explorer";
                }
                {
                  __unkeyed-1 = "<leader>f";
                  group = "find/file";
                }
                {
                  __unkeyed-1 = "<leader>g";
                  group = "git";
                }
                {
                  __unkeyed-1 = "<leader>h";
                  group = "git hunks";
                }
                {
                  __unkeyed-1 = "<leader>H";
                  group = "history";
                }
              ]
              ++ lib.optional cfg.features.embedded {
                __unkeyed-1 = "<leader>p";
                group = "platformio";
                mode = "n";
              }
              ++ [
                {
                  __unkeyed-1 = "<leader>q";
                  group = "session";
                }
              ]
              ++ lib.optional cfg.features.debug {
                __unkeyed-1 = "<leader>r";
                group = "run/debug";
              }
              ++ [
                {
                  __unkeyed-1 = "<leader>R";
                  group = "search/replace";
                }
                {
                  __unkeyed-1 = "<leader>s";
                  group = "split";
                }
                {
                  __unkeyed-1 = "<leader>t";
                  group = "terminal/tabs";
                }
                {
                  __unkeyed-1 = "<leader>u";
                  group = "ui/toggle";
                }
                {
                  __unkeyed-1 = "<leader>x";
                  group = "trouble";
                }
                {
                  __unkeyed-1 = "<leader><leader>";
                  group = "swap window";
                }
                {
                  __unkeyed-1 = "[";
                  group = "prev";
                }
                {
                  __unkeyed-1 = "]";
                  group = "next";
                }
                {
                  __unkeyed-1 = "g";
                  group = "goto";
                }
              ];
          };
        };

        nvim-surround.enable = true;
        nvim-autopairs = {
          enable = true;
          settings = {
            check_ts = true;
            ts_config = {
              lua = [ "string" ];
              javascript = [ "template_string" ];
              java = false;
            };
            fast_wrap = {
              map = "<M-e>";
              chars = [
                "{"
                "["
                "("
                ''"''
                "'"
              ];
              end_key = "$";
              before_key = "h";
              after_key = "l";
              cursor_pos_before = true;
              keys = "qwertyuiopzxcvbnmasdfghjkl";
              manual_position = true;
              highlight = "Search";
              highlight_grey = "Comment";
            };
          };
        };
        guess-indent = {
          enable = true;
          settings.filetype_exclude = [
            "c"
            "cpp"
            "objc"
            "objcpp"
            "cuda"
            "netrw"
            "tutor"
          ];
        };
        spectre.enable = true;
      };

      extraConfigLua = ''
        require("mini.ai").setup({
          n_lines = 500,
          custom_textobjects = {
            o = require("mini.ai").gen_spec.treesitter({
              a = { "@block.outer", "@conditional.outer", "@loop.outer" },
              i = { "@block.inner", "@conditional.inner", "@loop.inner" },
            }),
            f = require("mini.ai").gen_spec.treesitter({ a = "@function.outer", i = "@function.inner" }),
            c = require("mini.ai").gen_spec.treesitter({ a = "@class.outer", i = "@class.inner" }),
            u = require("mini.ai").gen_spec.function_call(),
            U = require("mini.ai").gen_spec.function_call({ name_pattern = "[%w_]" }),
          },
        })
      '';
    };
  };
}
