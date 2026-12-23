#!/usr/bin/env bash
# ------------------------------------------------------------------
# setup.sh - Reproducible setup of the Company Infrastructure
# Management project; tested on Ubuntu 26.04.1 LTS on WSL2 with systemd enabled.
# Usage:    sudo ./setup.sh
# Optional: sudo SKIP_FIREWALL=1 ./setup.sh   (skip UFW configuration)
#
# Safe to run more than once: existing users, folders, the virtual
# environment, the secret key and firewall rules are kept; files are
# only redeployed when they changed.
# ------------------------------------------------------------------
set -Eeuo pipefail

# ---- Settings ----
APP_USER="companyapp"
APP_DIR="/opt/company-infrastructure-management"
LOG_DIR="/var/log/company-app"
ENV_DIR="/etc/company-app"
ENV_FILE="${ENV_DIR}/company-app.env"
SERVICE_NAME="company-app"
SKIP_FIREWALL="${SKIP_FIREWALL:-0}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHANGED=0
LAST_CHANGED=0
FAILURES=0

# ---- Helpers ----
step() { printf '\n==> %s\n' "$*"; }
ok()   { printf '    [ OK ] %s\n' "$*"; }
warn() { printf '    [WARN] %s\n' "$*" >&2; }
die()  { printf '    [FAIL] %s\n' "$*" >&2; exit 1; }
trap 'printf "\n[FAIL] setup.sh stopped at line %s (command: %s)\n" "$LINENO" "$BASH_COMMAND" >&2' ERR

# Run a command as the service user (HOME points to the app directory)
as_app() {
  runuser -u "$APP_USER" -- env HOME="$APP_DIR" PIP_DISABLE_PIP_VERSION_CHECK=1 "$@"
}

# Copy a file only when it is new or different; fix mode and owner always
install_file() {
  local src="$1" dst="$2" mode="$3" owner="$4" group="$5"
  LAST_CHANGED=0
  if [ ! -f "$dst" ] || ! cmp -s "$src" "$dst"; then
    install -m "$mode" -o "$owner" -g "$group" "$src" "$dst"
    LAST_CHANGED=1
    CHANGED=1
  else
    chmod "$mode" "$dst"
    chown "$owner:$group" "$dst"
  fi
}

# Run one verification and count failures
check() {
  local description="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    ok "$description"
  else
    warn "FAILED: $description"
    FAILURES=$((FAILURES + 1))
  fi
}

# ---- Pre-flight checks ----
[ "$(id -u)" -eq 0 ] || die "Run as root:  sudo ./setup.sh"

OS_ID="$( . /etc/os-release && echo "${ID:-unknown}" )"
[ "$OS_ID" = "ubuntu" ] || warn "This script is written for Ubuntu (found: ${OS_ID})"

[ "$(ps -p 1 -o comm= | tr -d ' ')" = "systemd" ] \
  || die "systemd is not running (on WSL enable it in /etc/wsl.conf and run: wsl --shutdown)"

for required in app.py requirements.txt setup.sh \
                scripts/monitor.sh \
                config/company-app.conf \
                config/company-app-monitor.cron \
                config/company-app.env.example \
                systemd/company-app.service; do
  [ -f "${SCRIPT_DIR}/${required}" ] || die "Missing repository file: ${required}"
done

# ---- Step 1: packages ----
step "Step 1/11: Updating package index and installing packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq python3 python3-venv python3-pip nginx git curl ufw \
  openssh-server dnsutils iproute2 iputils-ping cron
ok "packages installed"

# ---- Step 2: service user ----
step "Step 2/11: Creating service user '${APP_USER}'"
if id "$APP_USER" >/dev/null 2>&1; then
  ok "user already exists"
else
  useradd --system --user-group --home-dir "$APP_DIR" --shell /usr/sbin/nologin "$APP_USER"
  ok "user created"
fi

# ---- Step 3: directories ----
step "Step 3/11: Creating directories"
mkdir -p "${APP_DIR}"/{config,systemd,scripts,docs} "$LOG_DIR" "$ENV_DIR"
ok "directories ready"

# ---- Step 4: deploy repository files ----
step "Step 4/11: Deploying project files to ${APP_DIR}"
if [ "$SCRIPT_DIR" = "$APP_DIR" ]; then
  ok "repository is already located in ${APP_DIR}"
else
  while read -r relative_path mode; do
    install_file "${SCRIPT_DIR}/${relative_path}" "${APP_DIR}/${relative_path}" \
      "$mode" "$APP_USER" "$APP_USER"
  done <<'FILES'
app.py 644
requirements.txt 644
setup.sh 755
scripts/monitor.sh 755
config/company-app.conf 644
config/company-app-monitor.cron 644
config/company-app.env.example 644
systemd/company-app.service 644
FILES
  ok "project files deployed"
fi

# ---- Step 3b: ownership and permissions (after files exist) ----
chown -R "${APP_USER}:${APP_USER}" "$APP_DIR" "$LOG_DIR"
chmod 2775 "$APP_DIR"
chmod 775 "$LOG_DIR"
chown root:"$APP_USER" "$ENV_DIR"
chmod 750 "$ENV_DIR"
chmod 755 "${APP_DIR}/scripts/monitor.sh" "${APP_DIR}/setup.sh"
ok "ownership and permissions set"

# ---- Step 5: virtual environment and dependencies ----
step "Step 5/11: Python virtual environment and dependencies"
cd "$APP_DIR"
if [ -x "${APP_DIR}/.venv/bin/python" ]; then
  ok "virtual environment already exists"
else
  as_app python3 -m venv "${APP_DIR}/.venv"
  ok "virtual environment created"
