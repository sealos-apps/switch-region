#!/usr/bin/env bash
set -euo pipefail

if command -v sealos >/dev/null 2>&1; then
  sealos version
  exit 0
fi

tmp_dir="$(mktemp -d)"
trap 'rm -rf "${tmp_dir}"' EXIT

arch="$(uname -m)"
case "${arch}" in
  x86_64|amd64)
    sealos_arch="amd64"
    ;;
  aarch64|arm64)
    sealos_arch="arm64"
    ;;
  *)
    echo "Unsupported architecture: ${arch}" >&2
    exit 1
    ;;
esac

cd "${tmp_dir}"
for attempt in 1 2 3 4 5; do
  if curl -sSfLo sealos.tar.gz "https://github.com/labring/sealos/releases/download/v5.1.0-beta3/sealos_5.1.0-beta3_linux_${sealos_arch}.tar.gz"; then
    break
  fi
  if [ "$attempt" -eq 5 ]; then
    echo "Failed to download sealos after ${attempt} attempts" >&2
    exit 1
  fi
  sleep 3
done

tar -zxf sealos.tar.gz sealos
chmod +x sealos
mv sealos /usr/bin/sealos
sealos version
