#!/usr/bin/env bash
# Back up Vaultwarden to a single tar.gz without stopping it.
#
# The archive holds the database, attachments, sends, the RSA key and
# vaultwarden.env, so treat it as a secret. Nothing is ever deleted.
#
# Override the destination with VAULT_BACKUP_DIR.
set -u

# shellcheck source=/dev/null
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../lib-bash" && pwd)/header.sh"

umask 077

CONTAINER="bibleguessr-production-vaultwarden-1"
BACKUP_DIR="${VAULT_BACKUP_DIR:-/root/backups/vaultwarden}"
ENV_FILE="${PROJECT_ROOT}/env/vaultwarden/vaultwarden.env"

for tool in docker sqlite3 tar; do
    command -v "$tool" >/dev/null || { log::error "$tool is not installed"; exit 1; }
done

DATA_DIR="$(docker inspect -f '{{range .Mounts}}{{if eq .Destination "/data"}}{{.Source}}{{end}}{{end}}' "$CONTAINER")"
if [[ ! -r "${DATA_DIR}/db.sqlite3" ]]; then
    log::error "Cannot read ${DATA_DIR}/db.sqlite3 (run as root on the server)"
    exit 1
fi

mkdir -p "$BACKUP_DIR"
WORK_DIR="$(mktemp -d "${BACKUP_DIR}/.tmp.XXXXXX")"
trap 'rm -rf "$WORK_DIR"' EXIT
mkdir "${WORK_DIR}/data"

# SQLite's own backup command gives a consistent copy while Vaultwarden writes.
# A plain cp could catch the database in the middle of a write.
sqlite3 -cmd '.timeout 10000' "${DATA_DIR}/db.sqlite3" ".backup '${WORK_DIR}/data/db.sqlite3'"

# Everything else, except the database files and what Vaultwarden recreates.
tar -C "$DATA_DIR" --exclude='./db.sqlite3*' --exclude='./icon_cache' --exclude='./tmp' -cf - . |
    tar -C "${WORK_DIR}/data" -xf -

if [[ -f "$ENV_FILE" ]]; then
    cp "$ENV_FILE" "${WORK_DIR}/vaultwarden.env"
else
    log::warn "${ENV_FILE} not found, not included"
fi
docker exec "$CONTAINER" /vaultwarden --version > "${WORK_DIR}/version.txt"

ARCHIVE="${BACKUP_DIR}/vaultwarden-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"
tar -C "$WORK_DIR" -czf "${WORK_DIR}.tar.gz" . || { rm -f "${WORK_DIR}.tar.gz"; exit 1; }

# Verify what was actually written, not the working copy.
mkdir "${WORK_DIR}/verify"
tar -C "${WORK_DIR}/verify" -xzf "${WORK_DIR}.tar.gz"
CHECK="$(sqlite3 "${WORK_DIR}/verify/data/db.sqlite3" 'PRAGMA integrity_check;')"
if [[ "$CHECK" != "ok" ]]; then
    rm -f "${WORK_DIR}.tar.gz"
    log::error "Database integrity check failed: ${CHECK}"
    exit 1
fi
COUNT="$(sqlite3 "${WORK_DIR}/verify/data/db.sqlite3" 'SELECT count(*) FROM ciphers;')"

mv "${WORK_DIR}.tar.gz" "$ARCHIVE"
log::ok "Backup verified (${COUNT} vault items): ${ARCHIVE}"
