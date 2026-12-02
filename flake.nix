{
  description = "URL Shelf: a Plasma 6 widget with launchers for web addresses and project terminals";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
          system: f nixpkgs.legacyPackages.${system}
        );
    in
    {
      packages = forAllSystems (pkgs: rec {
        plasma-url-shelf = pkgs.callPackage ./package.nix { };
        default = plasma-url-shelf;
      });

      overlays.default = final: _prev: {
        plasma-url-shelf = final.callPackage ./package.nix { };
      };

      # Installs the widget system-wide, built against the system's own nixpkgs.
      nixosModules.default =
        { pkgs, ... }:
        {
          environment.systemPackages = [ (pkgs.callPackage ./package.nix { }) ];
        };

      checks = forAllSystems (pkgs: {
        package = self.packages.${pkgs.stdenv.hostPlatform.system}.default;

        unit-tests =
          pkgs.runCommand "plasma-url-shelf-unit-tests"
            {
              nativeBuildInputs = [ pkgs.kdePackages.qtdeclarative ];
              QT_QPA_PLATFORM = "offscreen";
              QT_PLUGIN_PATH = "${pkgs.kdePackages.qtbase}/${pkgs.kdePackages.qtbase.qtPluginPrefix}";
              QML_IMPORT_PATH = "${pkgs.kdePackages.qtdeclarative}/${pkgs.kdePackages.qtbase.qtQmlPrefix}";
            }
            ''
              export HOME=$TMPDIR
              cp -r ${./package} package
              cp -r ${./tests} tests
              qmltestrunner -input tests/tst_web.qml
              touch $out
            '';
      });
    };
}
