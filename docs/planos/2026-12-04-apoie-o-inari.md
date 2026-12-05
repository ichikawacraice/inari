# Apoie o Inari (INA-F58) — plano

Desenho: dispensado — o brief do INA-F58 já decide (resposta do operador à INA-Q61: Sponsors e Pix, só nos Ajustes e no Sobre).

**Objetivo:** receber apoio por GitHub Sponsors e Pix; nada fixo na ilha.
**Arquitetura:** dados e payload Pix no `InariNucleo` (puros, testados); QR e telas no app.
**Branch:** `f58-apoie-o-inari` a partir de `origin/develop`
**Verificação:** `swift test --filter ApoioAoProjeto` + `swift build`; gate: `swift test` + `swift build` + `scripts/montar-app.sh`

## Restrições globais
- Links, chave, nome e cidade só em `ApoioAoProjeto`.
- Chave Pix aleatória `958e7deb-7a3b-4ebe-a67d-814492f398b7`; Sponsors `https://github.com/sponsors/ichikawacraice`.
- Pix estático, sem valor. Nunca no modo reunião, nunca junto dos avisos. Texto curto, sem culpa.

## Foco de revisão
- CRC errado → banco recusa o QR: teste contra o exemplo do manual do Banco Central.
- Lembrete na primeira abertura: não aparece; conta 30 dias a partir dali.

## Decisões assumidas (*a confirmar*)
- Recebedor "INARI", cidade "SAO PAULO" (o banco mostra o titular real).
- "Seção nos Ajustes" = seção "Apoie o Inari" na janela de configurações (o QR não cabe bem na ilha).
- Não existia tela "Sobre": nasce a seção "Sobre" (versão + linha de apoio).
- Lembrete na aba Ajustes da ilha: no máximo 1 vez a cada 30 dias, o primeiro 30 dias depois; arte `olhar-centro` + `xicara-de-cafe`.
- Navegar até uma seção usa `SelecaoDeConfiguracao.compartilhada`, sem mexer em `ModeloDoApp` (área do INA-F56).

## Tarefas

### Tarefa 1: núcleo — **Risco:** não
**Arquivos:**
- Criar: `Sources/InariNucleo/ApoioAoProjeto.swift`
- Criar: `Tests/InariNucleoTests/ApoioAoProjetoTests.swift`
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift`

**Interfaces:** `ApoioAoProjeto.{sponsors, chavePix, pixCopiaECola}`; `PixCopiaECola.montar(chave:nome:cidade:)`, `crc16(_:)`; `LembreteDeApoio.decidir(ligado:ultimo:agora:emReuniao:)`; `AjustesDoInari.lembrarDeApoiar`, `ultimoLembreteDeApoio`.

### Tarefa 2: telas e doc — **Risco:** não
**Arquivos:**
- Criar: `Sources/Inari/Configuracoes/SecaoApoie.swift`
- Criar: `Sources/Inari/Configuracoes/SecaoSobre.swift`
- Criar: `Sources/Inari/Telas/LembreteDeApoioView.swift`
- Mudar: `Sources/Inari/Configuracoes/Catalogo.swift`
- Mudar: `Sources/Inari/Configuracoes/ConfiguracoesView.swift`
- Mudar: `Sources/Inari/Configuracoes/JanelaDeConfiguracoes.swift`
- Mudar: `Sources/Inari/Telas/AjustesView.swift`
- Mudar: `docs/contratos.md`

## Ondas
Onda 1: Tarefa 1. Onda 2: Tarefa 2. Executadas na própria sessão (Sonnet).