fi
as_app "${APP_DIR}/.venv/bin/pip" install --quiet --no-cache-dir --upgrade pip
as_app "${APP_DIR}/.venv/bin/pip" install --quiet --no-cache-dir -r "${APP_DIR}/requirements.txt"
ok "dependencies installed from requirements.txt"

# ---- Step 6: environment file (secrets stay outside Git) ----
step "Step 6/11: Environment configuration"
if [ -f "$ENV_FILE" ]; then
  ok "keeping existing ${ENV_FILE} (secret key unchanged)"
else
  SECRET_KEY_VALUE="$(python3 -c 'import secrets; print(secrets.token_hex(32))')"
  (
    umask 027
    grep -v '^SECRET_KEY=' "${APP_DIR}/config/company-app.env.example" > "$ENV_FILE"
    printf 'SECRET_KEY=%s\n' "$SECRET_KEY_VALUE" >> "$ENV_FILE"
  )
  CHANGED=1
  ok "created ${ENV_FILE} with a new random SECRET_KEY"
fi
chown root:"$APP_USER" "$ENV_FILE"
chmod 640 "$ENV_FILE"

# ---- Step 7: systemd service ----
step "Step 7/11: systemd service"
install_file "${APP_DIR}/systemd/company-app.service" \
  "/etc/systemd/system/${SERVICE_NAME}.service" 644 root root
systemctl daemon-reload
systemctl enable "$SERVICE_NAME" >/dev/null 2>&1
if systemctl is-active --quiet "$SERVICE_NAME" && [ "$CHANGED" -eq 0 ]; then
  ok "service already running with current files"
else
  systemctl restart "$SERVICE_NAME"
  ok "service (re)started"
fi

# ---- Step 8: Nginx ----
step "Step 8/11: Nginx reverse proxy"
install_file "${APP_DIR}/config/company-app.conf" \
  /etc/nginx/sites-available/company-app 644 root root
ln -sf /etc/nginx/sites-available/company-app /etc/nginx/sites-enabled/company-app
rm -f /etc/nginx/sites-enabled/default
nginx -t || die "Nginx configuration test failed - not reloading"
systemctl enable nginx >/dev/null 2>&1
if systemctl is-active --quiet nginx; then
  systemctl reload nginx
else
  systemctl start nginx
fi
ok "nginx configured and running"

# ---- Step 9: cron monitoring ----
step "Step 9/11: Cron monitoring (every 5 minutes)"
install_file "${APP_DIR}/config/company-app-monitor.cron" \
  /etc/cron.d/company-app-monitor 644 root root
systemctl enable --now cron >/dev/null 2>&1
ok "cron job installed: /etc/cron.d/company-app-monitor"

# ---- Step 10: firewall (SSH is allowed BEFORE enabling) ----
step "Step 10/11: Firewall (UFW)"
firewall_setup() {
  local ssh_ports port
  ssh_ports="$(sshd -T 2>/dev/null | awk '$1=="port"{print $2}' | sort -u)"
  [ -n "$ssh_ports" ] || ssh_ports="22"

  ufw default deny incoming  >/dev/null || return 1
  ufw default allow outgoing >/dev/null || return 1
  for port in $ssh_ports; do
    ufw allow "${port}/tcp" comment 'SSH' >/dev/null || return 1
  done
  ufw allow 80/tcp  comment 'HTTP'  >/dev/null || return 1
  ufw allow 443/tcp comment 'HTTPS' >/dev/null || return 1

  if ufw status | grep -q '^Status: active'; then
    return 0
  fi
  ufw --force enable >/dev/null || return 1
}
if [ "$SKIP_FIREWALL" = "1" ]; then
  warn "firewall step skipped (SKIP_FIREWALL=1)"
elif firewall_setup; then
  ok "UFW allows only SSH, 80 and 443"
else
  warn "UFW could not be fully configured here (common on WSL). Verify it on the real server."
fi

# ---- Step 11: verification ----
step "Step 11/11: Verifying the deployment"
for _ in $(seq 1 20); do
  if curl -fsS -m 3 http://127.0.0.1:5000/health >/dev/null 2>&1; then
    break
  fi
  sleep 1
done
check "company-app service is active" systemctl is-active --quiet "$SERVICE_NAME"
check "nginx service is active"       systemctl is-active --quiet nginx
check "cron service is active"        systemctl is-active --quiet cron
check "app answers on 127.0.0.1:5000/health" curl -fsS -m 5 http://127.0.0.1:5000/health
check "app answers through nginx on port 80" curl -fsS -m 5 http://127.0.0.1/health
check "monitor script runs successfully" runuser -u "$APP_USER" -- "${APP_DIR}/scripts/monitor.sh"
if ss -tln | awk '{print $4}' | grep -Eq '^(0\.0\.0\.0|\*|\[::\]):5000$'; then
  warn "FAILED: port 5000 is publicly reachable"
  FAILURES=$((FAILURES + 1))
else
  ok "port 5000 is not exposed publicly"
fi

echo
if [ "$FAILURES" -eq 0 ]; then
  echo "SETUP COMPLETE: all checks passed."
else
  echo "SETUP FINISHED WITH ${FAILURES} FAILED CHECK(S). Read the [WARN] lines above."
fi
cat <<'NOTES'

Manual steps that setup.sh intentionally does NOT do:
  1. SSH keys: create a key pair, install the public key, TEST key login,
     and only then disable password login (see docs / Phase 5).
  2. HTTPS: needs a real domain name and a trusted certificate.
  3. GitHub: connecting the repository and pushing needs your account.
NOTES
[ "$FAILURES" -eq 0 ]
