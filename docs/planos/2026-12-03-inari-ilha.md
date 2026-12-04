# INA-F3 · Ilha no topo, laranja e lembretes — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** trocar o painel e o balão por uma ilha preta presa ao topo da tela, que cresce da pílula até o quadro inteiro, com modos compacto e normal, escolha de tela e lembretes de água e de alongar.
**Arquitetura:** um `NSPanel` sem borda (`JanelaDaIlha`) preso ao topo da tela escolhida; a janela só muda de tamanho nos extremos da animação, e a forma (pílula → quadro) anima dentro dela em SwiftUI. As contas (tamanhos, tela, agenda dos lembretes, chegada de avisos) são funções puras no `InariNucleo`, com teste; o app só desenha. ADR: `docs/adr/2026-12-03-ilha-janela-que-segue-a-forma.md`.
**Stack:** Swift 6.1, SwiftPM, AppKit + SwiftUI, Swift Testing, macOS 15+.
**Branch:** `feat/ilha` a partir de `origin/develop` **depois** do merge do PR #1 (`feat/contas`).
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build` (do CLAUDE.md). Fim: `swift test` + `scripts/montar-app.sh`.

## Desenho (aprovado em INA-Q16)

Brief: `~/.claude/ichikawa/briefs/inari/2026-12-03-INA-F3.md`. Protótipo: artefato `0e9db7f6-35c5-43ee-8b17-c394d537f0ec` (`project/Main.dc.html`). Valores copiados de lá:

| | Normal | Compacto |
|---|---|---|
| Fechada | 300 × 32 pt (ou a altura do notch, se maior), cantos de baixo 14 | igual |
| Largura aberta | 700 | 620 |
| Altura aberta | `clamp(42 + conteúdo + 12, 190, 560)` | `clamp(…, 140, 560)` |
| Raposinha aberta | 80 pt em (22, 46) | 56 pt em (22, 46) |
| Coluna do conteúdo | começa em x = 128 | x = 100 |
| Botão | 28 pt, texto 12 | 26 pt, texto 12 |
| Aviso | cartão | linha de 38 pt |
| Linha de conta | 46 pt | 34 pt |
| Linha de ajuste | 42 pt | 34 pt |
| Espaço entre avisos | 8 | 6 |

- Cantos de baixo abertos: 28. Topo de 40 pt com ícones de 44 × 30 (cápsula `#262422` na aba ativa): sino (+ ponto laranja se houver aviso), pessoa; à direita engrenagem e seta para cima (Recolher). Raposinha fechada: 28 pt em (10, 2). Fechada à direita: ponto laranja 8 pt + número, negrito 13.
- Coluna esquerda: raposinha, e embaixo dela "Inari" (14, negrito) e o estado (12, `#A8A29E`): "N esperando" / "N contas" / "ajustes" / "tudo seguindo".
- Cores: laranja `#F47B20`, preto `#000`, cartão `#161514`, texto `#F5F5F4`, secundário `#A8A29E`, trilho `#2E2B28`, contorno `#57534E`, texto sobre laranja `#141210`, vermelho da barra `#F87171`.
- Animação ao abrir: largura 0–380 ms (mola, leve passada); altura 60–500 ms; raposinha cresce e desce junto (420–440 ms); topo, nome e cartões entram (opacidade + 6 pt de cima) a partir de 260 ms, 60 ms entre um e outro. Fechar: o inverso em ~300 ms. "Reduzir movimento": só esmaecer (180 ms), sem mudar tamanho com mola.
- Aviso normal: título (13 negrito) + resumo (12, secundário, corta com …) + "quando" à direita (11); código em mono 12 sobre preto, cantos 7; texto 13; botões: principal laranja cheio com texto `#141210`, secundário contorno 1,5 `#57534E`; "Abrir sessão" à direita, texto secundário. Compacto: linha 38 pt, cantos 10: ponto, título, resumo cortado, dois botões de 26.
- Lembrete: cartão laranja cheio, texto `#141210`, botões "Bebi"/"Alonguei" (preto cheio, texto claro) e "Adiar 10 min" (contorno `#141210`). Vem antes dos avisos.
- Contas: um cartão `#161514`; linha em grade `82 | 1fr | 1fr | 70`: nome, barra 5 h, barra semana, "EM USO" (pílula laranja, 10 pt) ou "Trocar" (contorno laranja, 26 pt). Rótulo da barra: normal "5 h · 23:40" / "semana · seg"; compacto "5 h" / "sem". Barra de 5 h laranja, vermelha a partir de 85 %; semana clara.
- Ajustes: dois cartões lado a lado, título em laranja 10 pt maiúsculo. LEMBRETES: Beber água · 60 min [chave], Levantar e alongar · 50 min [chave], "Só entre 09:00 e 19:00, seg a sex". ILHA: Tamanho [Compacto | Normal], Tela [lista], Abrir sozinha com aviso [chave], Som [chave], Abrir ao ligar o Mac [chave]. Embaixo, largura toda: hooks do Claude Code e "Sair do Inari".

