#!/bin/bash
# What a bare Ubuntu or Debian needs for a box: git, just, a YAML reader for the charter, Docker with Compose. Run it as yourself; it asks sudo. What is there already is left alone.
set -euo pipefail
[ "$(uname -s)" = Linux ] || { echo "setup.sh: the box runs on Linux. A Mac needs only the app: just app one" >&2; exit 1; }
command -v apt-get > /dev/null || { echo "setup.sh: no apt here. Install git, just and Docker with Compose 2 by hand" >&2; exit 1; }
want=(); for p in git just curl; do command -v $p > /dev/null || want+=($p); done
python3 -c 'import yaml' 2> /dev/null || want+=(python3-yaml)
command -v docker > /dev/null || want+=(docker.io)
docker compose version > /dev/null 2>&1 || want+=(docker-compose-v2)
docker buildx version > /dev/null 2>&1 || want+=(docker-buildx)
if [ ${#want[@]} -gt 0 ]; then echo "installs: ${want[*]}"; sudo apt-get update -q; sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends "${want[@]}"; fi
if ! docker info > /dev/null 2>&1; then
  getent group docker | grep -qw "$USER" || sudo usermod -aG docker "$USER"
  echo "READY after you log out and in again: $USER is in the group docker now"; exit
fi
echo "READY"
