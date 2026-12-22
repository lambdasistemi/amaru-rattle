{
  description = "Check Amaru ledger translations on x86_64 Linux";
  inputs.rattle.url = "git+https://github.com/lambdasistemi/rattle.git?rev=ac9cfa22e260080e169abc859879f494ab0161c2";
  inputs.model = {
    url = "git+https://github.com/lambdasistemi/cardano-lean.git";
    flake = false;
  };

  outputs = { self, rattle, model, ... }:
    let
      system = "x86_64-linux";
      pkgs = import rattle.inputs.nixpkgs {
        inherit system;
        overlays = [ rattle.inputs.rust-overlay.overlays.default ];
      };
      tools = rattle.packages.${system};
      rust = pkgs.rust-bin.nightly."2026-08-15".minimal.override {
        extensions = [ "clippy" "rustfmt" ];
        targets = [ "x86_64-unknown-linux-musl" ];
      };
      pin = builtins.fromJSON (builtins.readFile ./pins/amaru.json);
      amaru = pkgs.linkFarm "amaru-preflight-sources" (builtins.mapAttrs
        (_: file: pkgs.fetchurl {
          url = "https://raw.githubusercontent.com/pragma-org/amaru/${pin.revision}/crates/${file.path}";
          inherit (file) hash;
        }) pin.files);
      toolchain = pkgs.runCommand "rattle-proof-toolchain" {} ''
        cp -R --no-preserve=mode ${rattle} "$out"
        install -Dm755 ${tools.prebuilt}/bin/rattle "$out/rattle/build/rattle"
      '';
    in {
      packages.${system} = {
        claims = pkgs.writeShellScriptBin "claims" ''
          exec ${pkgs.python3}/bin/python3 ${./checks/claims.py} "$@"
        '';
        compile-observer = pkgs.writeShellApplication {
          name = "compile-observer";
          runtimeInputs = [ tools.prebuilt pkgs.bash pkgs.coreutils pkgs.stdenv.cc ];
          text = ''
            if [[ $# != 2 ]]; then
              echo "Usage: compile-observer <observer.rt> <output>" >&2
              exit 2
            fi
            exec bash ${self}/checks/sample.sh ${toolchain} "$2" "$1"
          '';
        };
        default = pkgs.writeShellApplication {
          name = "verify";
          runtimeInputs = [
            tools.lean tools.translator tools.antt-core tools.antt tools.prebuilt rust
          ] ++ (with pkgs; [
            bash coreutils gnused gnugrep diffutils gawk findutils git jq
            stdenv.cc bazel_9 python3 shellcheck
          ]);
          text = ''
            export AMARU_SOURCES=${amaru}
            export CARDANO_LEAN=${model}
            export RATTLE_ROOT=${toolchain}
            exec bash checks/verify.sh "$@"
          '';
        };
      };
    };
}
