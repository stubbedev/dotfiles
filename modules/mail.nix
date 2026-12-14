_: {
  flake.modules.homeManager.mail =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      realName = "Alexander Bugge Stage";

      secretName = account: "mail-${account.id}";

      protocols = [
        "imap"
        "smtp"
      ];

      accounts = [
        {
          id = "kontainer";
          identity.address = "abs@kontainer.com";
          imap.host = "ex.konformit.com";
          smtp = {
            host = "ex.konformit.com";
            security = "starttls";
          };
          sent = "Sent";
          drafts = "Drafts";
          archive = "Archive";
          trash = "Deleted Items";
        }
        {
          id = "gmail";
          identity.address = "alexander.bugge.stage@gmail.com";
          imap.host = "imap.gmail.com";
          smtp.host = "smtp.gmail.com";
          sent = "[Gmail]/Sent Mail";
          drafts = "[Gmail]/Drafts";
          archive = "[Gmail]/All Mail";
          trash = "[Gmail]/Bin";
        }
        {
          id = "stubbe";
          identity.address = "abs@stubbe.dev";
          aliases = map (address: { inherit address; }) [
            "hello@stubbe.dev"
            "admin@stubbe.dev"
          ];
          imap = {
            host = "mail.stubbe.dev";
            username = "admin@stubbe.dev";
          };
          smtp = {
            host = "mail.stubbe.dev";
            username = "admin@stubbe.dev";
          };
          sent = "Sent Items";
          drafts = "Drafts";
          archive = "Archive";
          trash = "Deleted Items";
        }
      ];

      withIdentityName =
        account:
        lib.recursiveUpdate account {
          name = lib.toSentenceCase account.id;
          identity.name = realName;
          aliases = map (alias: alias // { name = realName; }) (account.aliases or [ ]);
        };

      storePasswords = pkgs.stubbe.bashApp {
        name = "lys-mail-store-passwords";
        runtimeInputs = [ pkgs.libsecret ];
        text = lib.concatMapStrings (
          account:
          lib.concatMapStrings (protocol: ''
            IFS= read -r password < ${lib.escapeShellArg config.sops.secrets.${secretName account}.path}
            printf '%s' "$password" | secret-tool store \
              --label=${lib.escapeShellArg "lys-mail ${account.id} ${protocol}"} \
              xdg:schema dev.stubbe.lys.Mail.Password \
              account ${lib.escapeShellArg account.id} \
              protocol ${protocol}
          '') protocols
        ) accounts;
      };
    in
    lib.mkIf config.features.desktop {
      sops.secrets = lib.listToAttrs (
        map (
          account: lib.nameValuePair (secretName account) (pkgs.stubbe.secret { name = secretName account; })
        ) accounts
      );

      services.lys-mail.accounts = map withIdentityName accounts;

      systemd.user.services.lys-mail-passwords = {
        Unit = {
          Description = "Store the mail passwords from sops in the Secret Service for lys-mail";
          After = [ "sops-nix.service" ];
          Wants = [ "sops-nix.service" ];
          Before = [ "lys-mail.service" ];
        };
        Service = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = lib.getExe storePasswords;
        };
        Install.WantedBy = [ "lys-mail.service" ];
      };
    };
}
