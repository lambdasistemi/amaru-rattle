{
  description = "Check Amaru ledger translations on x86_64 Linux";
  inputs.rattle.url = "git+https://github.com/lambdasistemi/rattle.git?rev=ac9cfa22e260080e169abc859879f494ab0161c2";
  inputs.model = {
    url = "git+https://github.com/lambdasistemi/cardano-lean.git";
    flake = false;
  };

  outputs = { rattle, model, ... }:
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
      packages.${system}.default = pkgs.writeShellApplication {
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
}
