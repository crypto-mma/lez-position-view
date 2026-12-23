{
  description = "Read-only Logos Basecamp view of a LEZ stablecoin position";

  inputs = {
    logos-module-builder.url = "github:logos-co/logos-module-builder/0.4.0";

    # The wallet module every chain read goes through. The same revision that
    # stablecoin_module 0.3.0 is built against.
    lez_core.url = "github:logos-blockchain/logos-execution-zone-module?rev=c4a403de2e8a9eb5b02e51890090b636740956d3";

    # stablecoin_module 0.3.0, unmodified.
    stablecoin_module = {
      url = "github:logos-blockchain/lez-programs?rev=22305f16b9db7dd29d2b17fccd73c0889e3aa5e8&dir=modules/stablecoin";
      inputs.lez_core.follows = "lez_core";
    };
  };

  outputs = inputs@{ logos-module-builder, stablecoin_module, lez_core, ... }:
    let
      module = logos-module-builder.lib.mkLogosQmlModule {
        src = ./.;
        configFile = ./metadata.json;
        flakeInputs = inputs;
      };
      unitTests = system:
        let pkgs = logos-module-builder.inputs.nixpkgs.legacyPackages.${system};
        in pkgs.stdenv.mkDerivation {
          name = "stablecoin-position-unit-tests";
          src = ./.;
          cmakeDir = "../tests/cpp";
          nativeBuildInputs = [ pkgs.cmake ];
          buildInputs = [ pkgs.qt6.qtbase pkgs.boost ];
          dontWrapQtApps = true;
          doCheck = true;
          checkPhase = "ctest --output-on-failure --verbose";
          installPhase = "touch $out";
        };
    in
    module // {
      packages = builtins.mapAttrs
        (system: packages: packages // {
          unit-tests = unitTests system;
          # stablecoin_module is not in the Basecamp catalogue, so its package
          # is built next to ours. Same inputs, same command.
          stablecoin-module-lgx-portable = stablecoin_module.packages.${system}.lgx-portable;
          lez-core-lgx-portable = lez_core.packages.${system}.lgx-portable;
        })
        module.packages;
    };
}
