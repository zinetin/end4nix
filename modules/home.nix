# End-4 illogical-impulse: Home Manager side (QuickShell, dotfiles, settings)
self:
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.end4;
  inherit (lib) mkEnableOption mkOption mkIf mkMerge types concatMapStrings concatStrings mapAttrsToList;
  system = pkgs.stdenv.hostPlatform.system;
  git = "${pkgs.git}/bin/git";
  jq = "${pkgs.jq}/bin/jq";

  # Where the dotfiles are read from: the pinned store copy, or your editable clone
  src = if cfg.declarative then "${cfg.dotsSrc}" else cfg.dotsDir;

  # Everything end4 puts in your home: path inside the dotfiles -> path under $HOME
  entries =
    map (name: { from = "dots/.config/${name}"; to = ".config/${name}"; }) cfg.configs
    ++ [ { from = "dots/.local/share/konsole"; to = ".local/share/konsole"; } ]
    ++ lib.optional (cfg.fish == "link") { from = "dots/.config/fish"; to = ".config/fish"; };

  # Files apps rewrite at runtime; never linked, only copied
  copiedFiles =
    map (f: { from = "dots/.config/${f}"; to = ".config/${f}"; })
      [ "kdeglobals" "dolphinrc" "konsolerc" "darklyrc" ]
    ++ [ { from = "dots/.local/share/icons/illogical-impulse.svg"; to = ".local/share/icons/illogical-impulse.svg"; } ];

  settingsPath = ".config/illogical-impulse/config.json";
  settingsFile = pkgs.writeText "end4-config.json" (builtins.toJSON cfg.settings);

  extraFile = path: v: if builtins.isPath v then v else pkgs.writeText (baseNameOf path) v;

  bool = b: if b then "1" else "0";

  # Shell helpers shared by both activation steps.
  # The manifest lists what end4 put in your home that isn't a Home Manager link,
  # so it knows what it may replace and what to clean up when you stop declaring it.
  helpers = ''
    end4Dots=${lib.escapeShellArg cfg.dotsDir}
    end4Src=${if cfg.declarative then lib.escapeShellArg "${cfg.dotsSrc}" else "/end4-no-store-source"}
    end4Declarative=${bool cfg.declarative}
    end4Force=${bool cfg.force}
    end4StateDir="''${XDG_STATE_HOME:-$HOME/.local/state}/end4-nix"
    end4Manifest="$end4StateDir/managed"
    end4NewManifest="$end4StateDir/managed.new"

    # Did end4 create this path?
    end4Owned() {
      if [ -L "$1" ]; then
        case "$(readlink -f -- "$1")" in "$end4Dots"/*|"$end4Src"/*) return 0 ;; esac
      fi
      grep -qxF -- "$1" "$end4Manifest" 2>/dev/null
    }

    end4Record() {
      if [[ ! -v DRY_RUN ]]; then echo "$1" >> "$end4NewManifest"; fi
    }

    # Move something that isn't end4's out of the way. The first original is kept.
    end4Backup() {
      if [ -e "$1.end4-bak" ] || [ -L "$1.end4-bak" ]; then
        run rm -rf -- "$1"
      else
        noteEcho "end4: moving $1 to $1.end4-bak"
        run mv -- "$1" "$1.end4-bak"
      fi
    }

    # Decide whether end4's copy goes in at this path.
    # Returns 0 when the path is clear to install, 1 to keep what is there.
    # required=1 stops the switch when the path is someone else's and force is off.
    end4Place() {
      local p="$1" required="$2"
      if [ ! -e "$p" ] && [ ! -L "$p" ]; then return 0; fi
      if end4Owned "$p"; then
        if [ "$end4Declarative" = 1 ]; then run rm -rf -- "$p"; return 0; fi
        end4Record "$p"; return 1
      fi
      if [ "$end4Force" = 1 ]; then end4Backup "$p"; return 0; fi
      if [ "$required" = 1 ]; then
        errorEcho "end4: $p already exists and wasn't made by end4."
        errorEcho "end4: move it away, or set programs.end4.force = true to replace it (the original is kept as $p.end4-bak)."
        exit 1
      fi
      if [ "$end4Declarative" = 1 ]; then
        warnEcho "end4: leaving your $p alone (programs.end4.force = true replaces it)"
      fi
      return 1
    }

    # Copy from the dotfiles, writable, so apps can still change it until the next switch
    end4Install() {
      run mkdir -p "$(dirname -- "$2")"
      run cp -r -- "$1" "$2"
      run chmod -R u+w -- "$2"
      end4Record "$2"
    }
  '';

  # Runs before Home Manager checks its links: clears the way for them
  preLink = helpers + ''
    run mkdir -p "$end4StateDir"
    if [[ ! -v DRY_RUN ]]; then : > "$end4NewManifest"; fi
  '' + lib.optionalString (!cfg.declarative) (concatMapStrings (e: ''
    end4Path="$HOME/${e.to}"
    if [ -e "$end4Path" ] && [ ! -L "$end4Path" ]; then
      if end4Owned "$end4Path"; then
        run rm -rf -- "$end4Path"     # a copy from declarative mode
      elif [ "$end4Force" = 1 ]; then
        end4Backup "$end4Path"
      fi                              # otherwise Home Manager reports the clash
    fi
  '') entries);

  cloneDots = ''
    if [ ! -d "$end4Dots" ]; then
      run ${git} clone --recurse-submodules ${lib.escapeShellArg cfg.dotsRepo} "$end4Dots"
      run ${git} -C "$end4Dots" checkout --detach ${cfg.dotsRev}
      run ${git} -C "$end4Dots" submodule update --init --recursive
    elif [ "$(${git} -C "$end4Dots" rev-parse HEAD)" != "${cfg.dotsRev}" ]; then
      if run ${git} -C "$end4Dots" fetch --recurse-submodules=on-demand origin \
         && run ${git} -C "$end4Dots" checkout --detach ${cfg.dotsRev} \
         && run ${git} -C "$end4Dots" submodule update --init --recursive; then
        :
      else
        warnEcho "end4: could not move $end4Dots to ${cfg.dotsRev}; leaving it as it is"
      fi
    fi
  '';

  installEntries = concatMapStrings (e: ''
    if end4Place "$HOME/${e.to}" 1; then end4Install "$end4Src/${e.from}" "$HOME/${e.to}"; fi
  '') entries;

  installCopiedFiles = concatMapStrings (e: ''
    if end4Place "$HOME/${e.to}" 0; then end4Install "${src}/${e.from}" "$HOME/${e.to}"; fi
  '') copiedFiles;

  # Declarative: the file is exactly what you declared (or end4's defaults if nothing)
  writeSettings = ''
    run rm -f -- "$HOME/${settingsPath}"
  '' + lib.optionalString (cfg.settings != { }) ''
    run mkdir -p "$HOME/${dirOf settingsPath}"
    run install -m 644 ${settingsFile} "$HOME/${settingsPath}"
  '';

  # Mutable: your declared keys win, everything else you changed in the shell stays
  mergeSettings = lib.optionalString (cfg.settings != { }) ''
    end4File="$HOME/${settingsPath}"
    run mkdir -p "$(dirname -- "$end4File")"
    if [ -s "$end4File" ]; then
      if [[ ! -v DRY_RUN ]]; then
        if ${jq} -s '.[0] * .[1]' "$end4File" ${settingsFile} > "$end4File.end4-tmp"; then
          mv -- "$end4File.end4-tmp" "$end4File"
        else
          rm -f -- "$end4File.end4-tmp"
          warnEcho "end4: $end4File isn't valid JSON; replacing it with the declared settings"
          install -m 644 ${settingsFile} "$end4File"
        fi
      fi
    else
      run install -m 644 ${settingsFile} "$end4File"
    fi
  '';

  writeExtraFiles = concatStrings (mapAttrsToList (path: v: ''
    run rm -rf -- "$HOME/.config/${path}"
    end4Install ${extraFile path v} "$HOME/.config/${path}"
  '') cfg.extraConfigFiles);

  # Remove copies end4 made earlier that are no longer declared, then save the manifest
  finish = ''
    if [[ ! -v DRY_RUN ]]; then
      if [ -f "$end4Manifest" ]; then
        while IFS= read -r end4Path; do
          [ -n "$end4Path" ] || continue
          grep -qxF -- "$end4Path" "$end4NewManifest" && continue
          # only real paths, never something reached through a link
          [ "$(readlink -f -- "$end4Path")" = "$end4Path" ] || continue
          if [ -e "$end4Path" ]; then
            noteEcho "end4: removing $end4Path (no longer declared)"
            rm -rf -- "$end4Path"
          fi
        done < "$end4Manifest"
      fi
      mv -- "$end4NewManifest" "$end4Manifest"
    fi
  '';

  main = helpers + (if cfg.declarative
    then installEntries + installCopiedFiles + writeSettings + writeExtraFiles
    else cloneDots + installCopiedFiles + mergeSettings) + finish;
in
{
  options.programs.end4 = {
    enable = mkEnableOption "End-4's illogical-impulse dotfiles";

    declarative = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Only what your Nix config declares survives a switch (and a reboot).
        End-4's files are copied from the pinned dotfiles in the Nix store on every
        activation, and config.json is rewritten from `settings`. Apps and the shell
        can still change them while you're logged in, but those changes are reset.
        When false, end4 uses an editable git clone in `dotsDir` that is linked into
        your home, and your changes there persist.
      '';
    };

    force = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Replace existing files and folders end4 needs that it didn't create, such as
        a ~/.config/hypr from another setup or kdeglobals from Plasma. The first
        original of each is kept next to it as <name>.end4-bak.
        When false, a clash stops the switch (for config folders) or keeps your file
        (for kdeglobals, dolphinrc, konsolerc, darklyrc).
      '';
    };

    settings = mkOption {
      type = (pkgs.formats.json { }).type;
      default = { };
      example = lib.literalExpression ''
        {
          bar.vertical = true;
          time.format = "hh:mm";
        }
        # or start from your current file:
        # lib.importJSON ./end4-config.json
      '';
      description = ''
        End-4's shell settings (~/.config/illogical-impulse/config.json). Keys you
        leave out get end4's defaults. With `declarative`, the file is replaced by
        these on every switch; without it, these keys are merged over the file and
        win over what you changed in the shell.
      '';
    };

    extraConfigFiles = mkOption {
      type = types.attrsOf (types.either types.lines types.path);
      default = { };
      example = lib.literalExpression ''
        {
          "hypr/custom/keybinds.lua" = ./hypr/keybinds.lua;
          "hypr/custom/execs.lua" = '''
            -- your Lua here
          ''';
        }
      '';
      description = ''
        Files under ~/.config written over End-4's after it is installed, as text or a
        path. Needs `declarative`; without it, edit the clone in `dotsDir` instead.
      '';
    };

    package = mkOption {
      type = types.package;
      default = self.packages.${system}.quickshell;
      defaultText = lib.literalExpression "end4.packages.\${system}.quickshell";
      description = "QuickShell build with the QML modules End-4 needs.";
    };

    pythonPackage = mkOption {
      type = types.package;
      default = self.packages.${system}.python;
      defaultText = lib.literalExpression "end4.packages.\${system}.python";
      description = "Python environment End-4's scripts run in.";
    };

    dotsSrc = mkOption {
      type = types.path;
      default = self.inputs.dots-hyprland;
      defaultText = lib.literalExpression "end4.inputs.dots-hyprland";
      description = "Pinned dotfiles used by `declarative`.";
    };

    dotsRepo = mkOption {
      type = types.str;
      default = "https://github.com/end-4/dots-hyprland.git";
      description = "Git repository cloned when `declarative` is off.";
    };

    dotsRev = mkOption {
      type = types.str;
      default = self.inputs.dots-hyprland.rev;
      defaultText = lib.literalExpression "end4.inputs.dots-hyprland.rev";
      description = "Commit the clone is kept on when `declarative` is off. Changing it checks the new commit out on the next switch, unless you have local changes that conflict.";
    };

    dotsDir = mkOption {
      type = types.str;
      default = "${config.home.homeDirectory}/.local/share/end4-dots";
      defaultText = lib.literalExpression ''"''${config.home.homeDirectory}/.local/share/end4-dots"'';
      description = "Where the editable clone lives when `declarative` is off.";
    };

    configs = mkOption {
      type = types.listOf types.str;
      default = [
        "hypr" "quickshell" "foot" "fuzzel" "kitty" "matugen" "mpv" "wlogout"
        "Kvantum" "fontconfig" "kde-material-you-colors" "xdg-desktop-portal" "starship.toml"
      ];
      description = "Entries of the dotfiles' .config installed into ~/.config. Fish is handled by `fish`.";
    };

    fish = mkOption {
      type = types.enum [ "link" "source" "none" ];
      default = if config.programs.fish.enable then "source" else "link";
      defaultText = lib.literalExpression ''if config.programs.fish.enable then "source" else "link"'';
      description = ''
        How End-4's fish config is used. "link" installs the whole ~/.config/fish folder,
        "source" loads End-4's config.fish from a fish config Home Manager manages,
        "none" leaves fish alone.
      '';
    };
  };

  config = mkIf cfg.enable (mkMerge [
    {
      assertions = [{
        assertion = cfg.extraConfigFiles == { } || cfg.declarative;
        message = "programs.end4.extraConfigFiles needs programs.end4.declarative = true.";
      }];

      home.packages = [ cfg.package cfg.pythonPackage ];

      # End-4 ships its own fontconfig folder
      fonts.fontconfig.enable = false;

      # End-4's scripts source this "venv" before running Python
      home.file.".local/state/quickshell/.venv/bin/activate".text = ''
        export VIRTUAL_ENV="${cfg.pythonPackage}"
        export PATH="${cfg.pythonPackage}/bin:$PATH"
        deactivate() { :; }
      '';

      home.activation.end4PreLink = lib.hm.dag.entryBefore [ "checkLinkTargets" ] preLink;
      home.activation.end4 = lib.hm.dag.entryAfter [ "linkGeneration" ] main;

      # What End-4's installer sets with gsettings
      dconf.settings."org/gnome/desktop/interface" = {
        font-name = "Google Sans Flex Medium 11 @opsz=11,wght=500";
        color-scheme = "prefer-dark";
      };
    }

    # Editable mode: link the clone's folders into your home
    (mkIf (!cfg.declarative) {
      home.file = lib.listToAttrs (map (e: {
        name = e.to;
        value.source = config.lib.file.mkOutOfStoreSymlink "${cfg.dotsDir}/${e.from}";
      }) entries);
    })

    (mkIf (cfg.fish == "source") {
      programs.fish.interactiveShellInit = ''
        if test -f "${src}/dots/.config/fish/config.fish"
          source "${src}/dots/.config/fish/config.fish"
        end
      '';
    })
  ]);
}
