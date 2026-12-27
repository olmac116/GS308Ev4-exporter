#!/usr/bin/env bash

set -Eeuo pipefail

# Always change to the directory containing this script
cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"

# config
REPO_URL="https://github.com/olmac116/GS308Ev4-exporter"

SERVICE_NAME="GS308Ev4-exporter"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

# colours
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    exit 1
}

# error handler
trap 'error "Installation failed on line $LINENO. Check the error above."' ERR

echo "Starting NETGEAR GS308Ev4 Exporter Installer"
echo

# notify if the user isn't using root
if [[ $EUID -ne 0 ]]; then
    echo
    echo
    warn "!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
    warn "You may need to run this installer with root/sudo depending on your environment!"
    warn "sudo ./install.sh"
    warn "!!!!!!!!!!!!!!!!!!!!!!!!!!!!"
    echo
fi

# repository update
read -rp "Do you want to pull (update) the repository? (y/n): " PULL

if [[ "$PULL" =~ ^[Yy]$ ]]; then

    command -v git >/dev/null 2>&1 || error "Git is not installed."

    [[ -n "$REPO_URL" ]] || error "REPO_URL has not been configured."

    [[ -d .git ]] || error "Current directory is not a Git repository."

    info "Pulling repository..."

    git pull
fi

PROJECT_DIR="$(pwd)"

# check required files
[[ -f requirements.txt ]] || error "requirements.txt not found."
[[ -f exporter.py ]] || error "exporter.py not found."
[[ -f .env ]] || error ".env file not found."

# check .env
info "Checking environment configuration..."

# create .env if it doesn't exist
[[ -f .env ]] || cp .env.example .env

set -a
source .env
set +a

# prompt for missing .env values
if [[ -z "${EXPORTER_PORT:-}" ]]; then
    read -rp "Enter exporter port [e.g. 9876]: " EXPORTER_PORT
    [[ -n "$EXPORTER_PORT" ]] || error "EXPORTER_PORT cannot be empty."
fi

if [[ -z "${SWITCH_IP:-}" ]]; then
    read -rp "Enter switch IP address: " SWITCH_IP
    [[ -n "$SWITCH_IP" ]] || error "SWITCH_IP cannot be empty."
fi

if [[ -z "${SWITCH_PASSWORD:-}" ]]; then
    read -rsp "Enter switch password: " SWITCH_PASSWORD
    echo
    [[ -n "$SWITCH_PASSWORD" ]] || error "SWITCH_PASSWORD cannot be empty."
fi

# update .env while keeping other .env values
for VAR in EXPORTER_PORT SWITCH_IP SWITCH_PASSWORD; do
    if grep -q "^${VAR}=" .env; then
        sed -i "/^${VAR}=/d" .env
    fi
    printf '%s=%s\n' "$VAR" "${!VAR}" >> .env
done

info ".env configuration looks OK."

# check for python
command -v python3 >/dev/null 2>&1 || error "Python 3 is not installed."

# create .venv
info "Creating Python virtual environment..."

python3 -m venv .venv

source .venv/bin/activate

# install dependencies
info "Upgrading pip..."

python -m pip install --upgrade pip

info "Installing Python dependencies..."

pip install -r requirements.txt

# create systemd service
info "Creating systemd service..."

cat > "$SERVICE_FILE" <<EOF
[Unit]
Description=NETGEAR GS308Ev4 Prometheus Exporter
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=${PROJECT_DIR}
EnvironmentFile=${PROJECT_DIR}/.env
ExecStart=${PROJECT_DIR}/.venv/bin/python ${PROJECT_DIR}/exporter.py
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

chmod 644 "$SERVICE_FILE"

# enable and start the service
info "Reloading systemd..."

systemctl daemon-reload

info "Enabling and starting ${SERVICE_NAME}..."

systemctl enable --now "$SERVICE_NAME"

# check service status
echo
info "Checking service status..."

systemctl --no-pager --full status "$SERVICE_NAME" || warn "Service may not have started correctly."

# run switch test
echo
info "Running switch connectivity test..."

if [[ -f test_switch.py ]]; then
    python test_switch.py || warn "Switch test failed. Check your switch configuration and connectivity."
else
    warn "test_switch.py not found. Skipping test."
fi

# finished
echo
info "Installer complete!"

echo
echo "Service:  $SERVICE_NAME"
echo "Address:  ${SWITCH_IP}:${EXPORTER_PORT}"
echo
echo "The service has been enabled to start automatically on boot."
