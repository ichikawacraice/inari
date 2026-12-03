# Inari

App macOS (Swift 6, SwiftPM, macOS 15+) com avisos do Claude Code. Plano: `docs/planos/2026-12-03-inari-v1.md`.

## Regras

- Tronco: `develop`.
- Nada exige Xcode: só `swift build`, `swift test` e scripts de shell.
- Documentação junto com o código.
- Textos da interface em PT-BR; identificadores em português sem acento.

## Comandos

- Um arquivo de teste: `swift test --filter <Suite>`.
- Testes afetados: `swift test` (suíte inteira enquanto levar menos de 1 min).
- Typecheck: `swift build`.
- Gate: `swift test` + `swift build` + `scripts/montar-app.sh`.
