{ den, ... }:
{
  den.aspects.editor.default.lazyvim = {
    includes = [ den.aspects.editor.lazyvim ];
    homeManager.programs.neovim.defaultEditor = true;
  };

  den.aspects.editor.lazyvim.homeManager =
    {
      config,
      lib,
      options,
      pkgs,
      ...
    }:
    let
      themed = config.catppuccin.enable or false;
      flavor = config.catppuccin.flavor or "mocha";
      installColorschemes = lib.concatMapStringsSep ", " (c: ''"${c}"'') (
        lib.optional themed "catppuccin"
        ++ [
          "tokyonight"
          "habamax"
        ]
      );
    in
    {
      config = {
        programs.neovim = {
          enable = true;
          viAlias = true;
          extraPackages = with pkgs; [
            curl
            fd
            git
            nodejs
            ripgrep
          ];
        };

        xdg.configFile = {
          "nvim/init.lua".text = ''
            -- Keep mutable LazyVim state out of the Nix-managed config directory.
            vim.g.lazyvim_json = vim.fn.stdpath("data") .. "/lazyvim.json"

            -- Load lazy.nvim from the Nix store (pinned via flake.lock) rather than
            -- cloning an unpinned upstream branch at runtime.
            vim.opt.rtp:prepend("${pkgs.vimPlugins.lazy-nvim}")

            require("config.lazy")
          '';

          "nvim/lua/config/lazy.lua".text = ''
            -- LazyVim plugins remain mutably managed in stdpath("data")/lazy and pinned
            -- in stdpath("data")/lazy-lock.json. Background update checks are disabled;
            -- run :Lazy update explicitly when you want to bump plugin revisions.
            require("lazy").setup({
              spec = {
                { "LazyVim/LazyVim", import = "lazyvim.plugins" },
                { import = "lazyvim.plugins.extras.ai.copilot" },
                { import = "lazyvim.plugins.extras.coding.yanky" },
                { import = "lazyvim.plugins.extras.lang.nix" },
                { import = "lazyvim.plugins.extras.lang.python" },
                { import = "lazyvim.plugins.extras.lang.markdown" },
                { import = "lazyvim.plugins.extras.util.mini-hipatterns" },
                { import = "plugins" },
              },
              defaults = {
                lazy = false,
                version = false,
              },
              lockfile = vim.fn.stdpath("data") .. "/lazy-lock.json",
              install = {
                colorscheme = { ${installColorschemes} },
              },
              checker = {
                enabled = false,
                notify = false,
              },
              performance = {
                rtp = {
                  disabled_plugins = {
                    "gzip",
                    "tarPlugin",
                    "tohtml",
                    "tutor",
                    "zipPlugin",
                  },
                },
              },
            })
          '';
        }
        // lib.optionalAttrs themed {
          "nvim/lua/plugins/colorscheme.lua".text = ''
            return {
              {
                "catppuccin/nvim",
                name = "catppuccin",
                opts = {
                  flavour = "${flavor}",
                },
              },
              {
                "LazyVim/LazyVim",
                opts = {
                  colorscheme = "catppuccin-nvim",
                },
              },
            }
          '';
        };
      }
      // lib.optionalAttrs (options ? catppuccin.nvim.enable) {
        catppuccin.nvim.enable = false;
      };
    };
}
