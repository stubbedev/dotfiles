{ inputs, ... }:
{
  flake.modules.nixos.development = _: {
    programs.nix-ld.enable = true;
  };

  flake.modules.homeManager.development =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      nodeCaBundle = "${config.xdg.cacheHome}/node/extra-ca.pem";
      buildCacheCapGiB = 20;
      buildCacheCapBytes = toString (buildCacheCapGiB * 1024 * 1024 * 1024);
    in
    {
      imports = [ inputs.direnv-instant.homeModules.direnv-instant ];

      config = lib.mkIf config.features.development {
        # Python is the one runtime kept global (pkgs.python3, the newest
        # nixpkgs default) so `python3`, pip and venv work outside a repo dev
        # shell. Every other toolchain stays in each repo's dev shell.
        home.packages = [ pkgs.python3 ];

        home.sessionVariables.NODE_EXTRA_CA_CERTS = nodeCaBundle;

        home.file.".prettierrc.json".source = pkgs.stubbe.gen.json "prettierrc.json" {
          useTabs = true;
          singleQuote = true;
          overrides = [
            {
              files = [
                "*.md"
                "*.mdx"
              ];
              options.proseWrap = "always";
            }
          ];
        };

        # Language toolchains and runtimes other than python are deliberately
        # absent: each repo's flake dev shell owns them, loaded by direnv on cd.
        programs = {
          # silent drops status lines only; errors still print. The zsh hook
          # is direnv-instant's (below).
          direnv = {
            enable = true;
            enableZshIntegration = false;
            silent = true;
            enableGitIntegration = true;
            nix-direnv.enable = true;
            config = {
              global = {
                hide_env_diff = true;
                warn_timeout = "0s";
              };
              whitelist.prefix = [ "/" ];
            };
          };

          # Takes over direnv's shell hook: the prompt returns at once and the
          # environment lands when the daemon signals, from cache on revisit.
          # An evaluation over mux_delay opens a tmux pane with its output.
          # modules/shell.nix sources a zcompiled hook; HM's runtime eval would
          # inject a duplicate.
          direnv-instant = {
            enable = true;
            enableZshIntegration = false;
          };
        };

        stubbe.setup.nodeCaBundle.script = ''
          export PATH="${
            lib.makeBinPath [
              pkgs.gawk
              pkgs.findutils
              pkgs.coreutils
            ]
          }:$PATH"

          bundle="${nodeCaBundle}"
          bundle_dir="${dirOf nodeCaBundle}"
          tmp="$bundle.tmp"

          mkdir -p "$bundle_dir"
          : > "$tmp"

          add_file() {
            [ -f "$1" ] || return 0
            cat "$1" >> "$tmp"
          }

          add_dir() {
            [ -d "$1" ] || return 0
            find "$1" -maxdepth 1 \( -name '*.pem' -o -name '*.crt' -o -name '*.cer' \) -type f -print0 |
              xargs -0 -r cat >> "$tmp"
          }

          add_srv_paths() {
            add_file "${config.xdg.dataHome}/mkcert/rootCA.pem"
            local sites_dir="${config.xdg.configHome}/srv/sites"
            [ -d "$sites_dir" ] || return 0
            for site_dir in "$sites_dir"/*/; do
              add_dir "$site_dir/certs"
            done
          }

          add_file "${config.home.sessionVariables.SSL_CERT_FILE}"

          # The srv CA rides in via add_srv_paths below: srv vendors mkcert (same
          # CAROOT layout), so no standalone mkcert binary exists on PATH.
          ${lib.optionalString config.features.srv "add_srv_paths"}

          awk '
            /-----BEGIN CERTIFICATE-----/ { inblk = 1; blk = "" }
            inblk { blk = blk $0 "\n" }
            /-----END CERTIFICATE-----/ { inblk = 0; if (!seen[blk]++) printf "%s", blk }
          ' "$tmp" > "$tmp.dedup" && mv "$tmp.dedup" "$tmp"

          if [ -s "$tmp" ]; then
            mv "$tmp" "$bundle"
          else
            rm -f "$tmp"
          fi
        '';

        systemd.user = {
          services.dev-cleanup = {
            Unit = {
              Description = "Prune dev build artifacts (cargo targets, go build cache, docker volumes)";
              X-SwitchMethod = "keep-old";
            };
            Service = {
              Type = "oneshot";
              ExecStart = pkgs.stubbe.shellScript "dev-cleanup" ''
                set -u
                PATH="${
                  lib.makeBinPath [
                    pkgs.coreutils
                    pkgs.cargo
                  ]
                }:$PATH"

                find="${lib.getExe' pkgs.findutils "find"}"
                grep="${lib.getExe' pkgs.gnugrep "grep"}"
                awk="${lib.getExe pkgs.gawk}"
                xargs="${lib.getExe' pkgs.findutils "xargs"}"

                "$find" "$HOME/git" -mindepth 2 -maxdepth 6 -type d -name target -mtime +30 -prune -print0 2>/dev/null \
                  | while IFS= read -r -d "" t; do
                      if [ -f "$(dirname "$t")/Cargo.toml" ]; then
                        echo "rm stale cargo target: $t"
                        rm -rf "$t"
                      fi
                    done

                ${lib.getExe pkgs.cargo-sweep} sweep --recursive --maxsize ${toString buildCacheCapGiB}GiB "$HOME/git"

                gocache="${config.xdg.cacheHome}/go-build"
                if [ -d "$gocache" ]; then
                  # shellcheck disable=SC2016
                  "$find" "$gocache" -type f -name '*-[ad]' -printf '%T@ %s %p\0' \
                    | sort -z -rn \
                    | "$awk" -v RS='\0' -v ORS='\0' -v cap=${buildCacheCapBytes} \
                        '{ total += $2 } total > cap { sub(/^[^ ]+ [^ ]+ /, ""); print }' \
                    | "$xargs" -0 -r rm -f
                fi

                ${lib.optionalString config.features.docker ''
                  docker="${lib.getExe pkgs.docker}"
                  "$docker" volume prune -f >/dev/null
                  "$docker" image prune -f >/dev/null

                  # shellcheck disable=SC2016
                  "$docker" system df -v --format '{{json .Volumes}}' \
                    | ${lib.getExe pkgs.jq} -r --argjson cap ${buildCacheCapBytes} '
                        def bytes: capture("^(?<n>[0-9.]+)(?<u>[kMGT]?B)$")
                          | (.n | tonumber) * {"B": 1, "kB": 1e3, "MB": 1e6, "GB": 1e9, "TB": 1e12}[.u];
                        .[]
                        | select(.Links == "0" and (.Name | test("[-_](go|gocache|go-mod)$")))
                        | select((.Size | bytes) > $cap)
                        | .Name' \
                    | while IFS= read -r v; do
                        echo "rm oversized go cache volume: $v"
                        "$docker" volume rm "$v" >/dev/null
                      done

                  "$docker" volume ls -q | "$grep" -E '^buildx_buildkit_.*_state$' \
                    | while IFS= read -r v; do
                        b="''${v#buildx_buildkit_}"
                        b="''${b%0_state}"
                        if ! "$docker" buildx inspect "$b" >/dev/null 2>&1; then
                          echo "rm orphaned buildx state: $v"
                          "$docker" volume rm "$v" >/dev/null
                        fi
                      done
                ''}
              '';
              Nice = 19;
              IOSchedulingClass = "idle";
            };
          };

          timers.dev-cleanup = {
            Unit.Description = "Daily dev build-artifact cleanup";
            Timer = {
              OnCalendar = "daily";
              Persistent = true;
              RandomizedDelaySec = "1h";
            };
            Install.WantedBy = [ "timers.target" ];
          };
        };
      };
    };
}
