#!/bin/bash

set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
export PATH="$PATH:/usr/local/MacGPG2/bin:/opt/homebrew/bin:/usr/local/bin"
command -v gpg >/dev/null
command -v gpgconf >/dev/null

work=$(mktemp -d /tmp/SimpleGPG-tests.XXXXXXXX)
cleanup() {
    for home in "$work"/{alice,bob,app}; do
        [[ -d "$home" ]] || continue
        GNUPGHOME="$home" gpgconf --homedir "$home" --kill gpg-agent || true
    done
    cd /tmp
    find "$work" -depth -delete
}
trap cleanup EXIT
swiftc Sources/GPG.swift Tests/main.swift -o "$work/smoke"

cd "$work"
export HOME="$work" GNUPGHOME="$work/app"
unset GPG_AGENT_INFO GPG_TTY SSH_AUTH_SOCK
for home in alice bob app; do
    mkdir "$home"
    printf 'disable-dirmngr\nno-auto-key-retrieve\nno-auto-key-locate\n' > "$home/gpg.conf"
    printf 'pinentry-program /usr/bin/false\n' > "$home/gpg-agent.conf"
done

raw_gpg() {
    local home="$work/$1"
    shift
    GNUPGHOME="$home" gpg --homedir "$home" --batch --no-tty --quiet \
        --pinentry-mode loopback --passphrase '' "$@"
}
raw_gpg alice --quick-generate-key 'Alice 🚲 <alice@example.invalid>' future-default default 0
raw_gpg bob --quick-generate-key 'Bob <bob@example.invalid>' future-default default 0
raw_gpg alice --armor --export-secret-keys alice@example.invalid > private.asc
raw_gpg bob --armor --export bob@example.invalid > contact.asc

./smoke send
raw_gpg bob --decrypt outgoing.asc > received.txt
cmp original.txt received.txt
raw_gpg bob --import public.asc

raw_gpg bob --with-colons --list-secret-keys | awk -F: '$1 == "sec" { n++ } END { exit n != 1 }'
raw_gpg bob --armor --trust-model always --recipient alice@example.invalid --encrypt < received.txt > reply.asc
./smoke receive
echo 'SimpleGPG smoke test passed.'
