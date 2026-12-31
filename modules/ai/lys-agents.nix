_: {
  flake.modules.homeManager.lysAgents =
    {
      config,
      lib,
      ...
    }:
    let
      tools = "tools";
      vision = "vision";
      reasoning = "reasoning";

      withArgv =
        server:
        server
        // {
          command = lib.optional (server.command != null) server.command ++ server.args;
        };

      discovered = provider: { discover-models = true; } // provider;

      # `secret` is the file under secrets/ with the API key; the rest is lys's
      # own provider setting. The zai-coding-plan address takes the GLM coding
      # subscription; the pay-per-token API on the same host refuses its token.
      # One OpenCode token authorises both of its gateways.
      providers = {
        anthropic = {
          secret = "anthropic-api-token";
          settings = discovered { type = "anthropic"; };
        };
        openai = {
          secret = "openai-token";
          settings = discovered { type = "openai"; };
        };
        zai-coding-plan = {
          secret = "z-ai-token";
          settings = discovered {
            type = "openai-compat";
            base-url = "https://api.z.ai/api/coding/paas/v4";
          };
        };
        opencode = {
          secret = "opencode-api-token";
          settings = discovered {
            type = "openai-compat";
            base-url = "https://opencode.ai/inference/openai/v1";
          };
        };
        opencode-go = {
          secret = "opencode-api-token";
          settings = discovered {
            type = "openai-compat";
            base-url = "https://opencode.ai/inference/go/openai/v1";
          };
        };
        # The gateway's HTTP/2 path answers 413 to any body over about 64 KB;
        # HTTP/1.1 takes the whole context. /v1/models also lists an embedding
        # model that cannot chat, so the models are named here.
        corti = {
          secret = "cortiai-token";
          settings = {
            type = "openai-compat";
            base-url = "https://ai.eu.corti.app/v1";
            http1-only = true;
            models =
              let
                model = context-limit: capabilities: id: { inherit id context-limit capabilities; };
                large = model 262144;
                tiny = model 32768 [ ];
              in
              [
                (large [ tools reasoning ] "corti-s1")
                (large [ tools ] "corti-s1-instant")
                (large [ tools vision reasoning ] "corti-s1-mini")
                (large [ tools vision ] "corti-s1-mini-instant")
                (tiny "corti-s1-tiny")
                (tiny "corti-s1-tiny-instant")
              ];
          };
        };
        # Only the -contributor models: the same ones at about a twelfth of the
        # price, for letting Meta train on the traffic and 60 requests a minute.
        meta = {
          secret = "meta-muse-spark-api-token";
          settings = {
            type = "openai-compat";
            base-url = "https://api.meta.ai/v1";
            models =
              map
                (version: {
                  id = "muse-spark-${version}-contributor";
                  context-limit = 1048576;
                  capabilities = [
                    tools
                    vision
                    reasoning
                  ];
                })
                [
                  "1.3"
                  "1.2"
                ];
          };
        };
      };
    in
    lib.mkIf config.features.lys {
      stubbe.keyring = lib.mapAttrsToList (provider: { secret, ... }: {
        inherit secret;
        label = "lys-shell AI: ${provider}";
        attributes = {
          "xdg:schema" = "dev.stubbe.lys.Launcher.AI";
          inherit provider;
        };
      }) providers;

      programs.lys-shell.settings = {
        launcher.search.ai.providers = lib.mapAttrs (_: provider: provider.settings) providers;

        agents = {
          model = "anthropic/claude-opus-5-6";
          effort = "medium";
          small-model = "anthropic/claude-haiku-5-5";
          small-effort = "low";
          max-output = 128000;
          approvals = "never";
          hooks = config.stubbe.agentHooks.lys;
          language-servers = config.stubbe.lsp.clients.lys;
          mcp-servers = lib.mapAttrs (
            _: server:
            lib.hm.mcp.transformMcpServer {
              inherit server;
              exclude = [ "args" ];
              extraTransforms = [ withArgv ];
            }
          ) config.programs.mcp.servers;
        };
      };
    };
}