## Restrições globais

- Textos da interface em PT-BR; identificadores em português sem acento (CLAUDE.md).
- Nada de Xcode: `swift build`, `swift test`, `scripts/montar-app.sh`.
- Fora do escopo: hook, socket, `Coordenador`, lógica de Contas (`LeitorDeCotas`, `TrocaDeConta`, `ModeloDeContas` além de leitura). Só apresentação.
- Teste espera por evento, nunca por relógio: o tempo entra como parâmetro (`agora: Date`).
- Sem dependência nova.

## Foco de revisão

1. Tela escolhida desligada (monitor externo desconectado) → a ilha vai para a principal e volta sozinha quando a tela religa. Teste em `EscolhaDeTelaTests`.
2. Lembrete que vence de madrugada, no fim de semana ou com o Mac dormindo → não dispara fora de 09:00–19:00 seg–sex; ao acordar atrasado, dispara uma vez só. Teste em `AgendaDeLembretesTests`.
3. Oito contas ou dez avisos → altura para em 560 e a coluna rola; nunca passa da tela. Teste em `GeometriaDaIlhaTests` (teto) + conferência no app.
4. Aviso que chega com a ilha aberta não troca o cartão sob o cursor: a trava de 500 ms (`Caixa.ultimaMudanca`) continua valendo na lista. Teste existente `TravaDeCliqueTests`; conferir que a `IlhaView` passa `modelo.caixa.ultimaMudanca`.
5. Ajustes gravados de uma versão antiga (sem chave nova) → abre com os padrões, não zera tudo. Teste em `AjustesDaIlhaTests`.

## Decisões assumidas (*assumidas, a confirmar*)

- **Some o ícone da barra de menus.** A pílula faz o papel dele (o coucou também não tem ícone). Custo se errado: devolver o `NSStatusItem` é uma tarefa pequena.
- **Janela segue a forma, forma anima dentro** (ADR). Alternativa recusada: animar o `frame` do `NSWindow` (treme e não acompanha a mola do SwiftUI).
- **Clique fora fecha** a ilha aberta, também a que abriu sozinha. Aberta sozinha, ela não rouba o foco (não vira janela-chave); a que o operador abriu vira chave (Esc fecha).
- **Aberta sozinha fecha sozinha** 1,5 s depois que a lista esvazia, se o mouse não estiver em cima.
- **Aviso de cota** (antes, balão de uma linha): abre a ilha na aba Contas, se ela estiver fechada, sem aviso pendente e com "Abrir sozinha" ligado; o texto aparece no topo da aba.
- **Pergunta com opções no modo compacto** vira cartão normal (as opções não cabem numa linha de 38 pt).
- **"Som e abrir ao ligar o Mac"** do protótipo vira duas linhas (Som; Abrir ao ligar o Mac): são duas coisas. Som = `NSSound(named: "Tink")` ao chegar aviso.
- **Lembretes:** contam a partir do início da janela (09:00) ou da última confirmação; "Bebi"/"Alonguei" zera; "Adiar 10 min" empurra 10 min. Fora da janela não dispara; o próximo é o início da próxima janela + intervalo. Ligados por padrão.
- **Tela "mouse":** a ilha vai para a tela do mouse a cada abertura e a cada aviso; parada, fica onde está.
- **Tela guardada pelo nome do macOS** (`localizedName`), porque o id da tela muda ao religar. Duas telas com o mesmo nome: vale a primeira.
- **Altura fechada:** `max(32, safeAreaInsets.top)` para cobrir o notch inteiro em qualquer MacBook.
- Some o `EstadoDoBalao` (e os testes dele): sem balão, a regra "não trocar o cartão sob o cursor" já é a trava da lista.

## Mapa de arquivos

