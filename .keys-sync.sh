#!/bin/sh
# @file .keys-sync.sh
# @brief Copy the published, signed `allowed_signers` into `dot_config/git/allowed_signers`.
# @description The source of truth is https://ege.celikci.me/allowed_signers, generated from `src/_data/keys.ts` in the site repo.
# This fetches it with its `.sig`, verifies the signature against the copy already committed here, and only then overwrites it, so a new list must be signed by a key the old list trusts.
# chezmoi ignores dot-prefixed source files, so this script is never applied to a machine.
# Run it after a rotation is published, review `git diff`, commit, then `chezmoi apply` on every machine.
# @exitcode 0 The copy already matched, or now does.
# @exitcode 1 The download, the signature, or the principal was not as expected; nothing written.
set -eu

URL="${KEYS_URL:-https://ege.celikci.me/allowed_signers}"
PRINCIPAL="ege@celikci.me"
TARGET="$(dirname "$0")/dot_config/git/allowed_signers"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsS --max-time 30 -o "$tmp/new" "$URL"
curl -fsS --max-time 30 -o "$tmp/new.sig" "$URL.sig"

# Trust comes from the committed copy, not from the download: the new file must be signed by a key we already accept.
if ! ssh-keygen -Y verify -f "$TARGET" -I "$PRINCIPAL" -n "allowed signers" -s "$tmp/new.sig" <"$tmp/new"; then
  echo "✗ $URL is not signed by a key in $TARGET; nothing written" >&2
  exit 1
fi

if grep -vE '^#|^$' "$tmp/new" | grep -qv "^$PRINCIPAL "; then
  echo "✗ $URL lists someone other than $PRINCIPAL; nothing written" >&2
  exit 1
fi

if cmp -s "$tmp/new" "$TARGET"; then
  echo "✓ $TARGET already matches $URL"
else
  cat "$tmp/new" >"$TARGET"
  echo "✓ updated $TARGET from $URL; review with git diff"
fi
