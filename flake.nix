{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # Use upstream Manifest2Nix (unpatched) to demonstrate the bug.
    manifest2nix.url = "git+https://codeberg.org/aniva/Manifest2Nix.jl.git";
  };

  outputs = { self, nixpkgs, manifest2nix }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        overlays = [ (manifest2nix.fromManifest ./Manifest.toml) ];
      };
      m2nlib = manifest2nix.mkLib pkgs;
      juliaPkg = m2nlib.buildJuliaPackageWithDeps {
        src = ./.;
        precompileDeps = false;
        precompile = false;
      };
      juliaEnvVars = m2nlib.createEnv {
        package = juliaPkg;
        withDepot = false;
      };
      depsDepot = m2nlib.mkDepsDepot {
        name = "Repro";
        deps = [juliaPkg] ++ juliaPkg.deps;
      };
    in {
      packages.${system}.default = pkgs.stdenv.mkDerivation {
        name = "repro-timezones";
        src = ./.;
        nativeBuildInputs = [ pkgs.julia ];
        buildPhase = ''
          export HOME=$TMPDIR
          export JULIA_LOAD_PATH=${juliaEnvVars.JULIA_LOAD_PATH}
          export JULIA_DEPOT_PATH=$HOME/.julia:${depsDepot}:${m2nlib.stdlibDepot}:
          mkdir -p $out
          ${pkgs.julia}/bin/julia -e 'using Repro; println("UTC = ", Repro.UTC_TZ); touch("$out/ok")'
        '';
        dontInstall = true;
      };
    };
}