| Arquivo | Responsabilidade |
|---|---|
| `Sources/InariNucleo/GeometriaDaIlha.swift` (novo) | `ModoDaIlha`, `MedidasDaIlha`, tamanho aberto/fechado |
| `Sources/InariNucleo/AjustesDaIlha.swift` (novo) | ajustes gravados (Codable com padrões) |
| `Sources/InariNucleo/EscolhaDeTela.swift` (novo) | `PreferenciaDeTela`, `DescricaoDeTela`, `escolherTela` |
| `Sources/InariNucleo/Lembretes.swift` (novo) | `TipoDeLembrete`, `AgendaDeLembretes` |
| `Sources/InariNucleo/Interacao.swift` | + `ChegadaDeAvisos`; − `EstadoDoBalao` (Tarefa 5) |
| `Sources/InariNucleo/ApresentacaoDeContas.swift` | + campos numéricos na `LinhaDeConta` |
| `Sources/Inari/Ilha/Paleta.swift` (novo) | cores e estilos de botão |
| `Sources/Inari/Ilha/JanelaDaIlha.swift` (novo) | `NSPanel`, tela, tamanho, clique fora, abrir sozinha |
| `Sources/Inari/Ilha/IlhaView.swift` (novo) | forma, animação, topo, coluna esquerda, conteúdo que mede a altura |
| `Sources/Inari/Ilha/EstadoDaIlha.swift` (novo) | `@Observable` aberta/aba/fase, ponte entre janela e vista |
| `Sources/Inari/Lembretes/RelogioDeLembretes.swift` (novo) | acorda no próximo lembrete e entrega ao modelo |
| `Sources/Inari/ModeloDoApp.swift` | ajustes, lembretes ativos, aviso de cota → pedido de abrir |
| `Sources/Inari/AppInari.swift` | cria a `JanelaDaIlha` no lugar do `ItemDaBarra` |
| `Sources/Inari/Telas/CartaoView.swift` | cartão normal e linha compacta, cores novas |
| `Sources/Inari/Telas/CartaoDeLembreteView.swift` (novo) | cartão laranja do lembrete |
| `Sources/Inari/Telas/ContasView.swift` | cartão de linhas com barras |
| `Sources/Inari/Telas/AjustesView.swift` | dois cartões + hooks + sair |
| Apagar: `ItemDaBarra.swift`, `JanelaBalao.swift`, `JanelaPainel.swift`, `Telas/PainelView.swift` | |
| `docs/adr/2026-12-03-ilha-janela-que-segue-a-forma.md` (já escrito) | decisão da janela |
| `README.md` | uso novo (sem ícone na barra; ajustes) |

---

### Tarefa 1: geometria e ajustes da ilha (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/GeometriaDaIlha.swift`, `Sources/InariNucleo/AjustesDaIlha.swift`
- Teste: `Tests/InariNucleoTests/GeometriaDaIlhaTests.swift`, `Tests/InariNucleoTests/AjustesDaIlhaTests.swift`

**Interfaces — Produz:**
```swift
public enum ModoDaIlha: String, Codable, Sendable, CaseIterable { case compacto, normal }
public struct MedidasDaIlha: Sendable, Equatable {
    public var largura, alturaMinima, raposinha, inicioDoConteudo, botao, linhaDeAviso,
               linhaDeConta, linhaDeAjuste, espacoEntreAvisos: CGFloat
    public static func de(_ modo: ModoDaIlha) -> MedidasDaIlha
    public static let larguraFechada: CGFloat = 300
    public static let alturaFechadaMinima: CGFloat = 32
    public static let alturaMaxima: CGFloat = 560
    public static let topo: CGFloat = 40         // barra de ícones
    public static let margemDoConteudo: CGFloat = 42 // topo do conteúdo
    public static let rodape: CGFloat = 12
}
/// Altura aberta para um conteúdo medido: clamp(42 + conteudo + 12, alturaMinima, 560).
public func alturaAberta(conteudo: CGFloat, modo: ModoDaIlha) -> CGFloat
/// max(32, notch).
public func alturaFechada(notch: CGFloat) -> CGFloat

public struct AjustesDaIlha: Codable, Sendable, Equatable {
    public var modo: ModoDaIlha = .normal
    public var tela: String = "comNotch"   // PreferenciaDeTela.codigo (Tarefa 2); ver nota
    public var abrirSozinha = true
    public var som = true
    public var lembrarAgua = true
    public var lembrarAlongar = true
    public init() {}
    // init(from:) decodifica cada chave com decodeIfPresent e cai no padrão.
}
```
Nota: `PreferenciaDeTela` nasce na Tarefa 2, que corre na mesma onda. Para não haver dependência, `AjustesDaIlha` guarda o código em texto (`PreferenciaDeTela.codigo`/`init(codigo:)`); a conversão fica no app.

- [ ] **Passo 1: testes que falham** — `GeometriaDaIlhaTests`: `MedidasDaIlha.de(.normal)` tem largura 700, alturaMinima 190, raposinha 80, inicioDoConteudo 128, botao 28, linhaDeAviso 0 (não se aplica: use 0), linhaDeConta 46, linhaDeAjuste 42, espacoEntreAvisos 8; `.compacto` → 620, 140, 56, 100, 26, 38, 34, 34, 6. `alturaAberta(conteudo: 50, modo: .normal) == 190`; `alturaAberta(conteudo: 50, modo: .compacto) == 140`; `alturaAberta(conteudo: 300, modo: .normal) == 354`; `alturaAberta(conteudo: 900, modo: .normal) == 560`. `alturaFechada(notch: 0) == 32`, `alturaFechada(notch: 37) == 37`. `AjustesDaIlhaTests`: `AjustesDaIlha()` tem os padrões acima; decodificar `{"modo":"compacto"}` dá modo compacto e o resto padrão; decodificar `{}` dá `AjustesDaIlha()`; ida e volta JSON preserva tudo.
- [ ] **Passo 2: ver falhar** — `swift test --filter "GeometriaDaIlhaTests|AjustesDaIlhaTests"` → erro de compilação (tipos inexistentes).
- [ ] **Passo 3: implementar** os tipos acima.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [ ] **Passo 5: commit** — `feat: medidas e ajustes da ilha`

