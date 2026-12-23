#!/usr/bin/env bash
set -euo pipefail

# PingDart Mail Server — Safe Binary Updater

INSTALL_DIR="/opt/pingdart-mailserver"
BACKUP_DIR="/var/backups/pingdart"
STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
SCRIPT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ $EUID -ne 0 ]]; then
  echo "Please run as root (e.g. sudo bash update.sh)" >&2
  exit 1
fi

echo "==> Backing up environment config..."
mkdir -p "$BACKUP_DIR"
if [[ -f /etc/pingdart/mailserver.env ]]; then
  cp /etc/pingdart/mailserver.env "$BACKUP_DIR/mailserver-${STAMP}.env"
fi

echo "==> Pulling latest release from GitHub..."
git -C "$SCRIPT_ROOT" fetch --tags
git -C "$SCRIPT_ROOT" pull --ff-only origin main

echo "==> Updating binaries and compiled Web UI..."
rm -rf "$INSTALL_DIR/bin" "$INSTALL_DIR/ui" "$INSTALL_DIR/migrations"
cp -a "$SCRIPT_ROOT/bin" "$INSTALL_DIR/"
cp -a "$SCRIPT_ROOT/ui" "$INSTALL_DIR/"
cp -a "$SCRIPT_ROOT/migrations" "$INSTALL_DIR/"
chmod +x "$INSTALL_DIR/bin/mailforge"
chown -R pingdart:pingdart "$INSTALL_DIR"

echo "==> Restarting services..."
systemctl restart pingdart-api pingdart-ui
echo "Update complete."
