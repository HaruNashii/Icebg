{
  description = "Icebg: a lightweight Wayland wallpaper setter built with iced";

  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      # Build the package from the files in this folder
      mkIcebg = pkgs:
        let
          cargoToml = pkgs.lib.importTOML ./Cargo.toml;

          # Libraries Icebg loads while running (Wayland and keyboard handling)
          runtimeLibs = with pkgs; [
            wayland
            libxkbcommon
            vulkan-loader
            libGL
          ];
        in
        pkgs.rustPlatform.buildRustPackage {
          pname = cargoToml.package.name;
          version = cargoToml.package.version;

          src = self;
          cargoLock.lockFile = ./Cargo.lock;

          nativeBuildInputs = with pkgs; [
            pkg-config
            makeWrapper
          ];
          buildInputs = runtimeLibs;

          # Makes the runtime libraries visible to the program
          postFixup = ''
            wrapProgram $out/bin/icebg \
              --prefix LD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath runtimeLibs}
          '';

          meta = {
            description = "Lightweight Wayland wallpaper setter built with iced and layer-shell";
            homepage = "https://github.com/HaruNashii/icebg";
            license = pkgs.lib.licenses.mit;
            mainProgram = "icebg";
            platforms = pkgs.lib.platforms.linux;
          };
        };
    in
    {
      packages = forAllSystems (pkgs: rec {
        icebg = mkIcebg pkgs;
        default = icebg;
      });

      # `nix run` starts it
      apps = forAllSystems (pkgs: rec {
        icebg = {
          type = "app";
          program = "${self.packages.${pkgs.stdenv.hostPlatform.system}.icebg}/bin/icebg";
        };
        default = icebg;
      });

      # `nix develop` gives you cargo, rust-analyzer, etc. with the libraries ready
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ self.packages.${pkgs.stdenv.hostPlatform.system}.icebg ];
          packages = with pkgs; [
            rustfmt
            clippy
            rust-analyzer
          ];

          RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
          LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath (with pkgs; [
            wayland
            libxkbcommon
            vulkan-loader
            libGL
          ]);
        };
      });

      # For NixOS configs: nixpkgs.overlays = [ icebg.overlays.default ]; then use pkgs.icebg
      overlays.default = final: _prev: {
        icebg = mkIcebg final;
      };
    };
}