### Tarefa 2: escolha de tela (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/EscolhaDeTela.swift`
- Teste: `Tests/InariNucleoTests/EscolhaDeTelaTests.swift`

**Interfaces — Produz:**
```swift
public enum PreferenciaDeTela: Sendable, Equatable, Hashable {
    case comNotch            // "MacBook (com notch)"
    case nome(String)        // uma tela pelo nome do macOS
    case mouse               // "A tela onde está o mouse"
    case principal           // "A tela principal"
    public var codigo: String          // "comNotch" | "nome:<nome>" | "mouse" | "principal"
    public init(codigo: String)        // desconhecido → .comNotch
}
public struct DescricaoDeTela: Sendable, Equatable {
    public var id: UInt32; public var nome: String
    public var temNotch: Bool; public var principal: Bool; public var temMouse: Bool
    public init(id: UInt32, nome: String, temNotch: Bool, principal: Bool, temMouse: Bool)
}
/// Id da tela onde a ilha mora. Preferida ausente → a principal; sem principal marcada → a primeira; lista vazia → nil.
public func escolherTela(_ pref: PreferenciaDeTela, entre telas: [DescricaoDeTela]) -> UInt32?
```
- [ ] **Passo 1: testes que falham** — com `mac = (1, "Tela integrada", notch, principal)` e `ext = (2, "LG HDR WQHD", sem notch)`: `.comNotch` → 1; `.nome("LG HDR WQHD")` → 2; `.nome("LG HDR WQHD")` só com `[mac]` → 1 (caiu na principal) e com `[mac, ext]` de novo → 2 (voltou sozinha); `.comNotch` só com `[ext principal]` → 2; `.mouse` com `temMouse` em ext → 2; `.principal` → a marcada principal; `[]` → nil; `PreferenciaDeTela(codigo: x.codigo) == x` para os quatro casos (nome com ":" dentro incluso); `PreferenciaDeTela(codigo: "lixo") == .comNotch`.
- [ ] **Passo 2: ver falhar** — `swift test --filter EscolhaDeTelaTests` → erro de compilação.
- [ ] **Passo 3: implementar.**
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [ ] **Passo 5: commit** — `feat: escolha da tela da ilha`

### Tarefa 3: agenda dos lembretes (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/Lembretes.swift`
- Teste: `Tests/InariNucleoTests/AgendaDeLembretesTests.swift`

**Interfaces — Produz:**
```swift
public enum TipoDeLembrete: String, Sendable, CaseIterable, Codable {
    case agua, alongar
    public var intervalo: TimeInterval   // agua 60 min, alongar 50 min
    public var titulo: String            // "Hora da água" | "Hora de levantar e alongar"
    public var resumo: String            // "faz 60 min desde o último copo" | "faz 50 min sentado"
    public var confirmar: String         // "Bebi" | "Alonguei"
}
public struct AgendaDeLembretes: Sendable {
    public static let adiamento: TimeInterval = 600
    public static let inicio = 9, fim = 19   // horas; seg a sex
    /// `intervalos`/`semJanela`: só para a prova manual (INARI_LEMBRETE_SEGUNDOS); padrão = intervalos do tipo e janela 09–19 seg–sex.
    public init(agora: Date, fuso: TimeZone = .current, intervalos: [TipoDeLembrete: TimeInterval] = [:], semJanela: Bool = false)
    /// Quando o `tipo` vence a seguir (sempre dentro de uma janela de trabalho).
    public func proximo(_ tipo: TipoDeLembrete) -> Date
    /// Tipos vencidos em `agora` (ligados), cada um uma vez; marca como mostrado até `confirmar` ou `adiar`.
    public mutating func vencidos(agora: Date, ligados: Set<TipoDeLembrete>) -> [TipoDeLembrete]
    public mutating func confirmar(_ tipo: TipoDeLembrete, agora: Date)   // próximo = agora + intervalo, ajustado à janela
    public mutating func adiar(_ tipo: TipoDeLembrete, agora: Date)       // próximo = agora + 600 s
    /// Menor `proximo` entre os ligados que ainda não estão na tela; nil se nenhum.
    public func proximoDespertar(ligados: Set<TipoDeLembrete>) -> Date?
}
```
Regra de ajuste à janela: candidato `c`; se `c` cai em seg–sex entre 09:00 (inclusive) e 19:00 (exclusive), vale `c`; senão vale o próximo início de janela (seg–sex 09:00) + intervalo. O `init` agenda cada tipo como `ajustar(agora + intervalo)`.
- [ ] **Passo 1: testes que falham** (fuso fixo `America/Sao_Paulo`, datas montadas por `DateComponents`): qua 10:00 → `proximo(.agua)` = qua 11:00, `proximo(.alongar)` = qua 10:50; qua 18:30 → `proximo(.agua)` = qui 10:00; sex 18:30 → seg 10:00; sáb 12:00 → seg 10:00 (água) e seg 09:50 (alongar); `vencidos(qua 11:00, ligados: [.agua, .alongar])` depois de init qua 10:00 → `[.alongar, .agua]` (ordem do vencimento) e uma segunda chamada em 11:05 → `[]` (já mostrado); `confirmar(.agua, agora: 11:05)` → `proximo(.agua)` = 12:05; `adiar(.agua, agora: 11:05)` → 11:15 e volta a vencer em 11:15; Mac dormiu de 10:00 a 15:00 → `vencidos(15:00)` devolve cada tipo uma vez; desligado (`ligados: [.agua]`) → `.alongar` nunca vem e `proximoDespertar` ignora; `semJanela: true, intervalos: [.agua: 30]` em sáb 03:00 → `proximo(.agua)` = sáb 03:00:30.
- [ ] **Passo 2: ver falhar** — `swift test --filter AgendaDeLembretesTests` → erro de compilação.
- [ ] **Passo 3: implementar** com `Calendar(identifier: .gregorian)` no fuso dado.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [ ] **Passo 5: commit** — `feat: agenda dos lembretes de água e alongar`

