_: {
  flake.modules.homeManager.mail =
    {
      config,
      lib,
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
    in
    lib.mkIf config.features.desktop {
      services.lys-accounts.accounts = map withIdentityName accounts;

      stubbe.keyring = lib.concatMap (
        account:
        map (protocol: {
          secret = secretName account;
          label = "lys-mail ${account.id} ${protocol}";
          attributes = {
            "xdg:schema" = "dev.stubbe.lys.Mail.Password";
            account = account.id;
            inherit protocol;
          };
        }) protocols
      ) accounts;
    };
}
