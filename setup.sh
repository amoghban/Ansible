#!/usr/bin/env bash
# Build and start the 4-container RHEL lab: master + node1..node3 (example.com)
#
# Usage:
#   ./setup.sh                          # Red Hat UBI 9 base (default)
#   BASE_IMAGE=rockylinux:9 ./setup.sh  # any other RHEL-compatible base
set -euo pipefail
cd "$(dirname "$0")"

echo "==> Step 1: checking Docker"
command -v docker >/dev/null || { echo "Docker is not installed"; exit 1; }
docker info >/dev/null 2>&1 || { echo "Docker daemon is not running"; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "Docker Compose v2 is required"; exit 1; }

echo "==> Step 2: generating shared SSH key pair in ./keys (git-ignored)"
mkdir -p keys
if [ ! -f keys/id_ed25519 ]; then
    ssh-keygen -t ed25519 -N "" -C "rhel-lab" -f keys/id_ed25519 >/dev/null
fi
chmod 600 keys/id_ed25519

echo "==> Step 3: building image (base: ${BASE_IMAGE:-registry.access.redhat.com/ubi9/ubi:latest})"
docker compose build

echo "==> Step 4: starting master, node1, node2, node3"
docker compose up -d
docker compose ps

echo "==> Step 5: verifying connectivity"
sleep 3
./verify.sh
