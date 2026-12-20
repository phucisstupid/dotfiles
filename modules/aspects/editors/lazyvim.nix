{ den, ... }:
{
  den.aspects.editor.default.lazyvim = {
    includes = [ den.aspects.editor.lazyvim ];
    homeManager.programs.neovim.defaultEditor = true;
  };

  den.aspects.editor.lazyvim.homeManager =
    {
      lib,
      options,
      pkgs,
      ...
    }:
    {
      config = {
        programs.neovim = {
          enable = true;
          viAlias = true;
          extraPackages = with pkgs; [
            # LSP servers
            lua-language-server
            marksman
            nil
            pyright
            ruff

            # Formatters and linters
            markdown-toc
            markdownlint-cli2
            prettier
            nixfmt
            shfmt
            statix
            stylua

            # Treesitter parser CLI (otherwise installed via Mason)
            tree-sitter
          ];
        };

        xdg.configFile = {
          "nvim/init.lua".text = ''
            -- Keep mutable LazyVim state out of the Nix-managed config directory.
            vim.g.lazyvim_json = vim.fn.stdpath("data") .. "/lazyvim.json"

            local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
            if not (vim.uv or vim.loop).fs_stat(lazypath) then
              local lazyrepo = "https://github.com/folke/lazy.nvim.git"
              local out = vim.fn.system({
                "git",
                "clone",
                "--filter=blob:none",
                "--branch=stable",
                lazyrepo,
                lazypath,
              })
              if vim.v.shell_error ~= 0 then
                vim.api.nvim_echo({
                  { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
                  { out, "WarningMsg" },
                  { "\nPress any key to exit..." },
                }, true, {})
                vim.fn.getchar()
                os.exit(1)
              end
            end
            vim.opt.rtp:prepend(lazypath)

            require("config.lazy")
          '';

          "nvim/lua/config/lazy.lua".text = ''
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
                colorscheme = { "catppuccin", "tokyonight", "habamax" },
              },
              checker = {
                enabled = true,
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

          "nvim/lua/plugins/colorscheme.lua".text = ''
            return {
              "LazyVim/LazyVim",
              opts = {
                colorscheme = "catppuccin-nvim",
              },
            }
          '';

          "nvim/lua/plugins/mason.lua".text = ''
            return {
              { "mason-org/mason.nvim", enabled = false },
              { "mason-org/mason-lspconfig.nvim", enabled = false },
            }
          '';
        };
      }
      // lib.optionalAttrs (options ? catppuccin.nvim.enable) {
        catppuccin.nvim.enable = false;
      };
    };
}
