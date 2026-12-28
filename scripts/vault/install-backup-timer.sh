#!/usr/bin/env bash
# Install and start the systemd timer that backs up Vaultwarden every day.
# Safe to run again: it replaces the units with the versions in this repo.
set -u

# shellcheck source=/dev/null
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../../lib-bash" && pwd)/header.sh"

UNIT_SOURCE="${SCRIPTS_DIR}/vault/systemd"
UNIT_DIR="/etc/systemd/system"

if [[ "$(id -u)" -ne 0 ]]; then
    log::error "Run as root on the server"
    exit 1
fi

sed "s|@PROJECT_ROOT@|${PROJECT_ROOT}|g" "${UNIT_SOURCE}/vault-backup.service" > "${UNIT_DIR}/vault-backup.service"
install -m 644 "${UNIT_SOURCE}/vault-backup.timer" "${UNIT_DIR}/vault-backup.timer"
chmod 644 "${UNIT_DIR}/vault-backup.service"

systemctl daemon-reload
systemctl enable --now vault-backup.timer
log::ok "Daily Vaultwarden backup is scheduled"
systemctl list-timers vault-backup.timer --no-pager
