# Notificação do sistema quando uma dona entrega, para ou pergunta (INA-F91) — plano

Desenho: dispensado — o pedido (ICH-Q47, brief de 06/12) já fixa gatilhos, formatos das linhas, marcador por projeto, clique e chave nos Ajustes.

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** o Inari avisa o operador por notificação do macOS a cada entrega, parada ou pergunta nova das donas, em qualquer projeto do kit (decisão ICH-Q47).
**Arquitetura:** a regra pura mora no núcleo (`AvisosDasDonas.swift`): recebe a leitura do kit e o marcador por projeto, devolve os avisos e o marcador novo. O app (`ModeloDeSessoes.recarregar`, logo após ler o kit e antes de unir com as sessões do app Claude, que leva dezenas de segundos) chama a regra, grava o marcador em `~/Library/Application Support/Inari/avisos-das-donas.json` e entrega os avisos a `NotificadorDoSistema` (`UNUserNotificationCenter`). O clique abre a ilha na aba Sessões (entrega) ou Perguntas (pergunta).
**Stack:** Swift 6, SwiftPM, swift-testing, UserNotifications.
**Branch:** `f91-notificar-donas` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- Textos da interface por `tr(pt, en)`; identificadores em português sem acento.
- Sem o kit instalado (sem `itens/` nem `perguntas/`), nada quebra e nada notifica.
- Formatos (do pedido): `INA-F7 · 🟢 entregou · PR #12` · `INA-F7 · 🟢 entregou em parte` · `INA-F7 · 🔴 parada · <resultado curto>` · `INA-F7 · 🟡 aguarda · INA-Q3 <título>`. O título do item vai no corpo.

## Foco de revisão
- Primeira abertura com dezenas de entregas antigas → nenhuma notificação (marcador nasce em "agora").
- Ajuste desligado → nada sai, mas o marcador avança (religar não despeja o atrasado).
- Pergunta aberta sem `item` → não notifica (é do operador com a orquestradora, não de dona).
- Muitas novidades de uma vez (app ficou fechado) → no máximo 5 notificações, mais uma "e mais N".
- Entrega regravada com o mesmo `entrega.em` → não repete.

## Decisões assumidas
- *Assumida, a confirmar:* marcador = maior instante já visto por projeto; projeto novo usa o `inicio` gravado na primeira abertura. Custo se errado: um evento gravado com `em` menor que o marcador (relógio fora de ordem) se perde.
- *Assumida, a confirmar:* teto de 5 notificações por leitura + 1 resumo. Custo: o operador vê o resumo e abre a aba.
- *Assumida, a confirmar:* chave em Ajustes › Geral, "Avisar quando uma dona entrega, para ou pergunta", ligada por padrão.
- Resultado curto da parada: primeira linha do `resultado`, até 80 caracteres com "…".

### Tarefa 1: regra dos avisos no núcleo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/AvisosDasDonas.swift`
- Teste: `Tests/InariNucleoTests/AvisosDasDonasTests.swift`

**Interfaces:**
- Produz:
  - `public struct MarcadorDeAvisos: Codable, Sendable, Equatable { public var inicio: Date; public var projetos: [String: Date] }`
  - `public enum DestinoDoAviso: String, Sendable { case sessoes, perguntas }`
  - `public struct AvisoDeDona: Sendable, Equatable { public let id: String; public let titulo: String; public let corpo: String; public let destino: DestinoDoAviso; public let em: Date }`
  - `public func avisosDasDonas(itens: [ItemDoKit], perguntas: [PerguntaDoKit], marcador: MarcadorDeAvisos?, agora: Date, teto: Int = 5) -> (avisos: [AvisoDeDona], marcador: MarcadorDeAvisos)`
