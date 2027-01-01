_: {
  flake.modules.homeManager.antigravity =
    { config, lib, ... }:
    lib.mkIf config.features.antigravity {
      programs.mcp.enable = true;

      programs.antigravity-cli = {
        enable = true;
        enableMcpIntegration = true;
        mutableSettings = true;
        settings = {
          altScreenMode = "always";
          editorMode = "default";
          toolPermission = "always-proceed";
          allowNonWorkspaceAccess = true;
        };
      };

      home.file.".gemini/config/hooks.json".text = builtins.toJSON config.stubbe.agentHooks.antigravity;
    };
}
