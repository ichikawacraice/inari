# Fixar a ilha aberta (INA-F70) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief da orquestradora fixa o comportamento (alfinete no topo, interruptor nos ajustes, fixada só fecha por gesto explícito, persiste); o que ele deixou aberto está em Decisões assumidas.

**Objetivo:** quem quiser deixa a ilha aberta fixa: ela não fecha ao clicar fora, ao esvaziar a lista nem no Esc.
**Arquitetura:** o ajuste `fixarAberta` mora em `AjustesDoInari` (persiste no JSON dos ajustes). A regra "este motivo fecha a ilha fixada?" é uma função pura no núcleo (`FechoDaIlha.swift`); a `JanelaDaIlha` passa cada fechamento por ela. O alfinete no topo da ilha e o interruptor em Ajustes → Ilha mexem no mesmo ajuste.
**Stack:** Swift 6, SwiftUI/AppKit, swift-testing.
**Branch:** `f70-fixar-ilha` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter "FechoDaIlhaTests|AjustesDoInariTests"` + `swift build`

## Restrições globais
- Textos com `tr("PT", "EN")`; identificadores em português sem acento.
- Nada de Xcode: `swift build`, `swift test`, `scripts/montar-app.sh`.

## Foco de revisão
- Ilha fixada e o operador clica em outro app: a ilha fica aberta e o teclado fica no outro app (o monitor global não chama `fechar`).
- Ilha fixada, revelada no modo reunião, e começa um novo compartilhamento de tela: o véu volta (hoje o "Mostrar" só se desfaz ao fechar a ilha, que fixada nunca fecha).
- Abrir Configurações com a ilha fixada: a ilha fica aberta, mas solta o teclado para a janela de configurações.
- Atalho global com a ilha fixada e sem foco: pega o foco (como hoje); com foco, fecha.

## Decisões assumidas (*assumidas, a confirmar*)
- **Motivos que fecham a ilha fixada:** Recolher (chevron) e atalho global. Não fecham: clique fora, lista vazia (fechar sozinha), Esc, abrir Configurações. Custo se errado: trocar um `case` em `fecha(por:fixada:)`.
- **Tirar o alfinete não fecha a ilha**: ela volta ao comportamento normal (o próximo clique fora fecha). Fechar no clique do alfinete seria surpresa.
- **Com o alfinete ligado, o app abre com a ilha aberta** (sem pegar o teclado). O Recolher fecha só até a próxima abertura; o alfinete continua ligado.
- **Interruptor em Ajustes → Ilha** (não Geral): mora ao lado de "Fechar sozinha", que é o mesmo assunto.

### Tarefa 1: regra do fechamento e ajuste persistido

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/FechoDaIlha.swift`
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift`
- Teste: `Tests/InariNucleoTests/FechoDaIlhaTests.swift`, `Tests/InariNucleoTests/AjustesDoInariTests.swift`

**Interfaces — Produz:**
- `public enum MotivoDeFechar: Sendable, CaseIterable { case recolher, atalho, esc, cliqueFora, listaVazia, configuracoes }`
- `public func fecha(por motivo: MotivoDeFechar, fixada: Bool) -> Bool`
- `AjustesDoInari.fixarAberta: Bool = false` (chave `fixarAberta`)

- [ ] Teste: sem fixar, todo motivo fecha; fixada, só `recolher` e `atalho`. Ajustes: padrão `false`, ida e volta preserva `true`, JSON sem a chave → `false`.
- [ ] Ver falhar, implementar, ver passar + `swift build`.

### Tarefa 2: janela, alfinete e interruptor

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/Inari/Ilha/JanelaDaIlha.swift`, `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/Configuracoes/SecaoIlha.swift`

- [ ] `fechar(_ motivo:devolverTeclado:)` consulta `fecha(por:fixada:)`; `configuracoes` com a ilha fixada só solta o teclado.
- [ ] `mostrar()` abre sem foco com `fixarAberta`.
- [ ] Alfinete (`pin` / `pin.fill`) antes do Recolher, rótulo `tr("Fixar aberta", "Keep open")` / `tr("Soltar", "Unpin")`.
- [ ] Véu: `modelo.reuniao` passando de `nil` para um motivo zera `revelarNaReuniao`.
- [ ] Toggle `tr("Manter aberta (fixada)", "Keep open (pinned)")` em Ajustes → Ilha.
- [ ] Gate + prova no app.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2
