# Manifest2Nix env-vars artifact contamination

Minimal reproducer for a bug in Manifest2Nix's `collectArtifacts`.

stdenv's `dumpVars` writes an `env-vars` file to `$NIX_BUILD_TOP`.
With `sourceRoot = "."`, the build directory is the unpacked artifact,
so `env-vars` ends up in the output. TimeZones.jl's `walk_tz_dir`
reads every file in the TZJData artifact as `.tzjf` format and fails
on the shell variable dump.

## Reproduce

```
nix build .#default --impure
```

Expected: builds successfully, prints `UTC = UTC`.

Actual:
```
ERROR: ArgumentError: Magic file identifier "TZjf" not found.
```

## Verify the contamination

```
nix build .#default --impure 2>&1 | grep "nix log" | xargs -I{} sh -c '{}'
# look for the TZjf error

# inspect the artifact directly:
find /nix/store/*-Repro-deps/artifacts/ -name env-vars | head -1 | xargs file
# => ASCII text (shell variable dump, not timezone data)
```

## Fix

In Manifest2Nix's `lib/compile.nix`, add `noDumpEnvVars = true;` to
the `collectArtifacts` derivation:

```nix
result = stdenv.mkDerivation {
  inherit name src;
  version = key;
  sourceRoot = ".";
  nativeBuildInputs = [zstd];
  noDumpEnvVars = true;   # <-- prevents env-vars in artifact output
  installPhase = ''
    mkdir -p $out/${key}/
    mv ./* $out/${key}/
  '';
};
```

The bug is latent when `precompileDeps = true` (the default) because
TimeZones is precompiled in a proper project environment where
`walk_tz_dir` succeeds, and the result is cached. It surfaces with
`precompileDeps = false` or any package that walks artifact directories
outside of precompilation.
