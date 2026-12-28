#!/usr/bin/env bash
# Run on your own machine: copy the Vaultwarden backups you do not have yet
# from the server. Never deletes anything, neither here nor on the server.
#
# Usage: scripts/vault/fetch-backup.sh [ssh-host]
#
# ssh-host is anything ssh accepts, including an alias from ~/.ssh/config.
# Default: VAULT_BACKUP_HOST, or root@vault.kforkode.dk.
# Override the local folder with VAULT_BACKUP_LOCAL_DIR.
#
# The archives are not encrypted and hold secrets: keep them on an encrypted disk.
set -u

# shellcheck source=/dev/null
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../lib-bash" && pwd)/header.sh"

umask 077

HOST="${1:-${VAULT_BACKUP_HOST:-root@vault.kforkode.dk}}"
REMOTE_DIR="/root/backups/vaultwarden"
LOCAL_DIR="${VAULT_BACKUP_LOCAL_DIR:-${HOME}/backups/vaultwarden}"

for tool in ssh scp sha256sum; do
    command -v "$tool" >/dev/null || { log::error "$tool is not installed"; exit 1; }
done

if ! LISTING="$(ssh -- "$HOST" "cd '${REMOTE_DIR}' && sha256sum vaultwarden-*.tar.gz")"; then
    log::error "Cannot list ${REMOTE_DIR} on ${HOST}"
    exit 1
fi

mkdir -p "$LOCAL_DIR"

missing=()
checksums=""
while read -r sum name; do
    if [[ ! "$name" =~ ^vaultwarden-[0-9]{8}T[0-9]{6}Z\.tar\.gz$ ]]; then
        log::warn "Skipping unexpected file name: ${name}"
        continue
    fi
    [[ -e "${LOCAL_DIR}/${name}" ]] && continue
    missing+=("${HOST}:${REMOTE_DIR}/${name}")
    checksums+="${sum}  ${name}"$'\n'
done <<< "$LISTING"

if [[ ${#missing[@]} -eq 0 ]]; then
    log::ok "Already up to date: ${LOCAL_DIR}"
    exit 0
fi

# Download to a temporary folder, so a broken transfer never looks like a backup.
WORK_DIR="$(mktemp -d "${LOCAL_DIR}/.tmp.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT

log::info "Fetching ${#missing[@]} backup(s) from ${HOST}"
scp -- "${missing[@]}" "$WORK_DIR/"

if ! (cd "$WORK_DIR" && sha256sum --quiet -c - <<< "${checksums%$'\n'}"); then
    log::error "Checksum mismatch, nothing was saved"
    exit 1
fi

mv -- "$WORK_DIR"/vaultwarden-*.tar.gz "$LOCAL_DIR/"
log::ok "Fetched and verified ${#missing[@]} backup(s): ${LOCAL_DIR}"
