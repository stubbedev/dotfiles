_: {
  flake.modules.homeManager.git =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      c = pkgs.stubbe.withHash;

      maintenanceReposConfig = "${config.xdg.cacheHome}/git/maintenance-repos.gitconfig";

      discoverMaintenanceRepos = pkgs.stubbe.bashApp {
        name = "git-maintenance-discover";
        runtimeInputs = [ pkgs.coreutils ];
        text = ''
          shopt -s nullglob
          out=${lib.escapeShellArg maintenanceReposConfig}
          mkdir -p "$(dirname "$out")"
          tmp=$(mktemp "$out.XXXXXX")
          trap 'rm -f "$tmp"' EXIT
          {
            printf '[maintenance]\n'
            for repo in ${
              lib.concatMapStringsSep " " (
                d: "${lib.escapeShellArg "${config.home.homeDirectory}/${d}"}/*/"
              ) pkgs.stubbe.repoDirs
            }; do
              repo=''${repo%/}
              [[ -d $repo/.git ]] || continue
              repo=''${repo//\\/\\\\}
              repo=''${repo//\"/\\\"}
              printf '\trepo = "%s"\n' "$repo"
            done
          } >"$tmp"
          mv "$tmp" "$out"
          trap - EXIT
        '';
      };

      lazygitSettings = {
        os = {
          edit = "nvim {{filename}}";
          editAtLine = "nvim +{{line}} {{filename}}";
          editAtLineAndWait = "nvim +{{line}} {{filename}}";
          editInTerminal = true;
        };
        disableStartupPopups = false;
        promptToReturnFromSubprocess = false;
        keybinding.files.commitChanges = "";
        customCommands = [
          {
            key = "c";
            context = "files";
            prompts = [
              {
                type = "input";
                title = "Add Commit Message";
                key = "Message";
              }
            ];
            command = ''git commit -m "$(git branch --show-current | awk 'match($0, /[A-Z]+-[0-9]+/) { printf "%s: ", substr($0, RSTART, RLENGTH) }'){{ .Form.Message }}"'';
            description = "Custom commit message";
          }
        ];
        gui = {
          border = "single";
          theme = {
            activeBorderColor = [
              c.lavender
              "bold"
            ];
            inactiveBorderColor = [ c.subtext0 ];
            optionsTextColor = [ c.blue ];
            selectedLineBgColor = [ c.surface0 ];
            cherryPickedCommitBgColor = [ c.surface1 ];
            cherryPickedCommitFgColor = [ c.lavender ];
            unstagedChangesColor = [ c.red ];
            defaultFgColor = [ c.text ];
            searchingActiveBorderColor = [ c.yellow ];
            # New home upstream (was gui.authorColors); emitting the migrated
            # shape keeps lazygit from rewriting the read-only config.yml.
            authorColors."*" = c.lavender;
          };
        };
      };
    in
    {
      programs.git = {
        enable = true;
        ignores = [
          ".worktrees"
          ".treeman.yaml"
          ".treeman.local.yaml"
          ".treeman/"
          ".treeman-hooks/"
          ".pre-commit-config.yaml"
        ];
        settings = {
          user = {
            name = "Alexander Bugge Stage";
            email = "abs@stubbe.dev";
          };
          feature.manyFiles = true;
          checkout.workers = 0;
          commitGraph.changedPaths = true;
          fetch = {
            negotiationAlgorithm = "skipping";
            parallel = 0;
            writeCommitGraph = true;
          };
          pack = {
            allowPackReuse = "multi";
            usePathWalk = true;
          };
          maintenance.strategy = "incremental";
          include.path = maintenanceReposConfig;
          init.defaultBranch = "master";
          push.autoSetupRemote = true;
          pull.rebase = false;
          advice.setUpstreamFailure = false;
        };
        maintenance.enable = true;
      };

      systemd.user.services."git-maintenance@".Service.ExecStartPre = lib.getExe discoverMaintenanceRepos;

      home.packages = [ pkgs.gh ];

      # ~/.config/gh/hosts.yml carries the GitHub CLI oauth_token. By default gh
      # stashes the token in libsecret under "Default_Keyring", which PAM does
      # NOT auto-unlock — so the token effectively vanishes on every reboot.
      # Pinning hosts.yml through sops sidesteps the keyring entirely. It reuses
      # the github-token secret nix's access-tokens already read (see nix.nix),
      # so one token rotation covers both.
      sops.secrets.github-token = pkgs.stubbe.secret { name = "github-token"; };
      sops.templates."gh-hosts.yml" = {
        content = ''
          github.com:
              git_protocol: ssh
              users:
                  stubbedev:
                      oauth_token: ${config.sops.placeholder.github-token}
              user: stubbedev
              oauth_token: ${config.sops.placeholder.github-token}
        '';
        path = "${config.xdg.configHome}/gh/hosts.yml";
      };

      programs.lazygit = {
        enable = true;
        settings = lazygitSettings;
      };

      stubbe.zshCompletions._lazygit = "${lib.getExe config.programs.lazygit.package} completion zsh";

      stubbe.mutable.".config/lazygit/state.yml" = {
        method = "copy";
        source = pkgs.stubbe.gen.yaml "lazygit-state.yml" {
          lastupdatecheck = 0;
          startuppopupversion = 5;
          customcommandshistory = [ ];
          hidecommandlog = false;
          ignorewhitespaceindiffview = true;
          diffcontextsize = 3;
          renamesimilaritythreshold = 50;
          localbranchsortorder = "recency";
          remotebranchsortorder = "alphabetical";
          gitlogorder = "topo-order";
          gitlogshowgraph = "always";
          lastversion = pkgs.lazygit.version;
        };
      };
    };
}
