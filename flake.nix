{
  description = "End-4's illogical-impulse Hyprland dotfiles as NixOS and Home Manager modules";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    # End-4's dotfiles and the QuickShell commit End-4 pins in its Arch package
    # (illogical-impulse-quickshell-git). Bump the two together.
    dots-hyprland = {
      url = "git+https://github.com/end-4/dots-hyprland?rev=21733c3ca7f4edc20faafedea844dc96002c6f7f&submodules=1";
      flake = false;
    };

    quickshell = {
      url = "github:quickshell-mirror/quickshell/4f508be500dea6e5732cc3d50382a0048b17e7b1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, quickshell, ... }:
  let
    systems = [ "x86_64-linux" "aarch64-linux" ];
    forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
  in
  {
    packages = forAllSystems (pkgs: {
      # QuickShell plus the QML modules from End-4's Arch package
      quickshell = pkgs.callPackage ./packages/quickshell.nix {
        quickshell = quickshell.packages.${pkgs.stdenv.hostPlatform.system}.default;
      };
      # Python environment End-4's scripts expect
      python = pkgs.callPackage ./packages/python.nix { };
      # Fonts End-4 uses that aren't in nixpkgs
      fonts = pkgs.callPackage ./packages/fonts.nix { };
    });

    nixosModules.default = import ./modules/nixos.nix self;

    homeModules.default = import ./modules/home.nix self;
    homeManagerModules.default = self.homeModules.default;
  };
}
