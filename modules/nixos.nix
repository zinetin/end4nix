# End-4 illogical-impulse: system side (session, services, fonts, packages)
self:
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.end4;
  inherit (lib) mkEnableOption mkOption mkIf types;
in
{
  options.programs.end4 = {
    enable = mkEnableOption "End-4's illogical-impulse Hyprland desktop";

    fonts = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Install the fonts End-4's shell uses.";
      };
      package = mkOption {
        type = types.package;
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.fonts;
        defaultText = lib.literalExpression "end4.packages.\${system}.fonts";
        description = "Fonts not in nixpkgs (Google Sans Flex, Space Grotesk, Readex Pro).";
      };
    };

    users = mkOption {
      type = types.listOf types.str;
      default = lib.attrNames (config.home-manager.users or { });
      defaultText = lib.literalExpression "lib.attrNames config.home-manager.users";
      description = "Users given the groups End-4's installer adds.";
    };
  };

  config = mkIf cfg.enable {
    # Hyprland session and portals
    programs.hyprland = {
      enable = true;
      xwayland.enable = true;
    };
    xdg.portal = {
      enable = true;
      extraPortals = with pkgs; [ xdg-desktop-portal-gtk kdePackages.xdg-desktop-portal-kde ];
    };

    # Lock screen, settings store, shell, typing tool, authentication
    programs.hyprlock.enable = true;
    programs.dconf.enable = true;
    programs.fish.enable = true;
    programs.ydotool.enable = true;
    security.polkit.enable = true;
    services.gnome.gnome-keyring.enable = true;

    # Services End-4's bar and sidebars talk to
    networking.networkmanager.enable = true;
    hardware.bluetooth.enable = true;
    hardware.i2c.enable = true;
    services.upower.enable = true;
    services.geoclue2.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
      wireplumber.enable = true;
    };

    # End-4 sets QT_QPA_PLATFORMTHEME=kde
    qt = {
      enable = true;
      platformTheme = "kde";
    };

    users.users = lib.genAttrs cfg.users (_: {
      extraGroups = [ "networkmanager" "video" "input" "i2c" "ydotool" ];
    });

    fonts.packages = lib.optionals cfg.fonts.enable (with pkgs; [
      cfg.fonts.package
      rubik
      material-symbols
      nerd-fonts.jetbrains-mono
      twemoji-color-font
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-color-emoji
    ]);

    # End-4's Arch meta-packages (sdata/dist-arch), translated to nixpkgs
    environment.systemPackages = with pkgs; [
      # illogical-impulse-basic
      git wget curlFull rsync ripgrep jq yq-go bc cmake xdg-user-dirs cliphist inetutils libnotify
      # illogical-impulse-audio
      cava lxqt.pavucontrol-qt playerctl libdbusmenu-gtk3
      # illogical-impulse-backlight
      brightnessctl ddcutil
      # illogical-impulse-fonts-themes
      adw-gtk3 kdePackages.breeze kdePackages.breeze-icons darkly bibata-cursors eza foot kitty matugen starship
      # illogical-impulse-hyprland
      hyprsunset hypridle hyprpicker wl-clipboard
      # illogical-impulse-kde
      kdePackages.bluedevil kdePackages.plasma-nm kdePackages.polkit-kde-agent-1
      kdePackages.dolphin kdePackages.systemsettings kdePackages.kdialog kdePackages.kconfig
      # illogical-impulse-python (system libraries)
      gtk4 libadwaita libsoup_3 libportal-gtk4 gobject-introspection
      # illogical-impulse-screencapture
      hyprshot grim slurp swappy tesseract wf-recorder
      # illogical-impulse-toolkit
      wtype ydotool upower
      # illogical-impulse-widgets
      fuzzel glib imagemagick songrec translate-shell wlogout libqalculate
    ];
  };
}
