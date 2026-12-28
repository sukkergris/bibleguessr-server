#!/usr/bin/env bash
# Task (Go-Task) installer for Linux on ARM64 (server) and AMD64 (local devcontainer)
set -u

# shellcheck source=/dev/null
source "$(dirname -- "${BASH_SOURCE[0]}")/../../lib-bash/header.sh"

TASK_VERSION="v3.55.0"  # Update to latest if needed

case "$(uname -m)" in
  aarch64 | arm64) ARCH="arm64" ;;
  x86_64 | amd64) ARCH="amd64" ;;
  *) log::error "Unsupported architecture: $(uname -m)"; exit 1 ;;
esac

# `task --version` prints the version without the leading "v"
if task --version 2>/dev/null | grep -qF "${TASK_VERSION#v}"; then
  log::info "Task ${TASK_VERSION} already installed, skipping."
  exit 0
fi

TASK_URL="https://github.com/go-task/task/releases/download/${TASK_VERSION}/task_linux_${ARCH}.tar.gz"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

log::info "Installing Task from ${TASK_URL}"
curl -fsSL -o "${TMP_DIR}/task.tar.gz" "$TASK_URL"
tar -xzf "${TMP_DIR}/task.tar.gz" -C "$TMP_DIR" task
sudo install -m 755 "${TMP_DIR}/task" /usr/local/bin/task

# Verify installation
task --version
