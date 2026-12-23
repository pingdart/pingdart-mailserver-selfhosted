#!/usr/bin/env bash
set -euo pipefail

# PingDart Mail Server — Self-Hosted Binary Installer
# Supports AlmaLinux/RHEL/Rocky 8-9 and Ubuntu 22.04/24.04 / Debian 12 (x86_64).

DOMAIN=""
HOSTNAME_FQDN=""
MYSQL_ROOT_PASS=""
NON_INTERACTIVE=false
INSTALL_DIR="/opt/pingdart-mailserver"
DATA_DIR="/var/lib/pingdart-mail"
BACKUP_DIR="/var/backups/pingdart"
LICENSE_DIR="/var/lib/pingdart/license"
CONFIG_DIR="/etc/pingdart"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --domain) DOMAIN="$2"; shift 2 ;;
    --hostname) HOSTNAME_FQDN="$2"; shift 2 ;;
    --mysql-root-pass) MYSQL_ROOT_PASS="$2"; shift 2 ;;
    --non-interactive) NON_INTERACTIVE=true; shift ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

if [[ $EUID -ne 0 ]]; then
  echo "Please run as root (e.g. sudo bash install.sh)" >&2
  exit 1
fi

OS_ID="$(. /etc/os-release 2>/dev/null && echo "${ID:-unknown}" || echo "unknown")"
ARCH="$(uname -m)"
echo "==> Host: $OS_ID ($ARCH)"
if [[ "$ARCH" != "x86_64" ]]; then
  echo "Error: Prebuilt binary requires x86_64 (detected $ARCH)." >&2
  exit 1
fi

echo "==> Installing system dependencies (nginx, redis, nodejs 22, mysql/mariadb)..."
if command -v dnf >/dev/null 2>&1; then
  dnf install -y -q curl git openssl nginx redis
  if ! command -v mysql >/dev/null 2>&1; then
    dnf install -y -q mariadb-server
    systemctl enable --now mariadb
  else
    systemctl enable --now mysqld 2>/dev/null || systemctl enable --now mariadb 2>/dev/null || true
  fi
  if ! command -v node >/dev/null 2>&1 || [[ "$(node -v | sed 's/v//' | cut -d. -f1)" -lt 20 ]]; then
    dnf module reset -y -q nodejs || true
    dnf module enable -y -q nodejs:22
    dnf install -y -q nodejs
  fi
  systemctl enable --now redis
elif command -v apt-get >/dev/null 2>&1; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq curl git openssl nginx mariadb-server redis-server
  if ! command -v node >/dev/null 2>&1 || [[ "$(node -v | sed 's/v//' | cut -d. -f1)" -lt 20 ]]; then
    curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
    apt-get install -y -qq nodejs
  fi
  systemctl enable --now mariadb redis-server
else
  echo "Unsupported OS package manager. Install nginx, redis, nodejs >= 20, and mysql/mariadb manually." >&2
  exit 1
fi

echo "==> Creating pingdart service user and directories..."
if ! id -u pingdart >/dev/null 2>&1; then
  useradd --system --home-dir "$INSTALL_DIR" --shell /usr/sbin/nologin pingdart
fi
mkdir -p "$INSTALL_DIR" "$DATA_DIR" "$BACKUP_DIR" "$LICENSE_DIR" "$CONFIG_DIR"

echo "==> Configuring MySQL database (mailforge_db)..."
MYSQL_AUTH_ARGS=()
if mysql -e "SELECT 1;" >/dev/null 2>&1; then
  MYSQL_AUTH_ARGS=()
elif [[ -n "$MYSQL_ROOT_PASS" ]]; then
  MYSQL_AUTH_ARGS=(-u root "-p${MYSQL_ROOT_PASS}")
else
  if [[ "$NON_INTERACTIVE" == true ]]; then
    echo "Error: MySQL root password required (--mysql-root-pass)." >&2
    exit 1
  fi
  read -rsp "Enter existing MySQL root password: " MYSQL_ROOT_PASS
  echo ""
  MYSQL_AUTH_ARGS=(-u root "-p${MYSQL_ROOT_PASS}")
fi

MYSQL_PASS="$(openssl rand -hex 20)"
mysql "${MYSQL_AUTH_ARGS[@]}" -e "CREATE DATABASE IF NOT EXISTS mailforge_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
mysql "${MYSQL_AUTH_ARGS[@]}" -e "CREATE USER IF NOT EXISTS 'mailforge'@'127.0.0.1' IDENTIFIED BY '${MYSQL_PASS}';"
mysql "${MYSQL_AUTH_ARGS[@]}" -e "ALTER USER 'mailforge'@'127.0.0.1' IDENTIFIED BY '${MYSQL_PASS}';"
mysql "${MYSQL_AUTH_ARGS[@]}" -e "GRANT ALL PRIVILEGES ON mailforge_db.* TO 'mailforge'@'127.0.0.1'; FLUSH PRIVILEGES;"

