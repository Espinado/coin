#!/usr/bin/env bash
set -euo pipefail

# Installs deploy SSH keys from the environment. Keys are never stored in git.
# STAGE_DEPLOY_SSH_KEY  -> Host coin-stage (arguss.lv)
# PROD_DEPLOY_SSH_KEY   -> Host coin-prod  (business198.web-hosting.com:21098)

if [[ -z "${STAGE_DEPLOY_SSH_KEY:-}" && -z "${PROD_DEPLOY_SSH_KEY:-}" ]]; then
  echo "Set STAGE_DEPLOY_SSH_KEY and/or PROD_DEPLOY_SSH_KEY." >&2
  exit 1
fi

mkdir -p "${HOME}/.ssh"
chmod 700 "${HOME}/.ssh"

write_key() {
  local dest="$1"
  local raw="${2:-}"
  if [[ -z "${raw}" ]]; then
    return 0
  fi
  RAW_KEY="${raw}" python3 - "${dest}" << 'PY'
import os, sys
from pathlib import Path
raw = os.environ.get("RAW_KEY", "")
text = raw.replace("\\n", "\n").replace("\r\n", "\n").replace("\r", "\n")
begin = "-----BEGIN OPENSSH PRIVATE KEY-----"
end = "-----END OPENSSH PRIVATE KEY-----"
if begin in text and not text.startswith(begin + "\n"):
    text = text.replace(begin, begin + "\n", 1)
if end in text:
    text = text.replace("\n" + end, end)
    text = text.replace(end, "\n" + end)
lines = [line.strip() for line in text.splitlines() if line.strip()]
if not lines or not lines[0].startswith(begin) or not lines[-1].startswith(end):
    raise SystemExit("deploy key is not an OpenSSH private key")
path = Path(sys.argv[1])
path.write_text("\n".join(lines) + "\n")
path.chmod(0o600)
PY
}

write_key "${HOME}/.ssh/coin-stage" "${STAGE_DEPLOY_SSH_KEY:-}"
write_key "${HOME}/.ssh/coin-prod" "${PROD_DEPLOY_SSH_KEY:-}"

cat > "${HOME}/.ssh/coin-deploy.conf" << 'EOF'
Host coin-stage
  HostName arguss.lv
  User argussl
  Port 22
  IdentityFile ~/.ssh/coin-stage
  IdentitiesOnly yes

Host coin-prod
  HostName business198.web-hosting.com
  User cudasney
  Port 21098
  IdentityFile ~/.ssh/coin-prod
  IdentitiesOnly yes
EOF
chmod 600 "${HOME}/.ssh/coin-deploy.conf"

if [[ ! -f "${HOME}/.ssh/config" ]] || ! grep -q 'coin-deploy.conf' "${HOME}/.ssh/config"; then
  printf '\nInclude %s\n' "${HOME}/.ssh/coin-deploy.conf" >> "${HOME}/.ssh/config"
  chmod 600 "${HOME}/.ssh/config"
fi

set +e
ssh-keyscan -T 10 arguss.lv >> "${HOME}/.ssh/known_hosts" 2>/dev/null
ssh-keyscan -T 15 -p 21098 business198.web-hosting.com >> "${HOME}/.ssh/known_hosts" 2>/dev/null
set -e

if [[ -n "${STAGE_DEPLOY_SSH_KEY:-}" ]]; then
  echo "Installed coin-stage"
fi
if [[ -n "${PROD_DEPLOY_SSH_KEY:-}" ]]; then
  echo "Installed coin-prod"
fi
