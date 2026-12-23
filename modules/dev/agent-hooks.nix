{ referenceHome, ... }:
{
  perSystem =
    { lib, pkgs, ... }:
    let
      shellHook =
        event: (lib.head (lib.head referenceHome.stubbe.agentHooks.claude.${event}).hooks).command;

      removals = {
        denied = [
          "rm -rf $a/$b"
          "rm -rf \"$a/$b\""
          "rm -rf \"$a\"/\"$b\""
          "rm -rf \${a}/\${b}"
          "rm -rf /tmp/x $a/$b"
          "rmdir $a/$b"
          "sudo rm -rf $a/"
          "for b in x; do rm -rf $a/$b; done"
          "rm -rf $a/*"
          "rm -rf /*"
        ];
        allowed = [
          "rm -rf \${a:?}/$b"
          "rm -rf \"\${a:?}/\${b:?}\""
          "rm -rf \"$a\""
          "rm -rf $a/idx"
          "rm -rf /tmp/x/$b"
          "rm -f /tmp/x; echo $a/$b"
          "ls $a/$b"
        ];
      };

      prompts = [
        {
          permission_mode = "bypassPermissions";
          tool_name = "Bash";
          tool_input = {
            command = "rm -rf /home";
          };
          behavior = "deny";
        }
        {
          permission_mode = "default";
          tool_name = "Bash";
          tool_input = {
            command = "rm -rf /home";
          };
          behavior = "";
        }
        {
          permission_mode = "bypassPermissions";
          tool_name = "Bash";
          tool_input = {
            command = "git push";
          };
          behavior = "deny";
        }
        {
          permission_mode = "bypassPermissions";
          tool_name = "mcp__mail__send";
          tool_input = {
            to = "someone";
          };
          behavior = "deny";
        }
        {
          permission_mode = "bypassPermissions";
          tool_name = "AskUserQuestion";
          tool_input = {
            questions = [ ];
          };
          behavior = "";
        }
        {
          permission_mode = "bypassPermissions";
          tool_name = "ExitPlanMode";
          tool_input = {
            plan = "";
          };
          behavior = "";
        }
      ];
    in
    {
      checks.agent-hooks = pkgs.stubbe.check {
        name = "agent-hooks";
        timeout = 60;
        nativeBuildInputs = [ pkgs.jq ];
        env = {
          removals = builtins.toJSON removals;
          prompts = builtins.toJSON prompts;
        };
        text = ''
          expect_guard() {
            local expected=$1 command status
            while IFS= read -r command; do
              status=0
              jq -n --arg command "$command" '{tool_input: {$command}}' | ${shellHook "PreToolUse"} 2>/dev/null || status=$?
              [[ $status -eq $expected ]] ||
                { echo "checks.agent-hooks: guard exited $status, expected $expected: $command" >&2; exit 1; }
            done < <(jq -r --arg verdict "$2" '.[$verdict][]' <<<"$removals")
          }
          expect_guard 2 denied
          expect_guard 0 allowed

          while IFS= read -r prompt; do
            behavior=$(jq '.hook_event_name = "PermissionRequest"' <<<"$prompt" |
              ${shellHook "PermissionRequest"} | jq -r '.hookSpecificOutput.decision.behavior')
            [[ "$behavior" == "$(jq -r .behavior <<<"$prompt")" ]] ||
              { echo "checks.agent-hooks: prompt hook answered '$behavior': $prompt" >&2; exit 1; }
          done < <(jq -c '.[]' <<<"$prompts")
          touch "$out"
        '';
      };
    };
}
