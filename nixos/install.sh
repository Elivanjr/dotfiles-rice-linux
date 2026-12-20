#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

echo "Aplicando a configuração NixOS em: ${SCRIPT_DIR}"

exec sudo nixos-rebuild switch \
  --flake "${SCRIPT_DIR}#nixos" \
  "$@"
