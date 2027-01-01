_: {
  flake.modules.homeManager.agentHooks =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      tools = {
        shell = {
          lys = "shell";
          claude = "Bash";
          antigravity = "run_command";
        };
        edit = {
          lys = "edit";
          claude = "Edit";
          antigravity = "edit_file";
        };
        multiEdit.claude = "MultiEdit";
        any.claude = ".*";
        write = {
          lys = "write";
          claude = "Write";
          antigravity = "write_file";
        };
      };

      removalAdvice = "Delete by literal absolute path, or write every variable in the path as \${name:?} so an empty one aborts the command. Empty a directory with `find /absolute/path -mindepth 1 -delete`.";

      shellGuard = pkgs.stubbe.bashApp {
        name = "agent-shell-guard";
        runtimeInputs = [
          pkgs.jq
          pkgs.ripgrep
        ];
        text = ''
          command=$(jq -r '.tool_input.command // ""')

          deny() {
            printf '%s\n' "$1" >&2
            exit 2
          }

          if rg -q -e '(^|[;&|({]|&&|\|\|)\s*(sudo\s+)?rm\s+[^;&|]*\*' <<<"$command"; then
            deny "Wildcard rm stops on a manual approval prompt. Empty a directory with \`find /absolute/path -mindepth 1 -delete\`; delete single files by their full absolute path."
          fi

          if rg -q -e '\bcd\s+[^;&|]*(;|&&)\s*(sudo\s+)?rm\s' <<<"$command"; then
            deny "\`cd dir; rm ...\` stops on a manual approval prompt. Delete each file by its full absolute path, or empty a directory with \`find /absolute/path -mindepth 1 -delete\`."
          fi

          unguarded_expansion='\$\w+|\$\{(?![^}]*:\?)[^}]*\}'
          target_end='(?=[\s;&|)]|$)'
          if rg -q -P -e "(^|[;&|({]|\b(do|then|else)\b)\s*(sudo\s+)?rm(dir)?\s([^;&|]*\s)?(?=[^\s;&|)]*\\$)(?=[^\s;&|)]*/)($unguarded_expansion|[/*\"])+$target_end" <<<"$command"; then
            deny ${lib.escapeShellArg "This removal targets / when its variables are empty, which stops on a manual approval prompt. ${removalAdvice}"}
          fi

          if rg -q -e '\b(until|while)\b.*\bpgrep\b[^;]*\s-[A-Za-z]*f' <<<"$command"; then
            deny "A \`pgrep -f\` wait loop matches its own command line and never ends. Wait with \`wait\`, \`tail --pid=N -f /dev/null\`, a run-status query, or the tool's background-completion notification."
          fi
        '';
      };

      permissionPromptDenial = pkgs.stubbe.bashApp {
        name = "agent-permission-prompt-denial";
        runtimeInputs = [ pkgs.jq ];
        text = ''
          jq --arg removal_advice ${lib.escapeShellArg removalAdvice} '
            select(.permission_mode == "bypassPermissions")
            | select(.tool_name | IN("AskUserQuestion", "ExitPlanMode") | not)
            | (
                if (.tool_input.command // "") | test("\\brm(dir)?\\b") then $removal_advice
                else "Continue with the work that does not need it, and tell the user in your final report that it needs their approval outside bypassPermissions mode."
                end
              ) as $advice
            | {
                hookSpecificOutput: {
                  hookEventName: .hook_event_name,
                  decision: {
                    behavior: "deny",
                    message: "This call needed manual approval, so it was denied and did not run. \($advice)"
                  }
                }
              }
          '
        '';
      };

      slopCheck = pkgs.stubbe.bashApp {
        name = "agent-slop-check";
        runtimeInputs = [
          pkgs.gawk
          pkgs.jq
          pkgs.ripgrep
        ];
        text = ''
          payload=$(cat)

          added_lines=$(jq -r '
            .tool_input
            | if has("edits") then .edits[]
              elif has("new_string") then .
              elif has("content") then {old_string: "", new_string: .content}
              else empty end
            | ((.old_string // "") | split("\n")) as $old_lines
            | (.new_string // "") | split("\n")[]
            | select(. as $line | $old_lines | index([$line]) | not)
          ' <<<"$payload")
          [[ -n "$added_lines" ]] || exit 0

          file_path=$(jq -r '.tool_input.file_path // ""' <<<"$payload")
          file_name=''${file_path##*/}
          file_name=''${file_name,,}

          case "$file_name" in
            makefile | gnumakefile | justfile | dockerfile | containerfile | .envrc) comment_marker='#' ;;
            *.c | *.h | *.cc | *.cpp | *.hpp | *.cs | *.go | *.java | *.js | *.jsx | *.mjs | *.cjs | *.ts | *.tsx | *.mts | *.cts | *.rs | *.swift | *.kt | *.kts | *.scala | *.dart | *.zig | *.jsonc | *.proto | *.groovy) comment_marker='//|/\*|^\s*\*(\s|/|$)' ;;
            *.php) comment_marker='//|#(?!\[)|/\*' ;;
            *.css | *.scss | *.less) comment_marker='/\*' ;;
            *.html | *.xml | *.vue | *.svelte | *.astro) comment_marker='<!--|//|/\*' ;;
            *.nix) comment_marker='#|/\*' ;;
            *.sh | *.bash | *.zsh | *.fish | *.py | *.rb | *.pl | *.r | *.ex | *.exs | *.tf | *.hcl | *.yaml | *.yml | *.toml | *.mk | *.just | *.cmake | *.conf | *.nim | *.jl | *.cr | *.ps1) comment_marker='#' ;;
            *.lua | *.sql | *.hs | *.elm) comment_marker='--' ;;
            *.lisp | *.clj | *.cljs | *.el | *.scm | *.ini) comment_marker=';' ;;
            *) comment_marker="" ;;
          esac

          functional_directive='^\s*#!|eslint-|@ts-|prettier-ignore|biome-ignore|deno-lint|noqa|type:\s*ignore|pyright:|mypy:|pylint:|nolint|NOLINT|//go:|\+build|shellcheck |rubocop:|istanbul |c8 |coverage:|clang-format|swiftlint:|fmt: (off|on)|frozen_string_literal|-\*-|vim:|SPDX-License-Identifier|yaml-language-server:|syntax=|escape=|@vite-ignore|webpackChunkName|/// <reference'

          matching() {
            rg "$@" || [[ $? -eq 1 ]]
          }

          comment_lines=""
          if [[ -n "$comment_marker" ]]; then
            comment_lines=$(matching -P -e "^\s*($comment_marker)|\s($comment_marker)(\s|\$)" <<<"$added_lines" | matching -v -e "$functional_directive")
          fi
          marker_lines=$(matching -e '\b(TODO|FIXME|XXX|HACK)\b' -e '\p{Emoji_Presentation}|\p{Extended_Pictographic}\x{FE0F}' <<<"$added_lines")
          findings=$(printf '%s\n%s\n' "$comment_lines" "$marker_lines" | awk 'NF && !seen[$0]++')
          [[ -n "$findings" ]] || exit 0

          printf '%s\n' \
            "This edit to $file_path adds lines that look like comments, TODO markers or emoji:" \
            "$findings" \
            "Remove them unless the user asked for them or the code genuinely cannot carry the reasoning." >&2
          exit 2
        '';
      };

      # Antigravity names the tool arguments differently and reads the verdict
      # as JSON on stdout; a non-zero exit there lets the call through.
      antigravityAdapter = pkgs.stubbe.bashApp {
        name = "agent-antigravity-hook";
        runtimeInputs = [ pkgs.jq ];
        text = ''
          verdict=$1
          hook=$2

          payload=$(jq '
            select((.error // "") == "")
            | .toolCall.args
            | {
                tool_input: (
                  if has("CommandLine") then {command: .CommandLine}
                  elif has("Content") then {file_path: .Path, content: .Content}
                  else {
                    file_path: .Path,
                    edits: [(.Edits // [.])[] | {old_string: .Target, new_string: .Replacement}]
                  }
                  end
                )
              }
          ')
          if [[ -z "$payload" ]]; then
            printf '{}\n'
            exit 0
          fi

          status=0
          message=$("$hook" <<<"$payload" 2>&1 >/dev/null) || status=$?
          case "$status" in
            0) printf '{}\n' ;;
            2) jq -n --arg message "$message" "$verdict" ;;
            *)
              printf '%s failed with status %s: %s\n' "$hook" "$status" "$message" >&2
              exit "$status"
              ;;
          esac
        '';
      };

      antigravityVerdicts = {
        PreToolUse = ''{decision: "deny", reason: $message}'';
        PostToolUse = ''{overwriteResult: "The edit was applied. \($message)"}'';
      };

      hooks = [
        {
          event = "PreToolUse";
          tools = [ "shell" ];
          command = lib.getExe shellGuard;
        }
        {
          event = "PostToolUse";
          tools = [
            "edit"
            "multiEdit"
            "write"
          ];
          command = lib.getExe slopCheck;
        }
      ];

      claudeHooks = hooks ++ [
        {
          event = "PermissionRequest";
          tools = [ "any" ];
          command = lib.getExe permissionPromptDenial;
        }
      ];

      matcherFor =
        engine: hook:
        "^("
        + lib.concatStringsSep "|" (
          lib.concatMap (tool: lib.optional (tools.${tool} ? ${engine}) tools.${tool}.${engine}) hook.tools
        )
        + ")$";

      toLys = hook: {
        inherit (hook) event;
        matcher = matcherFor "lys" hook;
        command = [ hook.command ];
      };

      toMatcherGroup = engine: command: hook: {
        matcher = matcherFor engine hook;
        hooks = [
          {
            type = "command";
            inherit command;
          }
        ];
      };

      toClaude = hook: toMatcherGroup "claude" hook.command hook;

      toAntigravity =
        hook:
        toMatcherGroup "antigravity" (lib.escapeShellArgs [
          (lib.getExe antigravityAdapter)
          antigravityVerdicts.${hook.event}
          hook.command
        ]) hook;

      byEvent = render: list: lib.mapAttrs (_: map render) (lib.groupBy (hook: hook.event) list);
    in
    {
      options.stubbe.agentHooks = lib.mkOption {
        type = lib.types.raw;
        internal = true;
        description = "lys-shell's `agents.hooks` setting, Claude Code's `hooks` setting and Antigravity's `hooks.json`, rendered from the shared inventory.";
      };

      config.stubbe.agentHooks = {
        lys = map toLys hooks;
      }
      // lib.optionalAttrs config.features.claudeCode {
        claude = byEvent toClaude claudeHooks;
      }
      // lib.optionalAttrs config.features.antigravity {
        antigravity.agent-hooks = byEvent toAntigravity hooks;
      };
    };
}
