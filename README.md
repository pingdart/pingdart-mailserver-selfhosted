# PingDart Mail Server (Self-Hosted Distribution)

Pre-built self-hosted distribution of **PingDart Mail Server** (Rust `mailforge` Linux `x86_64` binary + compiled Next.js standalone Web UI).

## Supported OS
- AlmaLinux / Rocky / RHEL 8–9 (`x86_64`)
- Ubuntu 22.04 / 24.04 & Debian 12 (`x86_64`)

## Quick Install on Your Server

```bash
git clone https://github.com/pingdart/pingdart-mailserver-selfhosted.git /opt/pingdart-release
cd /opt/pingdart-release
sudo bash install.sh
```

If MySQL is already installed with a root password, pass it or enter it when prompted:

```bash
sudo bash install.sh --mysql-root-pass 'YOUR_MYSQL_ROOT_PASSWORD'
```

The installer will automatically:
1. Install `nginx`, `redis`, `nodejs 22`, and `mariadb` (if not already present).
2. Create the `mailforge_db` database and apply SQL migrations.
3. Generate unique per-server secrets in `/etc/pingdart/mailserver.env`.
4. Install and enable auto-start `systemd` services (`pingdart-api`, `pingdart-ui`, `nginx`).
5. Open HTTP/HTTPS and mail ports (`25, 465, 587, 143, 993, 110, 995`).

After installation, open **`http://YOUR_SERVER_IP/setup`** in your browser to complete the first-time setup wizard.

## Service Management

```bash
sudo systemctl status pingdart-api pingdart-ui nginx
sudo journalctl -u pingdart-api -f
sudo journalctl -u pingdart-ui -f
```

## Updating to a New Version

Whenever a new version is pushed to this repository, the **Admin -> Software updates** page automatically detects it from GitHub, or you can update from SSH with zero manual build steps:

```bash
cd /opt/pingdart-release
sudo bash update.sh
```
