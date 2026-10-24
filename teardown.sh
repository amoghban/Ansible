#!/usr/bin/env bash
# Stop and remove the lab containers and network.
#   ./teardown.sh          # keep image and SSH keys
#   ./teardown.sh --all    # also remove the image and ./keys
set -euo pipefail
cd "$(dirname "$0")"

if [ "${1:-}" = "--all" ]; then
    docker compose down --rmi local
    rm -rf keys
else
    docker compose down
fi