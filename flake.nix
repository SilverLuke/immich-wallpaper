{
  description = "Noctalia Immich Wallpaper Plugin";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in
      {
        packages.default = pkgs.stdenv.mkDerivation {
          name = "noctalia-immich-wallpaper";
          src = ./.;
          installPhase = ''
            mkdir -p $out/share/noctalia/plugins/immich-wallpaper
            cp plugin.toml widget.luau panel.luau $out/share/noctalia/plugins/immich-wallpaper/
            if [ -f wallpaper.png ]; then
              cp wallpaper.png $out/share/noctalia/plugins/immich-wallpaper/
            fi
            if [ -f README.md ]; then
              cp README.md $out/share/noctalia/plugins/immich-wallpaper/
            fi
          '';
        };
      }
    ) // {
      homeManagerModules.default = import ./nix/hm-module.nix self;
    };
}
