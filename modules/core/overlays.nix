{ inputs, lib, ... }:
let
  # `packages.default`, never the input's `overlays.default`: that overlay
  # rebuilds via callPackage against OUR nixpkgs, so no store hash matches the
  # input's binary cache.
  fromInputs = lib.flip lib.genAttrs (
    name: final: _prev: {
      ${name} = inputs.${name}.packages.${final.stdenv.hostPlatform.system}.default;
    }
  );
in
{
  flake.overlays =
    fromInputs [
      "shell-lsp"
      "srv"
      "claude-code"
      "xilo"
    ]
    // {
      cship =
        final: _prev:
        let
          src = inputs.cship;
          cargoMeta = (fromTOML (builtins.readFile "${src}/Cargo.toml")).package;
        in
        {
          cship = final.rustPlatform.buildRustPackage {
            pname = cargoMeta.name;
            inherit (cargoMeta) version;
            inherit src;
            cargoLock.lockFile = src + "/Cargo.lock";
            doCheck = false;
          };
        };

      # Prebuilt release binary. The version lives in the `yayamlls` input URL
      # and is pinned by flake.lock like every other input; no hashes or
      # versions are written down here. (It used to scrape the releases atom at
      # eval time, which forced --impure on every rebuild.)
      yayamlls = final: _prev: {
        yayamlls =
          final.runCommand "yayamlls"
            {
              meta = {
                mainProgram = "yayamlls";
                platforms = [ "x86_64-linux" ];
              };
            }
            ''
              install -Dm555 ${inputs.yayamlls}/yayamlls $out/bin/yayamlls
            '';
      };

      tusk-php = final: _prev: {
        tusk-php = final.buildGoModule {
          pname = "tusk-php";
          version = "0-unstable-${inputs.tusk-php.shortRev}";
          src = inputs.tusk-php;
          vendorHash = "sha256-2tmC7aPoJIUrN7CNWusSwoLiyfdTp5t+wliS8kPvq2c=";
          subPackages = [ "cmd/tusk-php" ];
          env.CGO_ENABLED = 0;
          ldflags = [
            "-s"
            "-w"
            "-X main.version=${inputs.tusk-php.shortRev}"
          ];
          doCheck = false;
          meta.mainProgram = "tusk-php";
        };
      };

      tmux-socket-activation-stdin = _final: prev: {
        tmux = prev.tmux.overrideAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            substituteInPlace client.c --replace-fail \
              'server_start(client_proc, flags, base, 0, NULL)' \
              'server_start(client_proc, flags, base, -1, NULL)'
          '';
        });
      };
    };
}
