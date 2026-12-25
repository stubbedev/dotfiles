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
      "tusk-php"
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

      vue-language-server-patched-pnpm = final: prev: {
        vue-language-server =
          (prev.vue-language-server.override { pnpm_11_27_0 = final.pnpm_11; }).overrideAttrs
            (old: {
              preInstall =
                lib.replaceStrings
                  [
                    "mv packages packages.dontpruneme"
                    "mv packages.dontpruneme packages"
                    "packages.dontpruneme"
                  ]
                  [
                    ""
                    ""
                    "packages"
                  ]
                  old.preInstall;
            });
      };

      hid-parser-flit-core-3 = _final: prev: {
        pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
          (pyFinal: pyPrev: {
            hid-parser = pyPrev.hid-parser.override { flit-core = pyFinal.flit-core_3; };
          })
        ];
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