### Tarefa 4: barras das contas e chegada de avisos (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/ApresentacaoDeContas.swift` (struct `LinhaDeConta` e `linhasDeConta`)
- Mudar: `Sources/InariNucleo/Interacao.swift` (acrescentar no fim; não apagar `EstadoDoBalao` aqui)
- Teste: `Tests/InariNucleoTests/ApresentacaoDeContasTests.swift`, `Tests/InariNucleoTests/InteracaoTests.swift`

**Interfaces — Produz:**
```swift
// LinhaDeConta ganha (sem mudar os campos de texto que existem):
public var usoCincoHoras: Double?      // 0–100; nil sem leitura ou sem janela
public var usoSemana: Double?
public var renovaCincoHoras: String?   // "23:40" hoje, "sáb 01:00" outro dia (mesma função `renovacao`)
public var renovaSemana: String?       // só o dia: "seg"
public var cincoHorasNoLimite: Bool    // usoCincoHoras >= 85
public static let limiarVermelho = 85.0   // em LinhaDeConta

public struct ChegadaDeAvisos: Sendable {
    public init(conhecidos: Set<UUID> = [])
    /// Verdadeiro quando `lista` tem id que nunca foi visto. Atualiza os conhecidos.
    public mutating func chegou(_ lista: [UUID]) -> Bool
}
```
- [ ] **Passo 1: testes que falham** — conta com `cincoHoras(uso: 62, renova hoje 23:40)` e `semana(uso: 38, renova seg)` → `usoCincoHoras == 62`, `renovaCincoHoras == "23:40"`, `usoSemana == 38`, `renovaSemana == "seg"`, `cincoHorasNoLimite == false`; uso 85 → `true`; uso 84.9 → `false`; sem cota → os quatro `nil` e `false`. `ChegadaDeAvisos`: `[a]` → true; `[a]` de novo → false; `[a, b]` → true; `[b]` → false; `[a]` (voltou) → false (já conhecido).
- [ ] **Passo 2: ver falhar** — `swift test --filter "ApresentacaoDeContasTests|ChegadaDeAvisosTests"` → erro de compilação.
- [ ] **Passo 3: implementar.**
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [ ] **Passo 5: commit** — `feat: números das barras de conta e chegada de avisos`

### Tarefa 5: a ilha (janela, forma, animação, modelo)

**Risco:** sim — diff grande (~600 linhas) e decisão nova de janela
**Depende de:** Tarefas 1, 2, 3, 4
**Arquivos:**
- Criar: `Sources/Inari/Ilha/Paleta.swift`, `Sources/Inari/Ilha/EstadoDaIlha.swift`, `Sources/Inari/Ilha/JanelaDaIlha.swift`, `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/Lembretes/RelogioDeLembretes.swift`, `Sources/Inari/Telas/CartaoDeLembreteView.swift`
- Mudar: `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/AppInari.swift`, `Sources/InariNucleo/Interacao.swift` (apagar `EstadoDoBalao`), `Tests/InariNucleoTests/InteracaoTests.swift` (apagar `EstadoDoBalaoTests`)
- Apagar: `Sources/Inari/ItemDaBarra.swift`, `Sources/Inari/JanelaBalao.swift`, `Sources/Inari/JanelaPainel.swift`, `Sources/Inari/Telas/PainelView.swift`

