#!/usr/bin/env bash

set -u

# Prepare ACME challenge directory for Let's Encrypt
mkdir -p /var/www/letsencrypt_challenges
chown www-data:www-data /var/www/letsencrypt_challenges

apt update
apt install -y \
  curl \
  gpg \
  gettext \
  stow \
  tree \
  build-essential \
  docker.io \
  docker-cli \
  certbot \
  openssh-server \
  sqlite3 \
  fzf

# Reload nginx after each certificate renewal
install -D -m 755 "$(dirname "$0")/../certs/hooks/reload-nginx.sh" \
  /etc/letsencrypt/renewal-hooks/deploy/reload-nginx.sh

"$(dirname "$0")/../programs/task.installer.sh"

"$(dirname "$0")/../programs/neovim.installer.sh"

# Initialize environment variable files for all services
"$(dirname "$0")/../env-init.sh"