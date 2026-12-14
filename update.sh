#!/usr/bin/env bash
set -euo pipefail

DOGSAY_DIR="${DOGSAY_DIR:-/opt/dogsay}"

if [[ ! -f "${DOGSAY_DIR}/docker-compose.yml" ]]; then
    echo "No docker-compose.yml found in ${DOGSAY_DIR}." >&2
    exit 1
fi

cd "$DOGSAY_DIR"

if [[ -n "${DOGSAY_REPO:-}" && -f "${DOGSAY_REPO}/DogSay.Server/Dockerfile" ]]; then
    IMAGE_NAME="${DOGSAY_IMAGE:-dogsay-server:latest}"
    if [[ -f "${DOGSAY_DIR}/.env" ]]; then
        ENV_IMAGE="$(grep -E '^DOGSAY_IMAGE=' "${DOGSAY_DIR}/.env" | head -n1 | cut -d= -f2- || true)"
        if [[ -n "$ENV_IMAGE" ]]; then
            IMAGE_NAME="$ENV_IMAGE"
        fi
    fi
    echo "==> Rebuilding ${IMAGE_NAME} from ${DOGSAY_REPO}..."
    docker build -t "$IMAGE_NAME" -f "${DOGSAY_REPO}/DogSay.Server/Dockerfile" "$DOGSAY_REPO"
    docker builder prune -af >/dev/null 2>&1 || true
    echo "==> Pulling supporting images (caddy, livekit)..."
    docker compose pull caddy livekit
else
    echo "==> Pulling latest images in ${DOGSAY_DIR}..."
    docker compose pull
fi

echo "==> Recreating services..."
docker compose up -d

echo "==> Waiting for dogsay-server healthcheck..."
CONTAINER_ID="$(docker compose ps -q dogsay-server || true)"
STATUS="unknown"

if [[ -n "$CONTAINER_ID" ]]; then
    for _ in $(seq 1 30); do
        STATUS="$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "$CONTAINER_ID" 2>/dev/null || echo "unknown")"
        if [[ "$STATUS" == "healthy" || "$STATUS" == "unhealthy" ]]; then
            break
        fi
        sleep 2
    done
fi

echo "==> dogsay-server health status: ${STATUS}"
docker compose ps

if [[ "$STATUS" == "unhealthy" ]]; then
    echo "dogsay-server reported unhealthy. Check logs with: docker compose logs dogsay-server" >&2
    exit 1
fi
