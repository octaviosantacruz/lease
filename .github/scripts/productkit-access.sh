#!/usr/bin/env bash
# Configure read-only Git access to the private ProductKit module in CI.
# PRODUCTKIT_DEPLOY_KEY is a repository secret holding a read-only deploy key
# scoped to github.com/octaviosantacruz/productkit; it is never printed.
set -euo pipefail
if [[ -z "${PRODUCTKIT_DEPLOY_KEY:-}" ]]; then
  echo "PRODUCTKIT_DEPLOY_KEY secret is not set" >&2
  exit 1
fi
dir="${RUNNER_TEMP:-$(mktemp -d)}/productkit-ssh"
install -d -m 700 "$dir"
printf '%s\n' "$PRODUCTKIT_DEPLOY_KEY" > "$dir/id_ed25519"
chmod 600 "$dir/id_ed25519"
ssh-keyscan github.com > "$dir/known_hosts" 2>/dev/null
git config --global core.sshCommand "ssh -i $dir/id_ed25519 -o IdentitiesOnly=yes -o UserKnownHostsFile=$dir/known_hosts"
git config --global url."git@github.com:octaviosantacruz/productkit".insteadOf "https://github.com/octaviosantacruz/productkit"
