# Darwin configuration
# For available options see: https://daiderd.com/nix-darwin/manual/index.html

{ config, pkgs, ... }:
{
    system.stateVersion = 5;

    users.users.casper.home = "/Users/casper";
    system.primaryUser = "casper";
    # Settings system.defaults and power.sleep can't write: a currentHost (ByHost) preference, the default browser,
    # and sleep on battery as well as on the charger.
    system.activationScripts.postActivation.text = ''
        # Never sleep the system, on any power source (-a). The display still turns off on its own timeout.
        pmset -a sleep 0
        sudo -u ${config.system.primaryUser} defaults -currentHost write com.apple.Spotlight MenuItemHidden -int 1
        # Brave as default browser. Each change asks for confirmation in a dialog, so only run it when needed.
        # shortcut: matches com.brave.browser on any handler, not only http(s), fine unless Brave gets other file types.
        sudo -u ${config.system.primaryUser} sh -c 'plutil -extract LSHandlers xml1 -o - ${config.users.users.${config.system.primaryUser}.home}/Library/Preferences/com.apple.LaunchServices/com.apple.launchservices.secure.plist 2>/dev/null | grep -q com.brave.browser || /opt/homebrew/bin/defaultbrowser browser'
    '';
    # The second monitor on the Dell dock only shows while DisplayLink Manager runs.
    launchd.user.agents.displaylink-manager.serviceConfig = {
        ProgramArguments = [ "/usr/bin/open" "-a" "DisplayLink Manager" ];
        RunAtLoad = true;
    };
    # Enable experimental nix command and flakes.
    nix.settings.experimental-features = "nix-command flakes";
    # Create /etc/bashrc that loads the nix-darwin environment.
    programs.zsh.enable = true;
    # ~/.zshrc runs its own cached compinit, bashcompinit and p10k prompt. The /etc/zshrc defaults redo all three
    # uncached on every shell, which can stall startup for seconds when the completion files are cold.
    programs.zsh.enableGlobalCompInit = false;
    programs.zsh.enableBashCompletion = false;
    programs.zsh.promptInit = "";
    nixpkgs.hostPlatform = "aarch64-darwin";
    # Add ability to used TouchID for sudo authentication
    security.pam.services.sudo_local.touchIdAuth = true;
    # This does not install Homebrew itself
    homebrew.enable = true;

    homebrew.casks = [
        "visual-studio-code"
        "brave-browser"
        "keepassxc"
        "bitwarden"
        "obsidian"
        "google-drive"
        "tunnelblick"
        "ghostty"
        "claude" # desktop app, updates itself. Claude Code is installed by hand, not here.
        "font-fira-code-nerd-font"
        "font-noto-music"
        "karabiner-elements" # key remaps, config in home/dot_config/private_karabiner
        "orcaslicer"
        "bambu-studio"
        "granola"
        "whatsapp"
        "tradingview"
        "displaylink" # driver for the Dell D6000 dock, which sends video over USB
    ];
    homebrew.brews = [
        # wac
        "chezmoi"
        "ansible" # replaces the bootstrap pip install once chezmoi owns ~/.zshrc
        "mise"
        # shell
        "tmux"
        "fzf"
        "eza"
        "zoxide"
        "atuin"
        # tooling
        "gh"
        "just"
        "mas"
        { name = "colima"; start_service = true; } # Linux VM running the Docker engine, started at login
        "docker" # CLI only, talks to colima
        "docker-compose" # `docker compose` via the plugin link in home/dot_docker/cli-plugins
        "lima" # Linux VMs for running Linux binaries
        "yq"
        "ruff"
        "neovim"
        "poetry"
        "uv"
        "pre-commit"
        "cruft"
        "cookiecutter"
        "k9s"
        "awscli"
        "saml2aws"
        "krew"
        "zsh-autosuggestions"
        "localstack/tap/localstack-cli"
        "granted"
        "starship"
        "dive"
        "rustscan"
        "fd"
        "zellij"
        "shellcheck"
        "beads"
        "dolt"
        "argocd"
        "rtk"
        "defaultbrowser" # sets Brave as default browser in the activation script
        "rust" # cargo, to build the workmux fork (roles/packages/tasks/Darwin)
        # nvim snacks.image: SVG/PDF -> raster. The -full build (keg-only, PATH set in
        # .zshrc_darwin) has librsvg + fontconfig; plain imagemagick fails on text-heavy SVGs.
        "imagemagick-full"
        # `mmdc`: renders ```mermaid blocks for snacks.image (uses Brave via PUPPETEER_EXECUTABLE_PATH)
        "mermaid-cli"
        # system utils
        # "scroll-reverser"
    ];
    # Mac App Store apps, installed with `mas`. Needs an App Store sign-in.
    homebrew.masApps = {
        WireGuard = 1451685025;
    };
    homebrew.taps = [
        "common-fate/granted"
        "darksworm/homebrew-tap"
        "localstack/tap"
        # Each tap must also be in brew_trusted_taps (roles/wac/vars/Darwin.yml).
    ];

    # TODO: figure out how to do this all in nix, for now key remaps are handeled by Karabiner-Elements
    # NOTE: this is tested with the U.S. keyboard layout on AZERTY Macbook Pro keyboard
    
    # # For now, do it manually in the Settings (can set modifier key mappings per keyboard in settings)
    # # These settings go hand-in-hand with the Library/KeyBindings.dict!
    # # things to still do manually are:
    # # - Need to remove the default control-left/right shortcuts in mission control in Settings -> Keyboard -> Keyboard Shortcuts -> Mission Control -> Mission Control

    # # To have proper keyboard mappings that don't handicap me:
    # # 1. Swap Ctrl with Cmd keys: so that on external kb shortcuts like copy-paste work properly
    # # 2. Swap fn (glowbe) with cmd so that ctrl commands work properly on the macbook keyboard layout
    # system.keyboard.enableKeyMapping = true;
    # system.keyboard.remapCapsLockToEscape = true;
    # system.keyboard.userKeyMapping = [
    #     # How to find the key ids:
    #     # 1. Open Karabiner-EventViewer and press the key you want
    #     # 2. Get the usage hex value
    #     # 3. Bitwise OR it with 0x700000000
    #     # 4. Convert the result to decimal
    #     {
    #         HIDKeyboardModifierMappingSrc = 30064771172; # §
    #         HIDKeyboardModifierMappingDst = 30064771125; # `
    #     }
    # ];

    system.defaults = {
        finder.AppleShowAllExtensions = true;
        finder.AppleShowAllFiles = true;
        finder.ShowPathbar = true;
        finder.FXPreferredViewStyle = "clmv";
        finder.NewWindowTarget = "Other";
        finder.NewWindowTargetPath = "file://${config.users.users.${config.system.primaryUser}.home}/Downloads/";

        dock.autohide = true;
        dock.orientation = "right";
        dock.show-recents = false;
        dock.mru-spaces = false;
        dock.tilesize = 40;
        # Finder and Trash are always in the Dock, macOS doesn't allow removing them.
        dock.persistent-apps = [ "/Applications/Ghostty.app" ];
        dock.persistent-others = [];

        NSGlobalDomain."com.apple.keyboard.fnState" = true;
        NSGlobalDomain.KeyRepeat = 2; # 120, 90, 60, 30, 12, 6, 2
        NSGlobalDomain.InitialKeyRepeat = 15; # 120, 94, 68, 35, 25, 15
        WindowManager.EnableStandardClickToShowDesktop = false;
        WindowManager.StandardHideWidgets = true;
        WindowManager.StageManagerHideWidgets = true;

        # Siri off, and its icon out of the menu bar.
        CustomUserPreferences = {
            "com.apple.assistant.support"."Assistant Enabled" = false;
            # Tags section out of the Finder sidebar. Recents and Shared are in the protected
            # sidebar favorites file, so they're unticked by hand in Finder Settings.
            "com.apple.finder".ShowRecentTags = false;
            "com.apple.Siri" = {
                StatusMenuVisible = false;
                VoiceTriggerUserEnabled = false;
            };
            # Pointer acceleration off for mice (System Settings > Mouse > Advanced). The trackpad has its own settings.
            NSGlobalDomain."com.apple.mouse.linear" = true;
        };
    };
}
