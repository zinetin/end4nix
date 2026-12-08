# end4-nix

This repository is the result of giving Claude the .nix files in [this repo by musabase](https://github.com/musabase/end4-hyprland-nixos) and about a 20 minute conversation with Claude. Please don't expect much. I am decently familiar with nix and will hopefully (likely with the help of AI) keep this repo bug-free and up to date.

[End-4's illogical-impulse](https://github.com/end-4/dots-hyprland) Hyprland dotfiles as a NixOS module and a Home Manager module.
Based on [musabase/end4-hyprland-nixos](https://github.com/musabase/end4-hyprland-nixos).

## Use

```nix
# flake.nix
inputs.end4 = {
  url = "github:zinetin/end4-nix";
  inputs.nixpkgs.follows = "nixpkgs";
};

# NixOS
imports = [ inputs.end4.nixosModules.default ];
programs.end4.enable = true;

# Home Manager
imports = [ inputs.end4.homeModules.default ];
programs.end4.enable = true;
```

Both modules are needed: the NixOS one sets up the Hyprland session, services, fonts and packages; the Home Manager one installs QuickShell, clones the dotfiles and links them into `~/.config`.

## TODOs
- [ ] Screen lock fails - needs fixing
- [ ] Sleep fails (Might be a skill issue on my end tho) - needs fixing
- [ ] Colours in kitty are broken (might be an issue with me using catpucchin) - needs fixing
- [ ] Reformat the README to make it seem actually nice to read, and not super ai-coded nonsense
- [ ] maybe at some point make this work on home-manager on non nixos systems - ai says this probably won't work very well.
- [ ] maybe at some point repack all of end4 into nix (see the current issue on end4 about this)

## Options

### NixOS: `programs.end4`

| Option | Default | |
|---|---|---|
| `enable` | `false` | |
| `fonts.enable` | `true` | Install End-4's fonts |
| `fonts.package` | `end4.packages.<system>.fonts` | Fonts not in nixpkgs |
| `users` | every Home Manager user | Users given the `video input i2c ydotool networkmanager` groups |

### Home Manager: `programs.end4`

| Option | Default | |
|---|---|---|
| `enable` | `false` | |
| `declarative` | `false` | Only what Nix declares survives a switch or reboot (see below) |
| `force` | `false` | Replace existing files end4 didn't create; originals kept as `*.end4-bak` |
| `settings` | `{ }` | End-4's shell settings (`~/.config/illogical-impulse/config.json`) |
| `extraConfigFiles` | `{ }` | Files under `~/.config` written over End-4's, as text or a path (needs `declarative`) |
| `package` | `end4.packages.<system>.quickshell` | QuickShell with End-4's QML modules |
| `pythonPackage` | `end4.packages.<system>.python` | Python env for End-4's scripts |
| `dotsSrc` | `end4.inputs.dots-hyprland` | Pinned dotfiles used by `declarative` |
| `dotsRepo` | End-4's GitHub repo | Cloned when `declarative` is off |
| `dotsRev` | the pinned commit | Clone is moved to it on the next switch |
| `dotsDir` | `~/.local/share/end4-dots` | Editable clone when `declarative` is off |
| `configs` | `hypr quickshell foot fuzzel kitty …` | `.config` entries installed into `~/.config` |
| `fish` | `"source"` if `programs.fish.enable`, else `"link"` | `link` the fish folder, `source` End-4's `config.fish`, or `none` |

### Modes

**Editable** (`declarative = false`): End-4's dotfiles are a git clone in `dotsDir`, linked into `~/.config`. Edit them freely; changes persist. `settings` keys are merged over `config.json` on every switch and win; everything else you change in the shell stays.

**Declarative** (`declarative = true`): on every activation (each switch, and each boot) End-4's files are copied fresh from the pinned dotfiles, `config.json` is rewritten from `settings`, and `extraConfigFiles` are written on top. The copies are writable, so the shell, matugen and apps work normally during a session, but their changes don't survive the next activation. Removing something from `configs` or `extraConfigFiles` removes the copy.

**Force**: anything in the way that end4 didn't make (a `~/.config/hypr` from another setup, Plasma's `kdeglobals`) is moved to `<name>.end4-bak` and replaced. The first original is kept; later replacements aren't backed up again. Without `force`, a clash on a config folder stops the switch, and existing `kdeglobals`/`dolphinrc`/`konsolerc`/`darklyrc` are kept.

### Managing config.json

Start from your current file:

```nix
programs.end4.settings = lib.importJSON ./end4-config.json;
```

or declare only the keys you care about; end4 fills the rest with its defaults:

```nix
programs.end4.settings = {
  bar.vertical = true;
  time.format = "hh:mm";
  background.wallpaperPath = "${config.home.homeDirectory}/Pictures/Wallpapers/paint-skyline.webp";
};
```

## Notes

- In editable mode the dotfiles are cloned from GitHub on the first activation, so that needs a network connection.
- `kdeglobals`, `dolphinrc`, `konsolerc` and `darklyrc` are only copied if they don't exist yet.
- Other modules that write `~/.config/hypr`, `~/.config/quickshell` or `~/.config/Kvantum` will clash with this one; turn them off where `programs.end4.enable` is on.
- The `dots-hyprland` and `quickshell` inputs in `flake.nix` are pinned together. Bump them together.
- end4 keeps a list of the copies it made in `~/.local/state/end4-nix/managed`, so it only ever replaces or removes its own files.