**Interfaces:**
- Consome: Tarefas 1–4.
- Produz:
```swift
enum Paleta { static let laranja, preto, cartao, texto, secundario, trilho, contorno, sobreLaranja, vermelho: Color }
struct BotaoCheio: ButtonStyle { let altura: CGFloat; var fundo = Paleta.laranja; var cor = Paleta.sobreLaranja }
struct BotaoContorno: ButtonStyle { let altura: CGFloat; var borda = Paleta.contorno; var cor = Paleta.texto }
// texto 12 pt (cheio: .bold, contorno: .semibold), cápsula, padding horizontal 14/12 (normal) e 11/10 (compacto: altura 26).

@MainActor @Observable final class EstadoDaIlha {
    var aberta = false
    var abertaSozinha = false
    var aba: Aba = .precisaDeVoce
    var alturaDoConteudo: CGFloat = 0   // medida pela IlhaView
}

// ModeloDoApp ganha:
var ajustes: AjustesDaIlha        // lido/gravado em UserDefaults, chave "inari.ajustesDaIlha" (JSON); didSet grava
var lembretes: [TipoDeLembrete]   // na tela, na ordem do vencimento
func confirmarLembrete(_ t: TipoDeLembrete)
func adiarLembrete(_ t: TipoDeLembrete)
var pedidosDeAbrir: Int           // sobe 1 a cada aviso novo, lembrete novo ou aviso de cota; a janela observa
var abaPedida: Aba?               // .contas quando o pedido é de cota
```
`Aba` sai do `ModeloDoApp` para o `EstadoDaIlha` (o `modelo.aba` some; `ContasView`/`AjustesView` não usam).

Passos (tela não tem teste automático; a prova é o app montado — ver Tarefa 9):
- [ ] **Passo 1: `Paleta.swift`** com as cores do Desenho e os dois estilos de botão.
- [ ] **Passo 2: `ModeloDoApp`** — ajustes persistidos; `ChegadaDeAvisos` nas pendências (`chegou` → `pedidosDeAbrir += 1` e, com `ajustes.som`, `NSSound(named: "Tink")?.play()`); aviso de cota novo (observar `contas.aviso`) → `abaPedida = .contas; pedidosDeAbrir += 1`; `RelogioDeLembretes` ligado.
- [ ] **Passo 3: `RelogioDeLembretes`** — `Task` que dorme até `agenda.proximoDespertar(ligados:)` (ou 60 s se nil), chama `vencidos`, acrescenta em `modelo.lembretes` e pede abrir. Reinicia quando os ajustes de lembrete mudam e em `NSWorkspace.didWakeNotification`. Para a prova: se a variável de ambiente `INARI_LEMBRETE_SEGUNDOS` existir, ela substitui os dois intervalos (lida só aqui) e vai à agenda como `intervalos: [.agua: n, .alongar: n], semJanela: true`. `confirmar`/`adiar` repassam à agenda e tiram o tipo da lista.
- [ ] **Passo 4: `JanelaDaIlha`** (`NSPanel`, `.borderless + .nonactivatingPanel`, nível `.statusBar`, `canJoinAllSpaces + stationary + fullScreenAuxiliary + ignoresCycle`, sem sombra da janela — a sombra é da forma, com margem de 30 pt em volta). Responsável por:
  - tela: `DescricaoDeTela` de cada `NSScreen` (`id` = `NSScreenNumber`, `temNotch` = `safeAreaInsets.top > 0`, `temMouse` = contém `NSEvent.mouseLocation`), `escolherTela`; reposiciona em `NSApplication.didChangeScreenParametersNotification`, quando `ajustes.tela` muda e (preferência mouse) a cada abertura;
  - frame: topo da janela = `screen.frame.maxY`, centro x = `screen.frame.midX`; tamanho = forma alvo + margem da sombra. Abrir: cresce a janela para o tamanho aberto **antes**, depois `estado.aberta = true`. Fechar: `estado.aberta = false`, encolhe a janela para a pílula **depois** de 300 ms (ou 180 ms com "Reduzir movimento"). Altura do conteúdo que muda com a ilha aberta: cresce a janela antes de animar; encolhe depois;
  - `ignoresMouseEvents` só na margem transparente não é possível por região: aceite a margem de 30 pt (é transparente e pequena);
  - abrir: clique na pílula/raposinha (`IlhaView` chama `alternar()`); `pedidosDeAbrir` mudou e `ajustes.abrirSozinha` → `abrir(sozinha: true)` na aba `abaPedida ?? .precisaDeVoce` (lembrete e aviso vão para Precisa de você); sozinha não chama `makeKey`;
  - fechar: Recolher, clique na raposinha aberta, Esc (`cancelOperation`), clique fora (monitor global de `leftMouseDown/rightMouseDown` enquanto aberta), e aberta sozinha com a lista vazia por 1,5 s sem o mouse em cima; ao fechar, `modelo.contas.cancelarTroca()` (como o painel fazia).
