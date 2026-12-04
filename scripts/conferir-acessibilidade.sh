#!/usr/bin/env bash
# Diz se o macOS confia no Inari para a Acessibilidade (AXIsProcessTrusted), sem fechar o Inari aberto.
# Abre uma instância à parte pelo `open`, para que o próprio app (e não o Terminal) seja o responsável na checagem.
set -euo pipefail

raiz="$(cd "$(dirname "$0")/.." && pwd)"
app="${1:-$raiz/build/Inari.app}"

# Build sem a flag abriria o Inari normal, que fecha o do operador e prende o `open -W`.
if ! grep -q -- --conferir-acessibilidade "$app/Contents/MacOS/Inari"; then
    echo "Este build não tem --conferir-acessibilidade (é de antes da INA-F21): $app" >&2
    exit 2
fi

saida="$(mktemp)"
trap 'rm -f "$saida"' EXIT

open -n -W --stdout "$saida" "$app" --args --conferir-acessibilidade || true
cat "$saida"
grep -q "AXIsProcessTrusted=true" "$saida"
