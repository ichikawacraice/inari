# Inari

App macOS (Swift 6, SwiftPM, macOS 15+) com avisos do Claude Code. Plano: `docs/planos/2026-12-03-inari-v1.md`.

## Regras

- Tronco: `develop`.
- Nada exige Xcode: só `swift build`, `swift test` e scripts de shell.
- Documentação junto com o código.
- Textos da interface em PT-BR; identificadores em português sem acento.

## O Inari do operador

- O Inari que o operador usa é o da `develop`, em `~/Applications/Inari.app` (montado por `scripts/voltar-para-develop.sh`).
- Qualquer sessão pode fechar o Inari aberto e abrir o seu build para testar o que quiser, sem pedir. Ao terminar a prova, rode `scripts/voltar-para-develop.sh`.
- Depois de todo merge na `develop`, quem mergeou roda `scripts/voltar-para-develop.sh`: o operador vê sempre o mais recente.

## Comandos

- Um arquivo de teste: `swift test --filter <Suite>`.
- Testes afetados: `swift test` (suíte inteira enquanto levar menos de 1 min).
- Typecheck: `swift build`.
- Gate: `swift test` + `swift build` + `scripts/montar-app.sh`.
