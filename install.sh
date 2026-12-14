#!/usr/bin/env bash
set -euo pipefail

DOGSAY_DIR="${DOGSAY_DIR:-/opt/dogsay}"
DOGSAY_IMAGE="${DOGSAY_IMAGE:-ghcr.io/fibonaccifox/dogsay-server:latest}"
DOGSAY_RELEASE_BASE="${DOGSAY_RELEASE_BASE:-https://raw.githubusercontent.com/FibonacciFox/DogSay-Release/main}"
SCRIPT_DIR=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo "Please run install.sh as root (for example: sudo bash $0)." >&2
    exit 1
fi

require_cmd() {
    command -v "$1" >/dev/null 2>&1
}

echo "==> Checking prerequisites..."
if ! require_cmd curl || ! require_cmd openssl; then
    if require_cmd apt-get; then
        apt-get update -qq
        apt-get install -y -qq curl openssl ca-certificates
    else
        echo "curl and openssl are required. Please install them and re-run." >&2
        exit 1
    fi
fi

if ! require_cmd docker; then
    echo "==> Installing Docker..."
    curl -fsSL https://get.docker.com | sh
    systemctl enable --now docker >/dev/null 2>&1 || true
fi

if ! docker compose version >/dev/null 2>&1; then
    echo "==> Installing Docker Compose plugin..."
    if require_cmd apt-get; then
        apt-get update -qq
        apt-get install -y -qq docker-compose-plugin
    else
        echo "Docker Compose plugin ('docker compose') is missing. Please install it and re-run." >&2
        exit 1
    fi
fi

if require_cmd ufw; then
    echo "==> Configuring UFW firewall rules..."
    ufw allow 80/tcp >/dev/null
    ufw allow 443/tcp >/dev/null
    ufw allow 443/udp >/dev/null
    ufw allow 3478/udp >/dev/null
    ufw allow 7882/udp >/dev/null
fi

