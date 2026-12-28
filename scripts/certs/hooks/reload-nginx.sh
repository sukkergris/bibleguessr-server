#!/usr/bin/env bash
# Certbot runs this after each successfully renewed certificate.
# Nginx keeps certificates in memory, so it must reload to use the new one.
set -u

DOCKER=/usr/bin/docker
CONTAINER="bibleguessr-production-nginx-1"

if [[ "$("$DOCKER" inspect -f '{{.State.Running}}' "$CONTAINER" 2>/dev/null)" != "true" ]]; then
  echo "reload-nginx: $CONTAINER is not running, nothing to reload"
  exit 0
fi

if ! "$DOCKER" exec "$CONTAINER" nginx -t; then
  echo "reload-nginx: nginx config test failed, not reloading" >&2
  exit 1
fi

if ! "$DOCKER" exec "$CONTAINER" nginx -s reload; then
  echo "reload-nginx: reload failed" >&2
  exit 1
fi

echo "reload-nginx: reloaded $CONTAINER"