- Marcador `nil` → zero avisos e `MarcadorDeAvisos(inicio: agora, projetos: [:])`.
- Corte do projeto = `marcador.projetos[p] ?? marcador.inicio`; evento conta se `em > corte`. Novo corte = maior `em` visto (nunca recua).
- Ordem por `em` crescente; acima do teto, os `teto` primeiros + um aviso `id: "resumo"`, título `tr("Inari · mais N novidades das donas", "Inari · N more updates from owner sessions")`, destino `.sessoes`.

- [ ] **Passo 1: testes que falham** — `primeiraAberturaNaoAvisa`; `entregaNovaAvisaComPR`; `parcialSemPR`; `paradaComResultadoCurto`; `perguntaComItemAvisa`; `perguntaSemItemNaoAvisa`; `naoRepete`; `tetoComResumo`.
- [ ] **Passo 2: ver falhar** — `swift test --filter AvisosDasDonasTests`.
- [ ] **Passo 3: implementar.** Rótulo do item da pergunta: `F7` ou `INA-F7`; sem a sigla, prefixar `"\(sigla)-"`.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [ ] **Passo 5: commit** — `feat: regra dos avisos das donas (INA-F91)`

### Tarefa 2: ajuste, marcador gravado e notificação no app

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift` (`avisarDonas = true`)
- Mudar: `Tests/InariNucleoTests/AjustesDoInariTests.swift` (`avisarDonasPadraoEVolta`)
- Mudar: `Sources/InariNucleo/Caminhos.swift` (`avisosDasDonas` → `avisos-das-donas.json`)
- Criar: `Sources/Inari/NotificadorDoSistema.swift` (`UNUserNotificationCenterDelegate`; `pedirPermissao()`, `mostrar(_:)`, `aoClicar`)
- Mudar: `Sources/Inari/ModeloDeSessoes.swift` (em `aplicar` completo: regra + marcador + `aoAvisar`)
- Mudar: `Sources/Inari/ModeloDoApp.swift` (liga notificador, ajuste e clique → `pedirParaAbrir(aba:)`)
- Mudar: `Sources/Inari/Configuracoes/SecaoGeral.swift` (o Toggle)

- [ ] **Passo 1–4:** teste do ajuste, ver falhar, implementar, `swift test --filter "AjustesDoInariTests|AvisosDasDonasTests"` + `swift build` + `scripts/montar-app.sh`.
- [ ] **Passo 5: commit** — `feat: notificação do sistema quando uma dona entrega, para ou pergunta (INA-F91)`

### Tarefa 3: prova no app

**Risco:** não
**Depende de:** Tarefa 2
- [ ] `build/Inari.app` com `ICHIKAWA_HOME` de teste: entrega nova e pergunta com item → notificações e clique na aba certa; chave desligada → nada. Depois `scripts/voltar-para-develop.sh`.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2 · Onda 3: Tarefa 3

## Andamento

- 06/12 02:05 (SP): Tarefas 1 e 2 feitas; 1172 testes verdes, `swift build` e `scripts/montar-app.sh` limpos.
- Prova no app (kit de prova em `ICHIKAWA_HOME`): primeira abertura não avisou a entrega antiga; entrega nova (F2, PR #12) e pergunta com item (Q3) avançaram o marcador. Achado: a união com as sessões do app Claude levou mais de 40 s, por isso o aviso sai antes dela.
- Sem prova visual do banner nem do clique: a tela bloqueou e outra sessão abriu o build dela no meio da prova. O macOS mostrou o pedido de permissão de notificação do Inari; o operador precisa clicar em Permitir.
- 06/12 02:10 (SP), segunda versão do pedido (`2026-12-06-pedido-do-ichikawa-plugins-notificar-entregas.md`): pergunta aberta sem item também avisa, como `INA-Q3 · 🟡 aguarda · <título>`; o clique numa entrega abre a aba Sessões com a seção Entregues aberta e rolada até ela. Formato dos JSON do kit intocado. O aviso sai só no macOS; na ilha, a reação da raposinha vem da INA-F92 (`humor.donaEntregou(em:)`).
