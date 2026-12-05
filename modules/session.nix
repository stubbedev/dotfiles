{ inputs, ... }:
{
  flake.modules.homeManager.session =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      c = pkgs.stubbe.withHash;

      onAndroid = config.host.platform == "android";

      # nix-on-droid generates /etc from the store with no certificates in
      # it, so Android points at nixpkgs' bundle. On NixOS the OS store wins
      # deliberately: it is the only one srv's mkcert CA is seeded into.
      tls =
        if onAndroid then
          {
            dir = "${pkgs.cacert}/etc/ssl/certs";
            file = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
          }
        else
          {
            dir = "/etc/ssl/certs";
            file = "/etc/ssl/certs/ca-certificates.crt";
          };

      dataDirs = [
        "${config.home.profileDirectory}/share"
        "/nix/var/nix/profiles/default/share"
      ];
    in
    {
      home.sessionVariables = {
        NIXPKGS_ALLOW_UNFREE = "1";
        NIXPKGS_ALLOW_INSECURE = "1";

        NIX_PATH = "nixpkgs=${inputs.nixpkgs}";

        XDG_DATA_DIRS = lib.mkForce "${lib.concatStringsSep ":" dataDirs}:$XDG_DATA_DIRS";

        MANPAGER = "sh -c '${lib.getExe' pkgs.util-linux "col"} -bx | ${lib.getExe pkgs.bat} -l man -p'";
        MANROFFOPT = "-c";
        PAGER = "${pkgs.more}/bin/more";

        NODE_USE_SYSTEM_CA = "1";
        # The OS trust store, not `pkgs.cacert`: that bundle holds only public
        # roots and cannot learn the mkcert CA, so srv-served https sites fail
        # with "unable to get local issuer certificate".
        SSL_CERT_FILE = tls.file;
        SSL_CERT_DIR = tls.dir;

        # Silences harmless but noisy VA-API probe failures (Electron bundles an
        # old libva; the 32-bit driver is the wrong ELF class). Mutes ALL libva
        # errors, so raise it when debugging video acceleration.
        LIBVA_MESSAGING_LEVEL = lib.mkIf config.features.desktop "0";

        STARSHIP_LOG = "error";
      };

      programs.starship = {
        enable = true;
        enableZshIntegration = false;
        settings = {
          command_timeout = 100;
          nix_shell.symbol = " ";
          git_status.use_git_executable = true;
        };
      };

      # Binding tab costs fzf its default multi-select toggle, which moves to
      # ctrl-space. Shell completion is unaffected: fzf-tab blanks
      # FZF_DEFAULT_OPTS for its own invocation. Ctrl-R and Alt-C stay unbound
      # for atuin and the launchers.
      programs.fzf = {
        enable = true;
        colors = {
          bg = "-1";
          "bg+" = "-1";
          fg = c.text;
          "fg+" = c.text;
          hl = c.red;
          "hl+" = c.red;
          header = c.red;
          info = c.mauve;
          marker = c.lavender;
          pointer = c.rosewater;
          prompt = c.mauve;
          spinner = c.rosewater;
          "selected-bg" = "-1";
          "selected-fg" = c.lavender;
          "current-fg" = c.mauve;
        };
        defaultOptions = [
          "--multi"
          "--bind 'tab:execute-silent(printf %s {} | cut -f1 | clip)+abort'"
          "--bind 'ctrl-space:toggle'"
        ];
        fileWidget.options = [
          "--walker-skip .git,node_modules,target"
          "--preview '[[ -f {} ]] && bat -n --color=always {} || ls -lhA --color=always {}'"
          "--bind 'ctrl-/:change-preview-window(down|hidden|)'"
        ];
        historyWidget.command = "";
        changeDirWidget.command = "";
      };
    };
}
