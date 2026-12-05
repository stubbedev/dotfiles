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
  fromLys = lib.flip lib.genAttrs (
    name: final: _prev: {
      ${name} = inputs.lys.packages.${final.stdenv.hostPlatform.system}.${name};
    }
  );
in
{
  flake.overlays =
    fromLys [
      "lys-shell"
      "lys-wm"
      "lys-login"
      "lys-splash"
      "lys-secrets"
      "lys-polkit"
      "lys-settings"
      "lys-power"
      "lys-files"
      "lys-viewer"
    ]
    // fromInputs [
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

      vue-language-server-node = _final: prev: {
        vue-language-server = prev.vue-language-server.override {
          nodejs-slim = prev.nodejs-slim_24;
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

      # tela-circle-icon-theme 2026-07-07 ships three symlinks to icons
      # that do not exist in the release (xsi-addon-symbolic.svg,
      # org.xfce.appfinder.svg); the stdenv noBrokenSymlinks check rejects
      # the whole package for it. Upstream declined to skip the check for
      # the square sibling (nixpkgs#382288), so prune the dangling links
      # here. Deletable once the theme or nixpkgs adapts.
      tmux-socket-activation-stdin = _final: prev: {
        tmux = prev.tmux.overrideAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            substituteInPlace client.c --replace-fail \
              'server_start(client_proc, flags, base, 0, NULL)' \
              'server_start(client_proc, flags, base, -1, NULL)'
          '';
        });
      };

      tela-icon-fix = _final: prev: {
        tela-circle-icon-theme = prev.tela-circle-icon-theme.overrideAttrs (old: {
          preFixup = (old.preFixup or "") + ''
            find $out/share/icons -xtype l -delete
          '';
        });
      };

      # Assorted Python 3.14 / new-toolchain fallout in nixpkgs. Each override is
      # deletable once nixpkgs or upstream adapts.
      python-fixes = _final: prev: {
        catppuccin-gtk = prev.catppuccin-gtk.overrideAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            sed -i '/type=bool,/d' sources/build/args.py
          '';
        });

        pythonPackagesExtensions = (prev.pythonPackagesExtensions or [ ]) ++ [
          (pyfinal: pyprev: {
            click-threading = pyprev.click-threading.overridePythonAttrs (_old: {
              disabledTestPaths = [ "docs/conf.py" ];
            });

            catppuccin = pyprev.catppuccin.overridePythonAttrs (_old: {
              nativeCheckInputs = [
                pyfinal.pytestCheckHook
                pyfinal.pygments
                pyfinal.rich
              ];
              disabledTestPaths = [ "tests/test_matplotlib.py" ];
            });
          })
        ];
      };
    };
}
