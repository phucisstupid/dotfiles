{ den, inputs, ... }:
let
  tools = import ./_tools.nix;
in
{
  den.aspects.editor.default.lazyvim = {
    includes = [ den.aspects.editor.lazyvim ];
    homeManager.programs.neovim.defaultEditor = true;
  };

  den.aspects.editor.lazyvim = {
    flake-file.inputs.lazyvim-nix = {
      url = "github:pfassina/lazyvim-nix";
      inputs = {
        flake-utils.follows = "flake-utils";
        nixpkgs.follows = "nixpkgs";
      };
    };

    includes = [ (den.batteries.unfree [ "copilot-language-server" ]) ];

    homeManager =
      {
        config,
        lib,
        options,
        pkgs,
        ...
      }:
      let
        inherit (inputs.lazyvim-nix.lib) lazyConfig;
        hasCatppuccinOption = options ? catppuccin;
        hasCatppuccin = hasCatppuccinOption && config.catppuccin.enable;
      in
      {
        imports = [ inputs.lazyvim-nix.homeManagerModules.default ];

        config = lib.mkMerge [
          {
            programs = {
              neovim = {
                viAlias = true;
                vimAlias = true;
                vimdiffAlias = true;
              };

              lazyvim = {
                enable = true;
                pluginSource = "nixpkgs";

                extraPackages =
                  tools.common pkgs
                  ++ (with pkgs; [
                    deadnix
                    lua-language-server
                    markdown-toc
                    markdownlint-cli2
                    prettier
                    statix
                    stylua
                  ]);

                treesitterParsers = with pkgs.vimPlugins.nvim-treesitter-parsers; [
                  fish
                  hyprlang
                ];

                config.options = ''
                  vim.g.lazyvim_python_lsp = "ty"
                '';

                extras = {
                  ai.copilot.enable = true;
                  coding = {
                    mini-surround.enable = true;
                    yanky.enable = true;
                  };
                  lang = {
                    git.enable = true;
                    json.enable = true;
                    markdown.enable = true;
                    nix = {
                      enable = true;
                      config = lazyConfig [
                        {
                          plugin = "neovim/nvim-lspconfig";
                          opts.servers = {
                            nil_ls.enabled = false;
                            nixd.settings.nixd.formatting.command = [ "nixfmt" ];
                          };
                        }
                        {
                          plugin = "mfussenegger/nvim-lint";
                          optional = true;
                          opts.linters_by_ft.nix = [
                            "statix"
                            "deadnix"
                          ];
                        }
                      ];
                    };
                    python.enable = true;
                    toml.enable = true;
                    yaml.enable = true;
                  };
                  util = {
                    dot.enable = true;
                    mini-hipatterns.enable = true;
                  };
                };

                plugins = {
                  colorscheme = lib.mkIf hasCatppuccin (lazyConfig [
                    {
                      plugin = "catppuccin/nvim";
                      opts.flavour = config.catppuccin.flavor;
                    }
                    {
                      plugin = "LazyVim/LazyVim";
                      opts.colorscheme = "catppuccin-${config.catppuccin.flavor}";
                    }
                  ]);

                  copilot = lazyConfig [
                    {
                      plugin = "zbirenbaum/copilot.lua";
                      dir = "${pkgs.vimPlugins.copilot-lua}";
                    }
                    {
                      plugin = "fang2hou/blink-copilot";
                      dir = "${pkgs.vimPlugins.blink-copilot}";
                      optional = true;
                    }
                  ];

                  tmux-navigator = ''
                    return {
                      "christoomey/vim-tmux-navigator",
                      dir = "${pkgs.vimPlugins.vim-tmux-navigator}",
                      cmd = {
                        "TmuxNavigateLeft",
                        "TmuxNavigateDown",
                        "TmuxNavigateUp",
                        "TmuxNavigateRight",
                        "TmuxNavigatePrevious",
                      },
                      keys = {
                        { "<c-h>", "<cmd><C-U>TmuxNavigateLeft<cr>", desc = "Navigate Left (Tmux/Window)" },
                        { "<c-j>", "<cmd><C-U>TmuxNavigateDown<cr>", desc = "Navigate Down (Tmux/Window)" },
                        { "<c-k>", "<cmd><C-U>TmuxNavigateUp<cr>", desc = "Navigate Up (Tmux/Window)" },
                        { "<c-l>", "<cmd><C-U>TmuxNavigateRight<cr>", desc = "Navigate Right (Tmux/Window)" },
                        { "<c-\\>", "<cmd><C-U>TmuxNavigatePrevious<cr>", desc = "Navigate Previous (Tmux/Window)" },
                      },
                    }
                  '';
                };
              };
            };
          }
          (lib.optionalAttrs hasCatppuccinOption {
            catppuccin.nvim.enable = false;
          })
        ];
      };
  };
}