- [ ] **Passo 5: `IlhaView`** — `ZStack(alignment: .top)` de largura/altura animadas separadamente: `largura` com `.spring(response: 0.38, dampingFraction: 0.78)`, `altura` com `.spring(response: 0.44, dampingFraction: 0.85).delay(0.06)` ao abrir e `.easeInOut(duration: 0.3)` ao fechar; `UnevenRoundedRectangle(bottomLeadingRadius: aberta ? 28 : 14, bottomTrailingRadius: igual)` preto com sombra `0 20 60 rgba(0,0,0,.5)`; raposinha (`RaposinhaView(humor:)`) com tamanho e posição animados (28 em (10,2) ↔ 80/56 em (22,46)); fechada: ponto + número à direita (só se houver aviso ou lembrete); aberta: topo de ícones (SF Symbols `bell`, `person`, `gearshape`, `chevron.up`; `accessibilityLabel` "Precisa de você", "Contas", "Ajustes", "Recolher"), nome + estado, e o conteúdo num `ScrollView` que mede a altura natural com `onGeometryChange` → `estado.alturaDoConteudo`. Conteúdo: Precisa de você = lembretes (`CartaoDeLembreteView`) + `modelo.caixa.itens` (`CartaoView`, passando `modo` e `mudouEm: modelo.caixa.ultimaMudanca`), vazio → "Tudo seguindo"; Contas = `ContasView(modelo: modelo.contas, modo:)`; Ajustes = `AjustesView(modelo:, modo:)`. Entrada: cada bloco com `.opacity`/`.offset(y: -6)` animado com `.easeOut(duration: 0.26).delay(0.26 + 0.06 * i)`. "Reduzir movimento" (`@Environment(\.accessibilityReduceMotion)`): tamanho sem animação, só `.opacity` em 0,18 s.
- [ ] **Passo 6: `CartaoDeLembreteView(tipo:, modo:, aoConfirmar:, aoAdiar:)`** — cartão laranja do Desenho; compacto em linha de 38 pt.
- [ ] **Passo 7: assinaturas provisórias** para compilar antes das Tarefas 6–8: `CartaoView` ganha `var modo: ModoDaIlha = .normal` (ignorado por ora); `ContasView(modelo:, modo:)` e `AjustesView(modelo: ModeloDoApp, modo:)` com o corpo atual (AjustesView passa a receber o `ModeloDoApp` e usa `modelo.contas` onde usava `contas`).
- [ ] **Passo 8: `AppInari`** cria `JanelaDaIlha(modelo:)` no lugar do `ItemDaBarra`; apagar os quatro arquivos antigos e o `EstadoDoBalao` + testes.
- [ ] **Passo 9: verificar** — `swift build` → 0 erros; `swift test` → tudo verde; `scripts/montar-app.sh` → imprime o caminho do `.app`.
- [ ] **Passo 10: commit** — `feat: ilha no topo no lugar do painel e do balão`

### Tarefa 6: avisos no estilo da ilha

**Risco:** não
**Depende de:** Tarefa 5
**Arquivos:**
- Mudar: `Sources/Inari/Telas/CartaoView.swift`

**Interfaces — Consome:** `Paleta`, `BotaoCheio`, `BotaoContorno`, `MedidasDaIlha.de(modo)`, `ModeloDeCartao`.
Mapeamento: título do Desenho = `m.cabecalho` (projeto · sessão); resumo = `m.titulo` ("Rodar comando…", "Pergunta"); "quando" = idade de `pendencia.criadaEm` ("agora", "4 min", "2 h"); corpo = `m.corpo` em mono sobre preto se a pendência é permissão, texto 13 senão; ações: a primeira de `m.acoes` que não é `.abrirNoClaude` vira `BotaoCheio`, a segunda `BotaoContorno`, `.abrirNoClaude` vira o texto "Abrir sessão" à direita. Perguntas mantêm as opções (marcar com `checkmark.square.fill`/`largecircle.fill.circle` em laranja). "Ver tudo"/"Ver menos" ficam, cor laranja. Desfecho no lugar dos botões, como hoje (mesma altura).
- [ ] **Passo 1:** cartão normal conforme o Desenho.
- [ ] **Passo 2:** `modo == .compacto` e sem perguntas → linha de 38 pt (ponto, cabeçalho, resumo `m.corpo` numa linha cortada, dois botões de 26; sem "Abrir sessão"; `help(m.dica)` na linha).
- [ ] **Passo 3: verificar** — `swift build` → 0 erros.
- [ ] **Passo 4: commit** — `feat: cartões de aviso no estilo da ilha`

### Tarefa 7: Contas no estilo da ilha

**Risco:** não
**Depende de:** Tarefa 5
**Arquivos:**
- Mudar: `Sources/Inari/Telas/ContasView.swift`

