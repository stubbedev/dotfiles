{ self, referenceHome, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      checks = {
        # Every file is wrapped for exactly the recipients .sops.yaml lists,
        # and a post-quantum recipient really got a post-quantum stanza.
        secrets-recipients = pkgs.stubbe.check {
          name = "secrets-recipients";
          nativeBuildInputs = [
            pkgs.jq
            pkgs.yq-go
          ];
          text = ''
            recipients=$(yq -o json '[.creation_rules[].key_groups[].age[]]' ${self}/.sops.yaml)
            jq -r --argjson trusted "$recipients" '
              def stanzas:
                split("\n") | map(select(startswith("-----") | not)) | add | @base64d
                | split("\n---")[0] | [scan("(?:^|\n)-> ([^ \n]+)")[0]];
              def expected:
                if startswith("age1pq1") then "mlkem768x25519" else "X25519" end;
              (input_filename | sub(".*/"; "secrets/")) as $file
              | ([.sops.age[].recipient] | sort) as $wrapped
              | (select($wrapped != ($trusted | sort))
                 | "\($file): recipients differ from .sops.yaml, run sops updatekeys on it"),
                (.sops.age[]
                 | select((.enc | stanzas) != [.recipient | expected])
                 | "\($file): \(.recipient[:16]) is wrapped with \(.enc | stanzas), want \(.recipient | expected)")
            ' ${self}/secrets/* > problems
            if [ -s problems ]; then
              cat problems >&2
              exit 1
            fi
            touch "$out"
          '';
        };

        age-identity = pkgs.stubbe.check {
          name = "age-identity";
          nativeBuildInputs = [
            pkgs.age
            pkgs.jq
            pkgs.openssh
            pkgs.sops
            pkgs.ssh-to-age
            pkgs.stubbe.ageIdentity
            referenceHome.sops.package
          ];
          text = ''
            fail() {
              echo "checks.age-identity: $*" >&2
              exit 1
            }

            expect_identity() {
              [ "$(stat -c %a "$1")" = 600 ] || fail "$1 is not private"
              [ "$(stat -c %a "$1.pub")" = 644 ] || fail "$1.pub is not readable"
              [[ "$(<"$1.pub")" == age1pq1* ]] || fail "$1.pub is not a post-quantum recipient"
              [ "$(<"$1.pub")" = "$(age-keygen -y "$1")" ] || fail "$1.pub does not belong to $1"
            }

            key=$PWD/state/sops-nix/key.txt
            age-identity "$key"
            expect_identity "$key"
            [ "$(ls -A state/sops-nix)" = $'key.txt\nkey.txt.pub' ] || fail "temporary files left behind"

            cp "$key" generated
            chmod 0644 "$key"
            rm "$key.pub"
            age-identity "$key"
            expect_identity "$key"
            cmp "$key" generated || fail "an existing identity was replaced"

            interrupted=$PWD/interrupted/key.txt
            if (ulimit -f 0; age-identity "$interrupted"); then
              fail "a write past the file size limit succeeded"
            fi
            [ ! -e "$interrupted" ] || fail "an interrupted run left an identity behind"
            age-identity "$interrupted"
            expect_identity "$interrupted"

            head -c 200 generated > truncated
            cp truncated damaged
            if age-identity "$PWD/damaged"; then
              fail "a damaged identity was accepted"
            fi
            cmp damaged truncated || fail "a damaged identity was overwritten"

            ssh-keygen -q -t ed25519 -N "" -f ssh_key
            export XDG_RUNTIME_DIR=$PWD/runtime
            mkdir "$XDG_RUNTIME_DIR"
            expect_decrypts_for() {
              local source=$1 recipient=$2
              printf 'for %s' "$source" |
                sops --config /dev/null --encrypt --age "$recipient" --input-type binary --output-type json /dev/stdin > "$source.sops"
              jq -n --arg source "$source" --arg dir "$PWD" --arg keyFile "$key" '{
                secrets: [{
                  name: $source, key: $source, format: "binary", mode: "0400",
                  path: "\($dir)/secrets/\($source)", sopsFile: "\($dir)/\($source).sops"
                }],
                templates: [],
                secretsMountPoint: "%r/secrets.d",
                symlinkPath: "\($dir)/secrets",
                keepGenerations: 1,
                ageKeyFile: $keyFile,
                ageSshKeyPaths: ["\($dir)/ssh_key"],
                userMode: true,
                logging: { keyImport: false, secretChanges: false }
              }' > "$source.json"
              sops-install-secrets -ignore-passwd "$source.json"
              [ "$(<"secrets/$source")" = "for $source" ] || fail "sops-nix did not decrypt for the $source recipient"
            }
            expect_decrypts_for identity "$(<"$key.pub")"
            expect_decrypts_for ssh "$(ssh-to-age -i ssh_key.pub)"

            touch "$out"
          '';
        };
      };
    };
}
