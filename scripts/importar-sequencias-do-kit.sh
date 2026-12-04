#!/bin/bash
# Importa sequências de quadros do kit para Sources/Inari/Recursos/raposinha/v13/.
# Uso: scripts/importar-sequencias-do-kit.sh <pasta-inari-do-kit> <sequencia>...
# Para cada sequência: apaga e recria v13/<nome>/, reduz cada PNG a 320 px (sips -Z)
# e grava/mescla a entrada em v13/sequencias.json.
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "uso: $0 <pasta-inari-do-kit> <sequencia>..." >&2
  exit 2
fi

kit="$1"; shift
raiz="$(cd "$(dirname "$0")/.." && pwd)"
destino="$raiz/Sources/Inari/Recursos/raposinha/v13"
manifesto="$kit/manifesto.json"
indice="$destino/sequencias.json"

[ -f "$manifesto" ] || { echo "erro: sem manifesto em $manifesto" >&2; exit 1; }
mkdir -p "$destino"
[ -f "$indice" ] || echo '{}' > "$indice"

for nome in "$@"; do
  if ! jq -e --arg n "$nome" '.sequencias[$n]' "$manifesto" > /dev/null 2>&1; then
    echo "erro: sequência '$nome' não existe no manifesto" >&2
    exit 1
  fi
  # Confere todos os PNG antes de apagar qualquer coisa.
  while IFS= read -r q; do
    [ -f "$kit/$q" ] || { echo "erro: PNG ausente: $kit/$q" >&2; exit 1; }
  done < <(jq -r --arg n "$nome" '.sequencias[$n].quadros[]' "$manifesto")

  rm -rf "${destino:?}/$nome"
  mkdir -p "$destino/$nome"
  nomes=()
  i=0
  while IFS= read -r q; do
    i=$((i + 1))
    arq="$(printf '%02d.png' "$i")"
    sips -Z 320 "$kit/$q" --out "$destino/$nome/$arq" > /dev/null
    nomes+=("$arq")
  done < <(jq -r --arg n "$nome" '.sequencias[$n].quadros[]' "$manifesto")

  lista="$(printf '%s\n' "${nomes[@]}" | jq -R . | jq -s .)"
  entrada="$(jq --argjson q "$lista" --arg n "$nome" '.sequencias[$n] | {
      quadros: $q,
      duracoesMs: .duracoesMs,
      laco: (.loopSugerido // false)
    } + (if .acao then {acao: .acao} else {} end)' "$manifesto")"
  jq -S --arg n "$nome" --argjson e "$entrada" '.[$n] = $e' "$indice" > "$indice.tmp"
  mv "$indice.tmp" "$indice"
  echo "ok: $nome (${#nomes[@]} quadros)"
done
