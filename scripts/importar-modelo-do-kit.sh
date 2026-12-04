#!/bin/bash
# Importa olhares, vistas e acessórios do kit para Sources/Inari/Recursos/raposinha/kit/.
# Uso: scripts/importar-modelo-do-kit.sh <pasta-inari-do-kit>
# Recria kit/modelo/ (olhar-*.png e vista-*.png de modelo/) e kit/acessorios/
# (todos os PNG de acessorios/), reduzindo cada PNG a 320 px (sips -Z).
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "uso: $0 <pasta-inari-do-kit>" >&2
  exit 2
fi

kit="$1"
raiz="$(cd "$(dirname "$0")/.." && pwd)"
destino="$raiz/Sources/Inari/Recursos/raposinha/kit"

# Confere tudo antes de apagar qualquer coisa.
modelo=()
while IFS= read -r f; do modelo+=("$f"); done < <(find "$kit/modelo" -maxdepth 1 \( -name 'olhar-*.png' -o -name 'vista-*.png' \) 2>/dev/null | sort)
acessorios=()
while IFS= read -r f; do acessorios+=("$f"); done < <(find "$kit/acessorios" -maxdepth 1 -name '*.png' 2>/dev/null | sort)

[ "${#modelo[@]}" -gt 0 ] || { echo "erro: nenhum olhar/vista em $kit/modelo" >&2; exit 1; }
[ "${#acessorios[@]}" -gt 0 ] || { echo "erro: nenhum acessório em $kit/acessorios" >&2; exit 1; }

rm -rf "${destino:?}/modelo" "${destino:?}/acessorios"
mkdir -p "$destino/modelo" "$destino/acessorios"

for f in "${modelo[@]}"; do
  sips -Z 320 "$f" --out "$destino/modelo/$(basename "$f")" > /dev/null
done
for f in "${acessorios[@]}"; do
  sips -Z 320 "$f" --out "$destino/acessorios/$(basename "$f")" > /dev/null
done
echo "ok: ${#modelo[@]} de modelo, ${#acessorios[@]} acessórios"
