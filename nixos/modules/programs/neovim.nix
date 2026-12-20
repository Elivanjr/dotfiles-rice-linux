{ pkgs, ... }:

{
  programs.neovim = {
    enable = true;
    extraPackages = [
      pkgs.opencode
    ];
    plugins = with pkgs.vimPlugins; [
      codecompanion-nvim
      plenary-nvim
      base16-nvim
      neo-tree-nvim
      nvim-tree-lua
      nvim-web-devicons
      presence-nvim
      toggleterm-nvim
      transparent-nvim
      opencode-nvim
      render-markdown-nvim
    ];
  };
}
