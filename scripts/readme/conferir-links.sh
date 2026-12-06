#!/usr/bin/env bash
# Confere que todo caminho local citado no README (src="…" e links (…)) existe
# no repositório e que cada gif do README tem menos de 2 MB.
# Uso: scripts/readme/conferir-links.sh [README.md]
set -euo pipefail
raiz="$(cd "$(dirname "$0")/../.." && pwd)"
readme="${1:-$raiz/README.md}"
limite=$((2 * 1024 * 1024))
falhas=0
while IFS= read -r caminho; do
  caminho="${caminho%%#*}"
  [[ -z "$caminho" ]] && continue
  if [[ ! -e "$raiz/$caminho" ]]; then echo "FALTA  $caminho"; falhas=$((falhas+1)); continue; fi
  if [[ "$caminho" == *.gif ]] && (( $(stat -f %z "$raiz/$caminho") > limite )); then
    echo "GRANDE $caminho"; falhas=$((falhas+1))
  fi
done < <(grep -oE '(src="[^"]+"|\]\([^)]+\))' "$readme" | sed -E 's/^src="(.*)"$/\1/; s/^\]\((.*)\)$/\1/' | grep -vE '^(https?:|mailto:|#)' | sort -u)
(( falhas == 0 )) && echo "ok: todos os caminhos locais existem e os gifs têm menos de 2 MB" || exit 1
