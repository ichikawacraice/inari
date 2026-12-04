# Atalho de teclado global (INA-F6) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief do INA-F6 fixa o pedido e o critério de pronto; as escolhas que ficaram abertas estão em "Decisões assumidas".

**Objetivo:** um atalho global abre e fecha a ilha de qualquer app; com a ilha aberta e com foco, Enter faz a ação principal do cartão do topo e Esc a recusa.
**Arquitetura:** a regra (qual é o cartão do topo e o que cada tecla faz nele) é função pura no `InariNucleo`, testada. O app só traduz: Carbon `RegisterEventHotKey` para o atalho global (não pede Acessibilidade) e `JanelaDaIlha.sendEvent` para Enter/Esc, que só chegam quando a ilha é janela-chave.
**Stack:** Swift 6, SwiftPM, AppKit + SwiftUI, Carbon (HIToolbox), Swift Testing.
**Branch:** `f6-atalho-global` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- macOS 15+, sem Xcode, sem dependência nova.
- Textos da interface em PT-BR; identificadores em português sem acento.
- Não mexer em `Coordenador`, `EventoDeHook`, `InstaladorDeHooks` (área do INA-F11) nem em `Raposinha/` (INA-F12).

## Foco de revisão
- Esc com a ilha aberta **sozinha** (sem foco) e o operador digitando em outro app: nada acontece no Inari (o painel não é chave; teclas não chegam). Prova manual.
- Enter/Esc com o cursor no campo de texto do cartão da caixa: vão para o campo, não para o cartão. `sendEvent` só intercepta quando o primeiro respondedor não é `NSText`.
- Enter repetido rápido (cartão sobe para o topo e recebe o segundo Enter): a trava de 500 ms (`aceitaClique` com `ultimaMudancaNaLista`) vale para o teclado também.
- Pergunta (AskUserQuestion) no topo: Enter não responde sem escolhas; Esc não solta a pergunta (fecha a ilha). Teste `perguntaNaoDecidePeloTeclado`.
- Atalho gravado com valor desconhecido (versão futura) cai no padrão, não zera os ajustes. Teste `atalhoDesconhecidoViraPadrao`.

## Decisões assumidas
*assumidas, a confirmar* — custo se erradas: trocar uma linha de mapa ou o padrão do atalho.
- **Atalho padrão ⌃⌥I** (Inari). ⌥⌘I abre as ferramentas de desenvolvedor dos navegadores; ⌃⌥I não é atalho do macOS. Configurável em Configurações › Geral entre ⌃⌥I, ⌃⌥Espaço, ⌃⌥⌘I e Desligado (lista fixa; gravador livre de atalho fica para depois).
- **Atalho com a ilha aberta sozinha (sem foco):** pega o foco em vez de fechar; segundo toque fecha. Fechada → abre com foco.
- **Cartão do topo** = primeiro ainda sem desfecho na ordem da tela: troca sugerida, lembretes, caixa por arquivo (não respondidos), pendências de hook (sem desfecho), GitHub. Só na aba "Precisa de você".
- **Mapa Enter / Esc:**
  | Cartão | Enter | Esc |
  |---|---|---|
  | Troca sugerida | Trocar | Agora não |
  | Lembrete | Confirmar | Adiar 10 min |
  | Caixa por arquivo | Seguir a recomendação / Ciente (se houver) | fecha a ilha (não tem recusa) |
  | Permissão | Permitir | Negar |
  | Pergunta (AskUserQuestion) | nada | fecha a ilha |
  | Esperando você / Turno falhou | Abrir sessão | Dispensar |
  | GitHub | Abrir | Dispensar |
  | Nenhum cartão | nada | fecha a ilha |
- Outras abas (Contas, Ajustes): Enter/Esc mantêm o comportamento de hoje (Esc fecha).