SCRIPT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "==> Applying SQL migrations..."
for sql in "$SCRIPT_ROOT"/migrations/*.sql; do
  mysql -h 127.0.0.1 -u mailforge "-p${MYSQL_PASS}" mailforge_db < "$sql" || true
done

echo "==> Installing PingDart binary and compiled Web UI to $INSTALL_DIR..."
rm -rf "$INSTALL_DIR/bin" "$INSTALL_DIR/ui" "$INSTALL_DIR/migrations"
cp -a "$SCRIPT_ROOT/bin" "$INSTALL_DIR/"
cp -a "$SCRIPT_ROOT/ui" "$INSTALL_DIR/"
cp -a "$SCRIPT_ROOT/migrations" "$INSTALL_DIR/"
chmod +x "$INSTALL_DIR/bin/mailforge"
chown -R pingdart:pingdart "$INSTALL_DIR" "$DATA_DIR" "$BACKUP_DIR" "$LICENSE_DIR"
chmod 750 "$DATA_DIR" "$BACKUP_DIR" "$LICENSE_DIR" "$CONFIG_DIR"

JWT_SECRET="$(openssl rand -hex 32)"
STORAGE_KEY="$(openssl rand -hex 24)"
MONITOR_SECRET="$(openssl rand -hex 24)"
PUBLIC_IP="$(curl -fsS --max-time 4 https://api.ipify.org 2>/dev/null || hostname -I | awk '{print $1}')"

if [[ ! -f "$CONFIG_DIR/mailserver.env" ]]; then
  cat > "$CONFIG_DIR/mailserver.env" <<ENV
APP_ENV=production
HTTP_HOST=127.0.0.1
HTTP_PORT=8080
RUST_API_URL=http://127.0.0.1:8080
NEXT_PUBLIC_APP_URL=http://${PUBLIC_IP}
DATABASE_URL=mysql://mailforge:${MYSQL_PASS}@127.0.0.1:3306/mailforge_db
REDIS_URL=redis://127.0.0.1:6379
JWT_SECRET=${JWT_SECRET}
STORAGE_ENCRYPTION_KEY=${STORAGE_KEY}
LOCAL_STORAGE_ROOT=${DATA_DIR}
PINGDART_LICENSE_DIR=${LICENSE_DIR}
PINGDART_UPDATE_REPO=pingdart/pingdart-mailserver-selfhosted
PUBLIC_IP=${PUBLIC_IP}
SERVER_HOSTNAME=${HOSTNAME_FQDN:-mail.${DOMAIN:-example.test}}
ACME_ENABLED=false
SMTP_PORT=25
SMTP_TLS_PORT=465
SMTP_SUBMISSION_PORT=587
IMAP_PORT=143
IMAP_TLS_PORT=993
POP3_PORT=110
POP3_TLS_PORT=995
PINGDART_MONITOR_SECRET=${MONITOR_SECRET}
ENV
  chown root:pingdart "$CONFIG_DIR/mailserver.env"
  chmod 640 "$CONFIG_DIR/mailserver.env"
fi

echo "==> Installing systemd services and Nginx reverse proxy..."
cp "$SCRIPT_ROOT/systemd/pingdart-api.service" /etc/systemd/system/pingdart-api.service
cp "$SCRIPT_ROOT/systemd/pingdart-ui.service" /etc/systemd/system/pingdart-ui.service
systemctl daemon-reload
systemctl enable --now pingdart-api pingdart-ui

if [[ -d /etc/nginx/conf.d ]]; then
  cp "$SCRIPT_ROOT/nginx/pingdart.conf" /etc/nginx/conf.d/pingdart.conf
  rm -f /etc/nginx/conf.d/default.conf /etc/nginx/sites-enabled/default 2>/dev/null || true
elif [[ -d /etc/nginx/sites-available ]]; then
  cp "$SCRIPT_ROOT/nginx/pingdart.conf" /etc/nginx/sites-available/pingdart.conf
  ln -sf /etc/nginx/sites-available/pingdart.conf /etc/nginx/sites-enabled/pingdart.conf
  rm -f /etc/nginx/sites-enabled/default
fi
nginx -t && systemctl enable --now nginx && systemctl reload nginx

if command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld; then
  echo "==> Opening HTTP, HTTPS, and mail ports in firewalld..."
  for svc in http https smtp smtps smtp-submission imap imaps pop3 pop3s; do
    firewall-cmd --permanent --add-service="$svc" >/dev/null 2>&1 || true
  done
  firewall-cmd --reload >/dev/null 2>&1 || true
elif command -v ufw >/dev/null 2>&1; then
  for p in 80 443 25 465 587 143 993 110 995; do
    ufw allow "$p"/tcp >/dev/null 2>&1 || true
  done
fi

echo ""
echo "=================================================================="
echo " PingDart Mail Server installed and auto-started!"
echo " Open Setup Wizard: http://${PUBLIC_IP}/setup"
echo " Service status:    systemctl status pingdart-api pingdart-ui nginx"
echo " Logs:              journalctl -u pingdart-api -f"
echo "=================================================================="
