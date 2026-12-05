_: {
  flake.modules.homeManager.claudeCode =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      model = "claude-opus-5-5";

      onAndroid = config.host.platform == "android";

      desktopNotify = pkgs.stubbe.bashApp {
        name = "claude-desktop-notify";
        runtimeInputs = with pkgs; [
          jq
          libnotify
        ];
        text = ''
          {
            IFS= read -r -d "" cwd
            IFS= read -r -d "" message
          } < <(jq --join-output '.cwd, "\u0000", .message, "\u0000"')
          notify-send --app-name="Claude Code" "''${cwd##*/}" "$message"
        '';
      };
    in
    lib.mkIf config.features.claudeCode {
      # cship is a rustPlatform.buildRustPackage over its own source, so on the
      # phone it drags rustc and cargo into the activation graph and compiles
      # the status line on the device. The TUI there has no room for one.
      home.packages = lib.optional (!onAndroid) pkgs.cship;

      xdg.configFile."cship.toml" = lib.mkIf (!onAndroid) {
        source = pkgs.stubbe.gen.toml "cship.toml" {
          cship = {
            lines = [ "$directory$git_branch$git_status $cship.usage_limits $cship.model.id" ];
            usage_limits = {
              seven_day_format = "";
              separator = "";
              five_hour_format = "{remaining}%";
            };
          };
        };
      };

      # Credentials only: each server reads its config from
      # ~/.config/<name>/config.json when a client spawns it as stdio. There
      # are no MCP services or ports to manage any more.
      sops.secrets = lib.mkIf config.features.development (
        lib.listToAttrs (
          map
            (
              provider:
              lib.nameValuePair "${provider}_mcp" (
                pkgs.stubbe.secret {
                  name = "${provider}-mcp.json";
                  path = "${config.home.homeDirectory}/.config/${provider}-mcp/config.json";
                }
              )
            )
            [
              "atlassian"
              "jenkins"
              "sentry"
              "ds"
            ]
        )
      );

      programs.mcp.enable = true;

      programs.claude-code = {
        enable = true;
        package = pkgs.stubbe.wrapPackage {
          pkg = pkgs.claude-code;
          env = {
            CLAUDE_CODE_DISABLE_INLINE_SHELL_RM_PROMPT = "1";
            CLAUDE_CODE_DISABLE_SUBSTITUTION_RM_PROMPT = "1";
          };
        };
        enableMcpIntegration = true;
        lspServers = lib.mkIf config.features.development config.stubbe.lsp.clients.claude;
        # Claude Code writes settings.json itself (in-app toggles, plugins), so
        # ours are merged into the live file rather than linked from the store.
        mutableSettings = true;
        settings = {
          # Retention sweep for ~/.claude/{projects,tasks,shell-snapshots,
          # backups}. Default is 30 days; 14 keeps ~/.claude/projects (500 MB
          # over 400+ transcripts) in check. Deliberately unconditional — an
          # older session is not worth keeping even if it was /rename'd.
          cleanupPeriodDays = 14;
          tui = "fullscreen";
          editorMode = "vi";
          theme = "auto";
          attribution = false;
          inherit model;
          modelSettings.${model}.effortLevel = "medium";
          switchModelsOnFlag = false;
          agentPushNotifEnabled = true;
          permissions.defaultMode = "bypassPermissions";
          skipDangerousModePermissionPrompt = true;
        }
        // lib.optionalAttrs config.features.desktop {
          hooks.Notification = [
            {
              hooks = [
                {
                  type = "command";
                  command = lib.getExe desktopNotify;
                }
              ];
            }
          ];
        }
        // lib.optionalAttrs (!onAndroid) {
          statusLine = {
            type = "command";
            command = "cship";
            refreshInterval = 5;
          };
        };
      };
    };
}
