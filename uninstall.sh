#!/usr/bin/env bash
set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "Please run as root" >&2
  exit 1
fi

systemctl disable --now pingdart-ui pingdart-api 2>/dev/null || true
rm -f /etc/systemd/system/pingdart-api.service /etc/systemd/system/pingdart-ui.service
rm -f /etc/nginx/conf.d/pingdart.conf /etc/nginx/sites-enabled/pingdart.conf /etc/nginx/sites-available/pingdart.conf
systemctl daemon-reload
systemctl reload nginx 2>/dev/null || true
rm -rf /opt/pingdart-mailserver
echo "PingDart Mail Server services removed. Data in /var/lib/pingdart-mail and /etc/pingdart preserved."
