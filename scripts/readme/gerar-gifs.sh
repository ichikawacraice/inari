#!/usr/bin/env bash
# Gera os gifs e a cartela da raposinha usados no README, a partir dos quadros
# reais do kit (Sources/Inari/Recursos/raposinha/kit) e das durações do
# sequencias.json. Saída em docs/imagens/readme/. Requer ffmpeg e python3.
#
# Uso: scripts/readme/gerar-gifs.sh
# A arte segue a LICENSE-ARTWORK (todos os direitos reservados).
set -euo pipefail

raiz="$(cd "$(dirname "$0")/../.." && pwd)"
kit="$raiz/Sources/Inari/Recursos/raposinha/kit"
saida="$raiz/docs/imagens/readme"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$saida"

command -v ffmpeg >/dev/null || { echo "ffmpeg não encontrado (brew install ffmpeg)" >&2; exit 1; }

# lista_concat <arquivo> <largura> <sequência:repetições>... — escreve a lista do
# demuxer concat do ffmpeg com a duração real de cada quadro.
lista_concat() {
  local destino="$1"; shift
  python3 - "$kit" "$destino" "$@" <<'PY'
import json, sys, os
kit, destino, *pedidos = sys.argv[1:]
seqs = json.load(open(os.path.join(kit, "sequencias.json")))
linhas, ultimo = [], None
for pedido in pedidos:
    nome, _, rep = pedido.partition(":")
    s = seqs[nome]
    for _ in range(int(rep or 1)):
        for quadro, ms in zip(s["quadros"], s["duracoesMs"]):
            ultimo = os.path.join(kit, nome, quadro)
            linhas.append(f"file '{ultimo}'\nduration {ms/1000:.3f}")
linhas.append(f"file '{ultimo}'")  # o concat ignora a duração do último sem isto
open(destino, "w").write("\n".join(linhas) + "\n")
PY
}

# gif <nome-de-saída> <largura> <sequência[:repetições]>...
gif() {
  local nome="$1" largura="$2"; shift 2
  local lista="$tmp/$nome.txt"
  lista_concat "$lista" "$@"
  ffmpeg -loglevel error -y -f concat -safe 0 -i "$lista" \
    -vf "scale=${largura}:-1:flags=lanczos,split[a][b];[a]palettegen=reserve_transparent=1:stats_mode=full[p];[b][p]paletteuse=dither=none:alpha_threshold=128" \
    -loop 0 "$saida/$nome.gif"
  printf '%-28s %6s KB\n' "$nome.gif" "$(( $(stat -f %z "$saida/$nome.gif") / 1024 ))"
}

# Herói: um pouco de tudo, em laço.
gif heroi 240 \
  piscada acenando-oi feliz-em-repouso digitando:3 lendo-a-notinha \
  comemoracao ouvindo-musica:2 dancinha tomando-cafe pulinho

# Um gif por recurso do README.
gif ouvindo         160 ouvindo:4 falando-com-voce pergunta-nova
gif comemorando     160 comemoracao pr-mergeado comemorando-com-trofeu
gif digitando       160 digitando:5 cansada-suando
gif cota            160 cota-acabando triste cota-renovou pulinho
gif bebendo-agua    160 bebendo-agua levantando-e-alongando espreguicando
gif ouvindo-musica  160 ouvindo-musica:3 tocando-ukulele
gif dormindo        160 bocejo dormindo:4 cochilando-e-acordando
gif resmungo        160 resmungo brava-em-repouso:2

# Cartela: o quadro do meio de várias poses, numa grade transparente.
cartela=(acenando-oi comemoracao digitando ouvindo-musica bebendo-agua lendo-a-notinha
         pensando surpresa dormindo tomando-cafe regando-plantinha tirando-selfie
         comendo-onigiri tocando-ukulele dancinha mandando-beijo)
i=0
for nome in "${cartela[@]}"; do
  quadro="$(python3 -c "import json,sys;s=json.load(open(sys.argv[1]))[sys.argv[2]];a=s.get('acao');q=s['quadros'];print(q[a[0]] if a else q[len(q)//2])" "$kit/sequencias.json" "$nome")"
  cp "$kit/$nome/$quadro" "$tmp/cartela-$(printf %02d $i).png"
  i=$((i+1))
done
ffmpeg -loglevel error -y -framerate 1 -i "$tmp/cartela-%02d.png" \
  -vf "scale=160:-1:flags=lanczos,tile=8x2:padding=8:color=0x00000000,format=rgba" \
  -frames:v 1 "$saida/cartela.png"
printf '%-28s %6s KB\n' "cartela.png" "$(( $(stat -f %z "$saida/cartela.png") / 1024 ))"