## Tarefa 1: regra do teclado e ajuste do atalho (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/TecladoDaIlha.swift`
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift` (campo `atalho`)
- Teste: `Tests/InariNucleoTests/TecladoDaIlhaTests.swift`, `Tests/InariNucleoTests/AjustesDoInariTests.swift`

**Interfaces — Produz:**
```swift
public enum AtalhoDaIlha: String, Codable, Sendable, CaseIterable {
    case controleOpcaoI, controleOpcaoEspaco, controleOpcaoComandoI, desligado
    public var rotulo: String            // "⌃⌥I", "⌃⌥Espaço", "⌃⌥⌘I", "Desligado"
    public var codigoDaTecla: UInt32?    // kVK_ANSI_I = 34, kVK_Space = 49; nil se desligado
    public var modificadores: UInt32     // Carbon: controlKey 0x1000, optionKey 0x800, cmdKey 0x100
}
public enum TeclaDaIlha: Sendable { case enter, esc }
public enum CartaoDoTopo: Equatable, Sendable {
    case troca
    case lembrete(TipoDeLembrete)
    case caixa(id: String, temRecomendacao: Bool)
    case pendencia(id: UUID, acoes: [Acao])
    case github(id: String)
}
public enum GestoDoTeclado: Equatable, Sendable {
    case trocar, dispensarTroca
    case confirmarLembrete(TipoDeLembrete), adiarLembrete(TipoDeLembrete)
    case aceitarRecomendacao(id: String)
    case agir(Acao, pendencia: UUID)
    case abrirGitHub(id: String), dispensarGitHub(id: String)
    case fecharIlha, nada
}
public func cartaoDoTopo(
    temSugestao: Bool, lembretes: [TipoDeLembrete], caixa: [CartaoDaCaixa], respondidos: Set<String>,
    itens: [Caixa.Item], github: [AvisoDoGitHub]
) -> CartaoDoTopo?
public func gesto(para tecla: TeclaDaIlha, em topo: CartaoDoTopo?) -> GestoDoTeclado
```
`AjustesDoInari.atalho: AtalhoDaIlha = .controleOpcaoI`, chave `atalho`; valor desconhecido → padrão (`try? decodeIfPresent`).
`cartaoDoTopo`: caixa conta só fora de `respondidos`; `temRecomendacao = respostaDaRecomendacao(c) != nil`; item conta só com `desfecho == nil`, `acoes = cartao(de: item.pendencia).acoes`.

- [x] **Passo 1: testes que falham** (`TecladoDaIlhaTests`):
  - `ordemDoTopo`: com sugestão → `.troca`; sem sugestão e lembrete `.agua` → `.lembrete(.agua)`; caixa respondida é pulada; item com desfecho é pulado; só GitHub → `.github(id:)`; tudo vazio → `nil`.
  - `permissaoEnterPermiteEscNega`: `.pendencia(id, [.permitir,.negar,.abrirNoClaude])` → enter `.agir(.permitir, …)`, esc `.agir(.negar, …)`.
  - `perguntaNaoDecidePeloTeclado`: `[.responder,.abrirNoClaude]` → enter `.nada`, esc `.fecharIlha`.
  - `avisoDeSessaoAbreEDispensa`: `[.abrirNoClaude,.dispensar]` → `.agir(.abrirNoClaude)`, `.agir(.dispensar)`.
  - `caixaSemRecomendacao`: `temRecomendacao:false` → enter `.nada`, esc `.fecharIlha`; com → `.aceitarRecomendacao`.
  - `semCartao`: nil → enter `.nada`, esc `.fecharIlha`.
  - `trocaLembreteGitHub`: os seis gestos do mapa.
  - `rotulosDoAtalho`: `.controleOpcaoI.rotulo == "⌃⌥I"`, `codigoDaTecla == 34`, `modificadores == 0x1800`; `.desligado.codigoDaTecla == nil`.
  - Em `AjustesDoInariTests`: `atalhoPadrao` (`AjustesDoInari().atalho == .controleOpcaoI`), `atalhoDesconhecidoViraPadrao` (`{"atalho":"xyz","som":false}` → atalho padrão e `som == false`), ida e volta com `.desligado`.
- [x] **Passo 2: ver falhar** — `swift test --filter "TecladoDaIlhaTests|AjustesDoInariTests"` → não compila (símbolos ausentes).
- [x] **Passo 3: implementar** as interfaces acima.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: regra do teclado da ilha e ajuste do atalho (INA-F6)`

## Tarefa 2: atalho global, Enter/Esc na ilha e escolha em Configurações (app)

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/Inari/Ilha/AtalhoGlobal.swift`
- Mudar: `Sources/Inari/Ilha/JanelaDaIlha.swift`, `Sources/Inari/AppInari.swift`, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Configuracoes/SecaoGeral.swift`

