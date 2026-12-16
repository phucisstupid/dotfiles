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
      pkgs,
      ...
    }:
    let
      themed = config.catppuccin.enable;
      inherit (config.catppuccin) flavor;
      installColorschemes = lib.concatMapStringsSep ", " (c: ''"${c}"'') (
        lib.optional themed "catppuccin"
        ++ [
          "tokyonight"
          "habamax"
        ]
      );
    in
    {
      catppuccin.nvim.enable = false;

      programs.neovim = {
        enable = true;
        viAlias = true;
        extraPackages = with pkgs; [
          curl
          fd
          git
          nodejs
          ripgrep
          tree-sitter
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
          -- Hybrid plugin model: lazy.nvim itself is pinned via flake.lock, while
          -- LazyVim plugins remain mutably managed in stdpath("data")/lazy and pinned
          -- per machine in stdpath("data")/lazy-lock.json. Background update checks
          -- are disabled; run :Lazy update explicitly when bumping plugin revisions.
          require("lazy").setup({
            spec = {
              { "LazyVim/LazyVim", import = "lazyvim.plugins" },
              { import = "lazyvim.plugins.extras.ai.copilot" },
              { import = "lazyvim.plugins.extras.coding.yanky" },
              { import = "lazyvim.plugins.extras.lang.nix" },
              { import = "lazyvim.plugins.extras.lang.python" },
              { import = "lazyvim.plugins.extras.lang.markdown" },
              { import = "lazyvim.plugins.extras.util.mini-hipatterns" },${lib.optionalString themed ''

                { import = "plugins" },''}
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
    };
}
