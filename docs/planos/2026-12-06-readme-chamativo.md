# README chamativo com a raposinha (INA-F96) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o pedido e o brief da INA-F96 já fixam a estrutura (topo com o que é e gif, para que serve, como começar, recursos com gifs, privacidade, licença, apoio).

**Objetivo:** o README diz no topo para que serve o Inari e como começar, com imagens e gifs reais da raposinha e do app.
**Arquitetura:** gifs gerados por script a partir dos quadros do kit (`Sources/Inari/Recursos/raposinha/kit/<sequência>/` + `sequencias.json`, com as durações reais); capturas do app rodando; README reorganizado com o topo de vitrine e a referência longa em `<details>`.
**Stack:** ffmpeg (paleta própria, fundo transparente), Python 3 sem dependência para ler o JSON, Markdown do GitHub.
**Branch:** `f96-readme` a partir de `origin/develop`
**Verificação por tarefa:** `scripts/readme/conferir-links.sh` (todo caminho local do README existe), cada gif < 2 MB, prévia renderizada no GitHub da branch. `swift build` não muda (nada em `Sources/`).

## Restrições globais
- Nada em `Sources/` (o guia de primeira abertura é da INA-F95).
- Nada descrito que não exista na `develop`.
- Arte com licença própria (`LICENSE-ARTWORK`): as imagens derivadas em `docs/imagens/readme/` entram na mesma licença.
- Gifs < 2 MB cada.

## Foco de revisão
- Imagem que não carrega no GitHub (caminho relativo errado, maiúscula) → script de conferência.
- Gif com fundo serrilhado no tema claro ou escuro do GitHub → fundo transparente com limiar de alfa, conferido nos dois temas.
- Texto que promete o que não existe (download pronto, Homebrew) → só o que o README antigo já afirmava e o código tem.

## Decisões assumidas
- README segue em **inglês**, como o atual (público do GitHub; *assumida, a confirmar*). Custo se errado: traduzir o texto; as imagens ficam.
- A referência longa (assinatura, ilha, raposinha, ajustes, limites) fica, recolhida em `<details>`, em vez de ir para outro arquivo: nada se perde e o topo fica curto.

### Tarefa 1: gerador de gifs da raposinha
**Risco:** não
**Arquivos:** Criar `scripts/readme/gerar-gifs.sh`, `docs/imagens/readme/*.gif|png`; Mudar `LICENSE-ARTWORK`.
- [ ] `scripts/readme/gerar-gifs.sh` monta os gifs com as durações do `sequencias.json`.
- [ ] Gerar o herói (vitrine de várias poses) e um gif por recurso.
- [ ] Conferir tamanho e aparência.

### Tarefa 2: capturas do app
**Risco:** não
**Arquivos:** Criar `docs/imagens/readme/ilha-*.png`.
- [ ] Montar o build, abrir, capturar a pílula e a ilha aberta; `scripts/voltar-para-develop.sh` no fim.

### Tarefa 3: README
**Risco:** não
**Depende de:** Tarefas 1 e 2
**Arquivos:** Mudar `README.md`; Criar `scripts/readme/conferir-links.sh`.
- [ ] Topo: arte + frase + gif; "What it does" com imagens; "Get started"; recursos; referência em `<details>`; apoio; licença.
- [ ] Conferir links e a prévia no GitHub.

## Ondas
Onda 1: Tarefas 1, 2 · Onda 2: Tarefa 3