**Interfaces — Consome:** Tarefa 1 inteira. **Produz:**
- `@MainActor final class AtalhoGlobal` — `init(aoDisparar: @escaping @MainActor () -> Void)`; `func registrar(_ atalho: AtalhoDaIlha)` (desfaz o anterior; `desligado` só desfaz). Carbon: `InstallEventHandler(GetApplicationEventTarget(), …, kEventClassKeyboard/kEventHotKeyPressed)` uma vez + `RegisterEventHotKey(codigo, modificadores, EventHotKeyID(signature: 'INRI', id: 1), GetApplicationEventTarget(), 0, &ref)`. Falha no registro (atalho em uso por outro app): `NSLog` e segue.
- `ModeloDoApp.cartaoDoTopo: CartaoDoTopo?` (monta pela função da Tarefa 1 com `contas.sugestao`, `lembretes`, `cartoesDaCaixa`, `Set(respondidosDaCaixa.keys)`, `caixa.itens`, `github.avisos`).
- `ModeloDoApp.executar(_ g: GestoDoTeclado) -> Bool` — checa `aceitaClique(agora: Date(), ultimaMudanca: ultimaMudancaNaLista)` antes; chama `contas.aceitarSugestao()`/`dispensarSugestao()`, `confirmarLembrete`/`adiarLembrete`, `aceitarRecomendacao(id, mudouEm:)`, `agir(acao, em: pendencia, mudouEm:)` (pendência achada em `caixa.itens`), `github.abrir`/`dispensar`. `.fecharIlha`/`.nada` devolvem `false` (a janela trata).
- `ModeloDoApp`: `@ObservationIgnored var aoMudarAtalho: (AtalhoDaIlha) -> Void = { _ in }`, chamado no `didSet` de `ajustes` quando `atalho` muda.
- `JanelaDaIlha.atalhoGlobal()` — fechada → `abrir(sozinha:false, aba:nil)`; aberta e não chave → `pegarTeclado()`; aberta e chave → `fechar()`.
- `JanelaDaIlha.sendEvent(_:)` — `keyDown` sem modificadores (fora `.numericPad`/`.function`), `estado.aberta`, `estado.aba == .precisaDeVoce`, `firstResponder` não é `NSText`, `keyCode` 36/76 → `.enter`, 53 → `.esc`: calcula `gesto(para:em: modelo.cartaoDoTopo)`; `.fecharIlha` → `fechar()`; `.nada` → engole; demais → `modelo.executar`; troca aceita (`.trocar`) também põe `estado.aba = .contas` (como o botão). Senão, `super.sendEvent`.
- `AppDelegate.iniciar()` cria o `AtalhoGlobal` com `{ ilha?.atalhoGlobal() }`, registra `modelo.ajustes.atalho` e liga `modelo.aoMudarAtalho`.
- `SecaoGeral`: `Picker("Atalho para abrir a ilha", selection: $modelo.ajustes.atalho)` com `AtalhoDaIlha.allCases` e `rotulo`, abaixo de "Som ao chegar aviso".

- [x] **Passo 1: implementar** (a regra já está testada na Tarefa 1; aqui é cola de AppKit/Carbon, sem teste automático).
- [x] **Passo 2: ver compilar** — `swift build` → 0 erros; `swift test --filter "TecladoDaIlhaTests|AjustesDoInariTests"` → PASS.
- [x] **Passo 3: prova na máquina** (dona): `scripts/montar-app.sh`, fechar o Inari instalado, abrir `build/Inari.app` (um só Inari). Com o Safari na frente: ⌃⌥I abre a ilha, ⌃⌥I fecha e o Safari recebe o teclado. Com cartão de permissão de teste no topo: Enter → "Permitido"; outro: Esc → "Negado". Ilha aberta sozinha, digitando no Safari: Esc não faz nada no Inari. Atalho trocado para Desligado: ⌃⌥I não abre.
- [x] **Passo 4: commit** — `feat: atalho global e Enter/Esc no cartão do topo (INA-F6)`

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2

## Andamento
- Tarefa 1: feita (onda 1, commit 8ba3907, `swift test --filter "TecladoDaIlhaTests|AjustesDoInariTests"` → 17/17, `swift build` ok)
- Decisão: `controleOpcaoComandoI` usa modificadores `0x1900` (⌃⌥⌘) — soma das constantes Carbon — custo se errado: o atalho alternativo não dispara.
- Decisão: Tarefa 2 feita pela dona, sem executor — cola curta de AppKit/Carbon que depende do contexto da janela — custo: nenhum além de não ter segundo par de olhos (autorrevisão).
- Tarefa 2: feita (onda 2, `swift build` ok; prova na máquina abaixo)
- Prova na máquina (04/12, `build/Inari.app` sozinho, Chrome na frente): ⌃⌥I abre (janela 360×62 → 760×220) e fecha, o Chrome fica na frente; pedido de permissão de teste pelo `inari-hook` abriu a ilha sozinha e Esc/Enter entregues ao processo do Inari **sem foco** não decidiram nada (hook seguiu esperando); ⌃⌥I pegou o foco e Enter → `{"behavior":"allow"}`; noutro pedido, Esc → `{"behavior":"deny","message":"Negado pelo operador no Inari"}`; com `atalho: desligado` gravado, ⌃⌥I não abre. Enter/Esc da prova foram entregues por `CGEvent.postToPid` ao Inari (o operador usava a máquina; teclas no sistema cairiam no app dele).
