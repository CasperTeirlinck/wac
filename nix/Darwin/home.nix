{ config, pkgs, ... }:
let
  # Need to import with absolute path (and impure flag) because this config is in gitignore.
  config-ext = import "${builtins.getEnv "PWD"}/config/config.nix";
in {
  home.username = config-ext.home.username;
  home.homeDirectory = config-ext.home.homeDirectory;

  # You should not change this value, even if you update Home Manager. If you do
  # want to update the value, then make sure to first check the Home Manager release notes.
  home.stateVersion = "23.11";

  # No packages here: all packages are Homebrew, declared in configuration.nix
  # (homebrew.brews / homebrew.casks).

  home.file = {
  };

  programs.git = {
    enable = true;
    settings = {
      user.name = config-ext.git.userName;
      user.email = config-ext.git.userEmail;
      push.autoSetupRemote = true;
      # What `gh auth login` writes, which it can't here because home-manager owns this file.
      # The empty entry clears inherited helpers, so git uses gh's refreshed token.
      credential."https://github.com".helper = [ "" "!/opt/homebrew/bin/gh auth git-credential" ];
      credential."https://gist.github.com".helper = [ "" "!/opt/homebrew/bin/gh auth git-credential" ];
    };
  };

  programs.home-manager.enable = true;
}