DEFAULT_DOMAIN=""
PUBLIC_IP="$(curl -fsS --max-time 5 https://api.ipify.org 2>/dev/null || curl -fsS --max-time 5 https://ifconfig.me/ip 2>/dev/null || true)"
PUBLIC_IP="$(printf '%s' "$PUBLIC_IP" | tr -d '[:space:]')"
if [[ "$PUBLIC_IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    DEFAULT_DOMAIN="${PUBLIC_IP//./-}.sslip.io"
fi

if [[ -z "${DOGSAY_DOMAIN:-}" ]]; then
    if [[ -n "$DEFAULT_DOMAIN" ]]; then
        if [[ -r /dev/tty ]]; then
            read -r -p "Domain name [${DEFAULT_DOMAIN}]: " INPUT_DOMAIN </dev/tty || true
        else
            read -r -p "Domain name [${DEFAULT_DOMAIN}]: " INPUT_DOMAIN || true
        fi
        DOGSAY_DOMAIN="${INPUT_DOMAIN:-$DEFAULT_DOMAIN}"
    else
        if [[ -r /dev/tty ]]; then
            read -r -p "Domain name (e.g. chat.example.com): " DOGSAY_DOMAIN </dev/tty || true
        else
            read -r -p "Domain name (e.g. chat.example.com): " DOGSAY_DOMAIN || true
        fi
    fi
fi

DOGSAY_DOMAIN="$(printf '%s' "$DOGSAY_DOMAIN" | tr -d '[:space:]' | tr '[:upper:]' '[:lower:]')"
if [[ -z "$DOGSAY_DOMAIN" ]]; then
    echo "A domain name is required for automatic TLS." >&2
    exit 1
fi

echo "==> Preparing ${DOGSAY_DIR}..."
mkdir -p "$DOGSAY_DIR"

TEMPLATE_DIR="$SCRIPT_DIR"
CLEANUP_TMP=""
if [[ -z "$TEMPLATE_DIR" || ! -f "${TEMPLATE_DIR}/docker-compose.yml" || ! -f "${TEMPLATE_DIR}/Caddyfile" || ! -f "${TEMPLATE_DIR}/livekit.yaml.template" ]]; then
    echo "==> Downloading deployment templates from ${DOGSAY_RELEASE_BASE}..."
    TEMPLATE_DIR="$(mktemp -d)"
    CLEANUP_TMP="$TEMPLATE_DIR"
    trap '[[ -n "${CLEANUP_TMP:-}" ]] && rm -rf "$CLEANUP_TMP"' EXIT
    for f in docker-compose.yml Caddyfile livekit.yaml.template update.sh; do
        curl -fsSL "${DOGSAY_RELEASE_BASE}/${f}" -o "${TEMPLATE_DIR}/${f}"
    done
fi

JWT_SECRET="$(openssl rand -base64 48 | tr -d '\n')"
LIVEKIT_API_KEY="lk_$(openssl rand -hex 12)"
LIVEKIT_API_SECRET="$(openssl rand -hex 32)"
SETUP_TOKEN_RAW="$(openssl rand 4 | od -An -tu4 | tr -d '[:space:]')"
SETUP_TOKEN="$(printf '%06d' "$((SETUP_TOKEN_RAW % 1000000))")"

umask 077
cat > "${DOGSAY_DIR}/.env" <<EOF
DOGSAY_DOMAIN=${DOGSAY_DOMAIN}
DOGSAY_IMAGE=${DOGSAY_IMAGE}
JWT_SECRET=${JWT_SECRET}
LIVEKIT_API_KEY=${LIVEKIT_API_KEY}
LIVEKIT_API_SECRET=${LIVEKIT_API_SECRET}
SETUP_TOKEN=${SETUP_TOKEN}
EOF
chmod 600 "${DOGSAY_DIR}/.env"

sed \
    -e "s|__DOGSAY_DOMAIN__|${DOGSAY_DOMAIN}|g" \
    -e "s|__LIVEKIT_API_KEY__|${LIVEKIT_API_KEY}|g" \
    -e "s|__LIVEKIT_API_SECRET__|${LIVEKIT_API_SECRET}|g" \
    "${TEMPLATE_DIR}/livekit.yaml.template" > "${DOGSAY_DIR}/livekit.yaml"
chmod 600 "${DOGSAY_DIR}/livekit.yaml"

umask 022
cp "${TEMPLATE_DIR}/docker-compose.yml" "${DOGSAY_DIR}/docker-compose.yml"
cp "${TEMPLATE_DIR}/Caddyfile" "${DOGSAY_DIR}/Caddyfile"
if [[ -f "${TEMPLATE_DIR}/update.sh" ]]; then
    cp "${TEMPLATE_DIR}/update.sh" "${DOGSAY_DIR}/update.sh"
    chmod +x "${DOGSAY_DIR}/update.sh"
fi

IMAGE_NAME="${DOGSAY_IMAGE}"
if [[ -n "$SCRIPT_DIR" ]]; then
    REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
    if ! docker image inspect "$IMAGE_NAME" >/dev/null 2>&1 && [[ -f "${REPO_ROOT}/DogSay.Server/Dockerfile" ]]; then
        echo "==> Building ${IMAGE_NAME} from ${REPO_ROOT}..."
        docker build -t "$IMAGE_NAME" -f "${REPO_ROOT}/DogSay.Server/Dockerfile" "$REPO_ROOT"
        docker builder prune -af >/dev/null 2>&1 || true
    fi
fi

echo "==> Starting DogSay stack..."
cd "$DOGSAY_DIR"
docker compose pull || true
docker compose up -d

echo ""
echo "============================================================"
echo "  DogSay is starting!"
echo "  Setup URL   : https://${DOGSAY_DOMAIN}/setup"
echo "  setup.token : ${SETUP_TOKEN}"
echo "  Config dir  : ${DOGSAY_DIR}"
echo "============================================================"
