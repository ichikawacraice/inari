#!/bin/bash
# Importa sequências de quadros do kit para Sources/Inari/Recursos/raposinha/kit/.
# Uso: scripts/importar-sequencias-do-kit.sh <pasta-inari-do-kit> <sequencia>...
# Para cada sequência: apaga e recria kit/<nome>/, reduz cada PNG a 320 px (sips -Z)
# (quadros 01.png… e, se houver, a transição de entrada em entrada-01.png…)
# e grava/mescla a entrada em kit/sequencias.json. `acao` sai 0-based (o manifesto é 1-based).
# Sequência fora do manifesto, mas com $kit/quadros/<nome>/*.png: usa esses PNG em ordem de nome,
# duracoesMs = ${DURACAO_MS:-140} repetido, laco false, sem acao/entrada (ajuste as durações depois com jq).
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "uso: $0 <pasta-inari-do-kit> <sequencia>..." >&2
  exit 2
fi

kit="$1"; shift
raiz="$(cd "$(dirname "$0")/.." && pwd)"
destino="$raiz/Sources/Inari/Recursos/raposinha/kit"
manifesto="$kit/manifesto.json"
indice="$destino/sequencias.json"

[ -f "$manifesto" ] || { echo "erro: sem manifesto em $manifesto" >&2; exit 1; }
mkdir -p "$destino"
[ -f "$indice" ] || echo '{}' > "$indice"

for nome in "$@"; do
  if jq -e --arg n "$nome" '.sequencias[$n]' "$manifesto" > /dev/null 2>&1; then
    avulsa=0
  elif compgen -G "$kit/quadros/$nome/*.png" > /dev/null; then
    avulsa=1
  else
    echo "erro: sequência '$nome' não existe no manifesto nem em $kit/quadros/$nome" >&2
    exit 1
  fi
  fontes=()
  if [ "$avulsa" -eq 1 ]; then
    while IFS= read -r q; do fontes+=("$q"); done < <(cd "$kit" && ls "quadros/$nome"/*.png | sort)
  else
    while IFS= read -r q; do fontes+=("$q"); done < <(jq -r --arg n "$nome" '.sequencias[$n].quadros[]' "$manifesto")
  fi
  # Confere todos os PNG antes de apagar qualquer coisa.
  while IFS= read -r q; do
    [ -f "$kit/$q" ] || { echo "erro: PNG ausente: $kit/$q" >&2; exit 1; }
  done < <(printf '%s\n' "${fontes[@]}"; if [ "$avulsa" -eq 0 ]; then jq -r --arg n "$nome" '(.sequencias[$n].transicoesComRepouso.entrada.quadros // [])[]' "$manifesto"; fi)

  rm -rf "${destino:?}/$nome"
  mkdir -p "$destino/$nome"
  nomes=()
  i=0
  while IFS= read -r q; do
    i=$((i + 1))
    arq="$(printf '%02d.png' "$i")"
    sips -Z 320 "$kit/$q" --out "$destino/$nome/$arq" > /dev/null
    nomes+=("$arq")
  done < <(printf '%s\n' "${fontes[@]}")

  entradas=()
  if [ "$avulsa" -eq 0 ]; then
    i=0
    while IFS= read -r q; do
      i=$((i + 1))
      arq="$(printf 'entrada-%02d.png' "$i")"
      sips -Z 320 "$kit/$q" --out "$destino/$nome/$arq" > /dev/null
      entradas+=("$arq")
    done < <(jq -r --arg n "$nome" '(.sequencias[$n].transicoesComRepouso.entrada.quadros // [])[]' "$manifesto")
  fi

  lista="$(printf '%s\n' "${nomes[@]}" | jq -R . | jq -s .)"
  if [ "${#entradas[@]}" -gt 0 ]; then
    listaEntrada="$(printf '%s\n' "${entradas[@]}" | jq -R . | jq -s .)"
  else
    listaEntrada='[]'
  fi
  if [ "$avulsa" -eq 1 ]; then
    entrada="$(jq -n --argjson q "$lista" --argjson d "${DURACAO_MS:-140}" \
      '{quadros: $q, duracoesMs: [$q[] | $d], laco: false}')"
  else
  entrada="$(jq --argjson q "$lista" --argjson eq "$listaEntrada" --arg n "$nome" '.sequencias[$n] | {
      quadros: $q,
      duracoesMs: .duracoesMs,
      laco: ((.modo == "laco") or (.loopSugerido // false))
    }
    + (if .acao then {acao: (.acao | map(. - 1))} else {} end)
    + (if ($eq | length) > 0 then {entrada: {quadros: $eq, duracoesMs: .transicoesComRepouso.entrada.duracoesMs}} else {} end)' "$manifesto")"
  fi
  jq -S --arg n "$nome" --argjson e "$entrada" '.[$n] = $e' "$indice" > "$indice.tmp"
  mv "$indice.tmp" "$indice"
  echo "ok: $nome (${#nomes[@]} quadros, ${#entradas[@]} de entrada)"
done