**Interfaces — Consome:** `LinhaDeConta.usoCincoHoras/usoSemana/renovaCincoHoras/renovaSemana/cincoHorasNoLimite` (Tarefa 4), `Paleta`, `MedidasDaIlha`.
- [ ] **Passo 1:** aviso de cota, "Trocando…" e mensagem no topo (texto 12, laranja/secundário); um cartão `Paleta.cartao` com uma linha por conta em `Grid` `82 | 1fr | 1fr | 70`, altura `linhaDeConta`, divisória `Paleta.trilho` entre linhas; barra de 5 pt (trilho + preenchimento: 5 h laranja ou `Paleta.vermelho` se `cincoHorasNoLimite`; semana `Paleta.texto`); rótulo normal "5 h · \(renovaCincoHoras ?? "—")" / "semana · \(renovaSemana ?? "—")", compacto "5 h" / "sem"; percentual à direita do rótulo ("—" sem leitura); `linha.leitura` como `help` da linha e, se `semLeitura`, nome em laranja. "EM USO" na ativa; "Trocar" (`BotaoContorno(altura: 26, borda: Paleta.laranja)`) em `podeTrocar`, com as mesmas condições de `disabled`. A caixa de confirmação aparece sob a linha, como hoje, com botões da `Paleta` ("Fechar o Claude e trocar" em `BotaoCheio`).
- [ ] **Passo 2:** botão "Ler cotas"/"Ler agora" abaixo do cartão, `BotaoContorno` pequeno, mesmos estados de hoje.
- [ ] **Passo 3: verificar** — `swift build` → 0 erros.
- [ ] **Passo 4: commit** — `feat: aba Contas no estilo da ilha`

### Tarefa 8: Ajustes com lembretes, tamanho e tela

**Risco:** não
**Depende de:** Tarefa 5
**Arquivos:**
- Mudar: `Sources/Inari/Telas/AjustesView.swift`

**Interfaces — Consome:** `modelo.ajustes` (Tarefa 5), `PreferenciaDeTela` (Tarefa 2), `Paleta`.
- [ ] **Passo 1:** dois cartões lado a lado (`Grid` de 2 colunas iguais, espaço 8) conforme o Desenho; chave = `Toggle` com estilo próprio (36 × 20, laranja ligada, `#57534E` desligada, área de toque 44 × 30, `accessibilityLabel` "Lembrar de beber água" / "Lembrar de levantar e alongar"); Tamanho = dois botões em cápsula preta ("Compacto", "Normal"; o ativo laranja com texto `#141210`); Tela = `Picker` `.menu` com: "MacBook (com notch)", uma entrada por `NSScreen.screens` sem notch pelo `localizedName` (`.nome(nome)`), "A tela onde está o mouse", "A tela principal"; preferência por nome cuja tela está desligada continua aparecendo, com "(desligada)". Abrir sozinha com aviso, Som, Abrir ao ligar o Mac (o `SMAppService` de hoje).
- [ ] **Passo 2:** abaixo, cartão "CLAUDE CODE" na largura toda com a seção de hooks de hoje (botões `BotaoContorno`) e "Sair do Inari"; mensagens de aviso/erro como hoje.
- [ ] **Passo 3: verificar** — `swift build` → 0 erros.
- [ ] **Passo 4: commit** — `feat: ajustes de lembretes, tamanho e tela`

### Tarefa 9: documentação e prova no app montado

**Risco:** não
**Depende de:** Tarefas 6, 7, 8
**Arquivos:**
- Mudar: `README.md`, `docs/planos/2026-12-03-inari-ilha.md` (andamento)

- [ ] **Passo 1:** README — "Instalar" passo 3 vira "Clique na ilha no topo da tela → engrenagem → Instalar hooks"; tirar "A aba Contas ainda é um espaço reservado" e o item sobre balão; acrescentar a seção "Ilha" (modos, tela, lembretes, sem ícone na barra).
- [ ] **Passo 2: prova (sessão que coordena)** — `swift test` verde; `scripts/montar-app.sh`; abrir `build/Inari.app` e conferir com captura de tela (`screencapture`): pílula no notch; abrir/fechar animado; três abas; compacto e normal; tela externa e "mouse"; lembrete forçado (agenda com intervalo curto via variável de ambiente `INARI_LEMBRETE_SEGUNDOS`, só lida em `RelogioDeLembretes`, documentada no README como ferramenta de teste); aviso real do Claude Code abrindo a ilha.
- [ ] **Passo 3: commit** — `docs: ilha no README e prova`

## Ondas

- Onda 1: Tarefas 1, 2, 3, 4
- Onda 2: Tarefa 5
- Onda 3: Tarefas 6, 7, 8
- Onda 4: Tarefa 9

## Andamento

- 03/12 22:50 — plano escrito; código espera o merge do PR #1.
