#!/usr/bin/env bash
# Põe o Inari do operador no build mais recente da develop: monta a origin/develop numa pasta só dela,
# copia para o lugar fixo do app, fecha o Inari aberto (qualquer build) e abre o da develop.
# Rode ao terminar uma prova com o seu build e depois de todo merge na develop.
set -euo pipefail

raiz="$(cd "$(dirname "$0")/.." && pwd)"
destino="${INARI_APP_DEVELOP:-$HOME/Applications/Inari.app}"
pasta="${INARI_PASTA_DEVELOP:-$HOME/Developer/worktrees/inari/develop-app}"
trava="${TMPDIR:-/tmp}/inari-voltar-para-develop.lock"
prazo_da_trava=600 # s: outra sessão montando ao mesmo tempo

for ((i = 0; i < prazo_da_trava; i += 5)); do
    mkdir "$trava" 2>/dev/null && break
    ((i == 0)) && echo "Outra sessão está montando o app da develop; esperando até ${prazo_da_trava} s." >&2
    sleep 5
done
[[ -d "$trava" ]] || { echo "A trava não saiu em ${prazo_da_trava} s: $trava" >&2; exit 1; }
trap 'rmdir "$trava" 2>/dev/null || true' EXIT

git -C "$raiz" fetch --quiet origin develop
if [[ ! -d "$pasta" ]]; then
    git -C "$raiz" worktree add --quiet --detach "$pasta" origin/develop
else
    # Pasta só deste script: o que estiver nela é descartável.
    git -C "$pasta" reset --quiet --hard
    git -C "$pasta" switch --quiet --detach origin/develop
fi
commit="$(git -C "$pasta" log -1 --format='%h %s')"
echo "Montando a develop: $commit"
"$pasta/scripts/montar-app.sh" >/dev/null

mkdir -p "$(dirname "$destino")"
rm -rf "$destino"
ditto "$pasta/build/Inari.app" "$destino"

# Fecha todo Inari aberto (de qualquer worktree) pelo PID, com prazo.
pids="$(pgrep -f '/Inari\.app/Contents/MacOS/Inari$' || true)"
if [[ -n "$pids" ]]; then
    kill $pids 2>/dev/null || true
    for ((i = 0; i < 20; i++)); do
        vivos=""
        for p in $pids; do kill -0 "$p" 2>/dev/null && vivos+="$p "; done
        [[ -z "$vivos" ]] && break
        sleep 0.5
    done
    [[ -n "${vivos:-}" ]] && { echo "O Inari não fechou em 10 s (PID $vivos)." >&2; exit 1; }
fi
open "$destino"
echo "Inari aberto: $destino ($commit)"

# Os hooks do Claude Code apontam para o app que os instalou; fora do app fixo, somem com o worktree.
ajustes="$HOME/.claude/settings.json"
if [[ -f "$ajustes" ]] && grep -q 'inari-hook' "$ajustes" && ! grep -q "$destino/Contents/Helpers/inari-hook" "$ajustes"; then
    echo "Aviso: os hooks do Claude Code apontam para outro Inari. Instale de novo pelo app da develop:" >&2
    echo "  Configurações → Geral → Hooks → Instalar hooks" >&2
fi
