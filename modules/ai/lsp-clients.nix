# The language server inventory of the coding agents: one list of servers, a
# renderer for each agent.
_: {
  flake.modules.homeManager.lspClients =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      # Neutral shape per server: `languages` maps a file extension (sans dot)
      # to the LSP language id -- both agents take the pair with the dot.
      servers = {
        tsc = {
          command = lib.getExe pkgs.typescript;
          args = [
            "--lsp"
            "--stdio"
          ];
          languages = {
            ts = "typescript";
            mts = "typescript";
            cts = "typescript";
            tsx = "typescriptreact";
            js = "javascript";
            mjs = "javascript";
            cjs = "javascript";
            jsx = "javascriptreact";
          };
        };

        tusk-php = {
          command = lib.getExe pkgs.tusk-php;
          args = [
            "--transport"
            "stdio"
          ];
          languages.php = "php";
        };

        lua_ls = {
          command = lib.getExe' pkgs.lua-language-server "lua-language-server";
          languages.lua = "lua";
          settings.Lua = {
            runtime.version = "LuaJIT";
            diagnostics.globals = [ "vim" ];
            workspace.checkThirdParty = false;
            telemetry.enable = false;
          };
        };

        shell_lsp = {
          command = lib.getExe pkgs.shell-lsp;
          languages = {
            sh = "sh";
            bash = "bash";
            bats = "bats";
            zsh = "zsh";
            ksh = "ksh";
            dash = "dash";
            mk = "makefile";
            mak = "makefile";
            just = "just";
            dockerfile = "dockerfile";
            containerfile = "dockerfile";
            nix = "nix";
            hcl = "hcl";
          };
          fileNames = {
            Makefile = "makefile";
            GNUmakefile = "makefile";
            makefile = "makefile";
            justfile = "just";
            Justfile = "just";
            Dockerfile = "dockerfile";
            Containerfile = "dockerfile";
          };
          settings.shellLsp.nix.evaluate = true;
        };

        superhtml = {
          command = lib.getExe' pkgs.superhtml "superhtml";
          args = [ "lsp" ];
          languages.html = "html";
        };

        biome = {
          command = lib.getExe' pkgs.biome "biome";
          args = [ "lsp-proxy" ];
          languages = {
            css = "css";
            json = "json";
            jsonc = "jsonc";
          };
        };

        yayamlls = {
          command = lib.getExe' pkgs.yayamlls "yayamlls";
          languages = {
            yaml = "yaml";
            yml = "yaml";
          };
        };

        taplo = {
          command = lib.getExe' pkgs.taplo "taplo";
          args = [
            "lsp"
            "stdio"
          ];
          languages.toml = "toml";
        };

      };

      # Two of lys-agents' own servers go by other names there, and ours take
      # their place. Commands are store paths: the agents run without nvim's
      # wrapper PATH.
      lysNames = {
        tsc = "typescript-language-server";
        lua_ls = "lua-language-server";
        shell_lsp = "shell-lsp";
      };

      toLys =
        name: s:
        lib.nameValuePair (lysNames.${name} or name) (
          {
            command = [ s.command ] ++ s.args or [ ];
            languages = byExtension s // s.fileNames or { };
          }
          // lib.optionalAttrs (s ? settings) { inherit (s) settings; }
        );

      byExtension = s: lib.mapAttrs' (ext: lib.nameValuePair ".${ext}") s.languages;

      # Claude's plugin `.lsp.json` dialect: extensions only, keyed with the
      # dot, so `fileNames` has no equivalent there.
      toClaude =
        _: s:
        {
          inherit (s) command;
          extensionToLanguage = byExtension s;
        }
        // lib.optionalAttrs (s ? args) { inherit (s) args; }
        // lib.optionalAttrs (s ? settings) { inherit (s) settings; };

      claudeServers = [ "shell_lsp" ];
    in
    {
      options.stubbe.lsp.clients = lib.mkOption {
        type = lib.types.raw;
        internal = true;
        description = "lys-agents' `languageServers` option and Claude's `.lsp.json`, rendered from the shared inventory.";
      };

      config.stubbe.lsp.clients =
        lib.optionalAttrs config.features.lys { lys = lib.mapAttrs' toLys servers; }
        // lib.optionalAttrs config.features.claudeCode {
          claude = lib.mapAttrs toClaude (lib.getAttrs claudeServers servers);
        };
    };
}
