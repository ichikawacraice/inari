# INA-F3 · Ilha no topo, laranja e lembretes — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** trocar o painel e o balão por uma ilha preta presa ao topo da tela, que cresce da pílula até o quadro inteiro, com modos compacto e normal, escolha de tela e lembretes de água e de alongar; e uma janela de configurações própria (barra lateral Geral, Ilha, Lembretes, Contas), aberta pelo botão "Todas as configurações" da aba Ajustes da ilha.
**Arquitetura:** um `NSPanel` sem borda (`JanelaDaIlha`) preso ao topo da tela escolhida; a janela só muda de tamanho nos extremos da animação, e a forma (pílula → quadro) anima dentro dela em SwiftUI. As contas (tamanhos, tela, agenda dos lembretes, chegada de avisos) são funções puras no `InariNucleo`, com teste; o app só desenha. As configurações completas moram numa `NSWindow` comum com `NavigationSplitView`; cada seção é um arquivo, e a barra lateral lê um catálogo ordenado, para o INA-F4 (Conectores) entrar com um arquivo novo e uma linha no catálogo. ADR: `docs/adr/2026-12-03-ilha-janela-que-segue-a-forma.md`.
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

- Cantos de baixo abertos: 28. Topo de 40 pt com ícones de 44 × 30 (cápsula `#262422` na aba ativa): sino (+ ponto laranja se houver aviso), pessoa; à direita engrenagem e seta para cima (Recolher). Raposinha fechada: 28 pt em (10, 2). Fechada à direita, nesta ordem: ponto laranja 8 pt + número (negrito 13), só com aviso ou lembrete; depois a cota da conta em uso.
- Cota na barra (pedido do operador: "podemos mostrar na barra a cota da conta que está sendo usada atualmente"; desenho assumido pela orquestradora, a confirmar com ele): anel de 14 pt (traço 2,5) com o % da janela de 5 h da conta EM USO + o número ("62%", semibold 12); laranja, vermelho a partir de 85 %; sem leitura, anel cinza (`#57534E`) vazio e sem número. Pílula: 300 pt; com aviso e cota juntos, 340 pt. Mouse em cima: dica com o nome da conta, 5 h e semana. Ajuste "Mostrar cota na barra", ligado por padrão, na aba Ajustes da ilha e na seção Ilha da janela.
- Coluna esquerda: raposinha, e embaixo dela "Inari" (14, negrito) e o estado (12, `#A8A29E`): "N esperando" / "N contas" / "ajustes" / "tudo seguindo".
- Cores: laranja `#F47B20`, preto `#000`, cartão `#161514`, texto `#F5F5F4`, secundário `#A8A29E`, trilho `#2E2B28`, contorno `#57534E`, texto sobre laranja `#141210`, vermelho da barra `#F87171`.
- Animação ao abrir: largura 0–380 ms (mola, leve passada); altura 60–500 ms; raposinha cresce e desce junto (420–440 ms); topo, nome e cartões entram (opacidade + 6 pt de cima) a partir de 260 ms, 60 ms entre um e outro. Fechar: o inverso em ~300 ms. "Reduzir movimento": só esmaecer (180 ms), sem mudar tamanho com mola.
- Aviso normal: título (13 negrito) + resumo (12, secundário, corta com …) + "quando" à direita (11); código em mono 12 sobre preto, cantos 7; texto 13; botões: principal laranja cheio com texto `#141210`, secundário contorno 1,5 `#57534E`; "Abrir sessão" à direita, texto secundário. Compacto: linha 38 pt, cantos 10: ponto, título, resumo cortado, dois botões de 26.
- Lembrete: cartão laranja cheio, texto `#141210`, botões "Bebi"/"Alonguei" (preto cheio, texto claro) e "Adiar 10 min" (contorno `#141210`). Vem antes dos avisos.
- Contas: um cartão `#161514`; linha em grade `82 | 1fr | 1fr | 70`: nome, barra 5 h, barra semana, "EM USO" (pílula laranja, 10 pt) ou "Trocar" (contorno laranja, 26 pt). Rótulo da barra: normal "5 h · 23:40" / "semana · seg"; compacto "5 h" / "sem". Barra de 5 h laranja, vermelha a partir de 85 %; semana clara.
- Ajustes da ilha (só as mais usadas — pedido do operador de 03/12, repassado pela orquestradora): dois cartões lado a lado, título em laranja 10 pt maiúsculo. LEMBRETES: Beber água · 60 min [chave], Levantar e alongar · 50 min [chave], o horário em texto ("Só entre 09:00 e 19:00, seg a sex", vindo da configuração). ILHA: Tamanho [Compacto | Normal], Tela [lista], Abrir sozinha com aviso [chave], Mostrar cota na barra [chave]. Embaixo, na largura toda, o botão "Todas as configurações" (contorno laranja).
- Janela de configurações (pedido do operador: "dentro da tela da barra ficam as configs mais usadas e um botão abre todas as configs"): janela comum do macOS, título "Configurações do Inari", 720 × 480 (mínimo 640 × 420), barra lateral com ícone e nome: **Geral** (`gearshape`), **Ilha** (`rectangle.topthird.inset.filled`), **Lembretes** (`bell.badge`), **Contas** (`person.2`). Conteúdo em `Form` `.grouped`, no tema do sistema (não preto/laranja: é janela de sistema; só o `tint` é laranja).
  - Geral: Abrir ao ligar o Mac; Som ao chegar aviso; Hooks do Claude Code (o que a aba Ajustes tem hoje: estado, lista de eventos, Instalar/Remover, mensagens de backup e erro); Sair do Inari.
  - Ilha: Tamanho (segmentado), Tela (a mesma lista da ilha), Abrir sozinha com aviso, Fechar sozinha quando a lista esvazia, Mostrar cota na barra.
  - Lembretes: por tipo, chave + intervalo (`Stepper` de 5 em 5 min, 15–180); horário (início e fim, de hora em hora, fim maior que início); dias da semana (sete chaves, seg a dom); "Adiar" fica em 10 min.
  - Contas: a lista das contas com nome, as duas cotas em texto (`linha.cincoHoras`, `linha.semana`) e a leitura completa (`linha.leitura`), mais o botão "Ler cotas"/"Ler agora". Trocar de conta continua só na ilha.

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
5. Ajustes gravados de uma versão antiga (sem chave nova) → abre com os padrões, não zera tudo. Teste em `AjustesDoInariTests`.
6. Horário de lembrete inválido (fim antes do início, nenhum dia marcado, intervalo 0) → nunca trava o relógio nem dispara sem parar: normaliza (fim = início + 1 h; sem dia = nunca dispara; intervalo preso em 15–180). Teste em `AjustesDoInariTests` e `AgendaDeLembretesTests`.
7. Cota na barra sem conta ativa, com a conta ativa sem leitura ou com erro de leitura → anel cinza vazio, sem número e sem "0%" enganoso; sem conta nenhuma → só o anel cinza. Teste em `CotaDaBarraTests`.
8. Raposinha nova: nenhum arquivo faltando (teste que percorre `Reacao.allCases` em `ReacaoTests`) e memória de um quadro por vez, não da animação inteira — conferir no Monitor de Atividade, tocando o resmungo (07), que o Inari não sobe dezenas de MB.

## Decisões assumidas (*assumidas, a confirmar*)

- **Some o ícone da barra de menus.** A pílula faz o papel dele (o coucou também não tem ícone). Custo se errado: devolver o `NSStatusItem` é uma tarefa pequena.
- **Janela segue a forma, forma anima dentro** (ADR). Alternativa recusada: animar o `frame` do `NSWindow` (treme e não acompanha a mola do SwiftUI).
- **Clique fora fecha** a ilha aberta, também a que abriu sozinha. Aberta sozinha, ela não rouba o foco (não vira janela-chave); a que o operador abriu vira chave (Esc fecha).
- **Aberta sozinha fecha sozinha** 1,5 s depois que a lista esvazia, se o mouse não estiver em cima.
- **Aviso de cota** (antes, balão de uma linha): abre a ilha na aba Contas, se ela estiver fechada, sem aviso pendente e com "Abrir sozinha" ligado; o texto aparece no topo da aba.
- **Pergunta com opções no modo compacto** vira cartão normal (as opções não cabem numa linha de 38 pt).
- **"Som e abrir ao ligar o Mac"** do protótipo vira duas linhas (Som; Abrir ao ligar o Mac): são duas coisas. Som = `NSSound(named: "Tink")` ao chegar aviso.
- **Lembretes:** contam a partir do início do horário (09:00 por padrão) ou da última confirmação; "Bebi"/"Alonguei" zera; "Adiar 10 min" empurra 10 min. Fora da janela não dispara; o próximo é o início da próxima janela + intervalo. Ligados por padrão.
- **Tela "mouse":** a ilha vai para a tela do mouse a cada abertura e a cada aviso; parada, fica onde está.
- **Tela guardada pelo nome do macOS** (`localizedName`), porque o id da tela muda ao religar. Duas telas com o mesmo nome: vale a primeira.
- **Altura fechada:** `max(32, safeAreaInsets.top)` para cobrir o notch inteiro em qualquer MacBook.
- Some o `EstadoDoBalao` (e os testes dele): sem balão, a regra "não trocar o cartão sob o cursor" já é a trava da lista.
- **Janela de configurações sem ícone no Dock:** o app segue `.accessory`; abrir a janela chama `NSApp.activate()` e a traz para a frente. Fechar só esconde (uma instância). Custo se errado: trocar a política para `.regular` enquanto a janela estiver aberta.
- **"Sair do Inari" só na janela** (Geral) e por ⌘Q com a janela na frente: a ilha fica com o mais usado.
- **Som e Abrir ao ligar o Mac só na janela**: mudam uma vez e ficam.
- **Dica da cota** com `.help` (tooltip do sistema). Se o painel não-ativante não mostrar a dica, a Tarefa 6 troca por um rótulo próprio que aparece com `onHover` sob a pílula (a janela fechada ganha 36 pt de altura transparente só enquanto o mouse está em cima).
- **Lembrete e raposinha:** quando o lembrete chega, a raposinha da ilha toca `beberAgua` (animação 09) ou mostra a pose `alongar` (PNG 10) por 3 s e volta à base; "Bebi"/"Alonguei" faz comemorar (02). O cartão do lembrete não tem raposinha própria.
- **Seções extensíveis por catálogo:** `SecaoDeConfiguracao` com `ordem` (Geral 10, Ilha 20, Lembretes 30, Contas 40; Conectores do INA-F4 entra com 50 ou o que o desenho dele pedir). O INA-F4 cria o próprio arquivo e acrescenta uma linha em `Configuracoes/Catalogo.swift`; nada nas quatro seções muda.

## Mapa de arquivos

| Arquivo | Responsabilidade |
|---|---|
| `Sources/InariNucleo/GeometriaDaIlha.swift` (novo) | `ModoDaIlha`, `MedidasDaIlha`, tamanho aberto/fechado |
| `Sources/InariNucleo/AjustesDoInari.swift` (novo) | ajustes gravados (Codable com padrões), incluindo a configuração dos lembretes |
| `Sources/InariNucleo/EscolhaDeTela.swift` (novo) | `PreferenciaDeTela`, `DescricaoDeTela`, `escolherTela` |
| `Sources/InariNucleo/Lembretes.swift` (novo) | `TipoDeLembrete`, `ConfigDeLembretes`, `AgendaDeLembretes` |
| `Sources/InariNucleo/Interacao.swift` | + `ChegadaDeAvisos`; − `EstadoDoBalao` (Tarefa 5) |
| `Sources/InariNucleo/ApresentacaoDeContas.swift` | + campos numéricos na `LinhaDeConta` |
| `Sources/InariNucleo/Reacao.swift` | + `beberAgua`, `alongar`, `soPose`; `HumorDaRaposinha` + `lembreteChegou`, `lembreteConfirmado` (Tarefa 12) |
| `Sources/Inari/Raposinha/QuadrosWebP.swift`, `RaposinhaView.swift` | decodifica um quadro por vez; segura a pose parada (Tarefa 12) |
| `Sources/Inari/Recursos/raposinha/` | conjunto novo 00–10, sem `10-*.webp` (Tarefa 12) |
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
| `Sources/Inari/Telas/AjustesView.swift` | dois cartões com as mais usadas + botão "Todas as configurações" + `SeletorDeTela` |
| `Sources/Inari/Configuracoes/JanelaDeConfiguracoes.swift` (novo) | `NSWindow`, uma instância, `abrir(secao:)` |
| `Sources/Inari/Configuracoes/ConfiguracoesView.swift` (novo) | `NavigationSplitView` lendo o catálogo |
| `Sources/Inari/Configuracoes/Catalogo.swift` (novo) | `SecaoDeConfiguracao` e a lista ordenada (ponto de extensão do INA-F4) |
| `Sources/Inari/Configuracoes/SecaoGeral.swift`, `SecaoIlha.swift`, `SecaoLembretes.swift`, `SecaoContas.swift` (novos) | uma seção cada |
| `Sources/Inari/Configuracoes/Hooks.swift` (novo) | a parte de hooks e "Abrir no login" que hoje mora na `AjustesView`, movida |
| Apagar: `ItemDaBarra.swift`, `JanelaBalao.swift`, `JanelaPainel.swift`, `Telas/PainelView.swift` | |
| `docs/adr/2026-12-03-ilha-janela-que-segue-a-forma.md` (já escrito) | decisão da janela |
| `README.md` | uso novo (sem ícone na barra; ajustes; janela de configurações) |

---

### Tarefa 1: geometria da ilha (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/GeometriaDaIlha.swift`
- Teste: `Tests/InariNucleoTests/GeometriaDaIlhaTests.swift`

**Interfaces — Produz:**
```swift
public enum ModoDaIlha: String, Codable, Sendable, CaseIterable { case compacto, normal }
public struct MedidasDaIlha: Sendable, Equatable {
    public var largura, alturaMinima, raposinha, inicioDoConteudo, botao, linhaDeAviso,
               linhaDeConta, linhaDeAjuste, espacoEntreAvisos: CGFloat
    public static func de(_ modo: ModoDaIlha) -> MedidasDaIlha
    public static let larguraFechada: CGFloat = 300
    public static let larguraFechadaComAvisoECota: CGFloat = 340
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
/// 340 quando a pílula mostra aviso e cota ao mesmo tempo; 300 nos outros casos.
public func larguraFechada(comAviso: Bool, comCota: Bool) -> CGFloat

```

- [x] **Passo 1: testes que falham** — `GeometriaDaIlhaTests`: `MedidasDaIlha.de(.normal)` tem largura 700, alturaMinima 190, raposinha 80, inicioDoConteudo 128, botao 28, linhaDeAviso 0 (não se aplica: use 0), linhaDeConta 46, linhaDeAjuste 42, espacoEntreAvisos 8; `.compacto` → 620, 140, 56, 100, 26, 38, 34, 34, 6. `alturaAberta(conteudo: 50, modo: .normal) == 190`; `alturaAberta(conteudo: 50, modo: .compacto) == 140`; `alturaAberta(conteudo: 300, modo: .normal) == 354`; `alturaAberta(conteudo: 900, modo: .normal) == 560`. `alturaFechada(notch: 0) == 32`, `alturaFechada(notch: 37) == 37`; `larguraFechada(comAviso: true, comCota: true) == 340`; os outros três casos == 300.
- [x] **Passo 2: ver falhar** — `swift test --filter GeometriaDaIlhaTests` → erro de compilação (tipos inexistentes).
- [x] **Passo 3: implementar** os tipos acima.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: medidas da ilha`

### Tarefa 2: escolha de tela (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/EscolhaDeTela.swift`
- Teste: `Tests/InariNucleoTests/EscolhaDeTelaTests.swift`

**Interfaces — Produz:**
```swift
public enum PreferenciaDeTela: Sendable, Equatable, Hashable, Codable {   // Codable = um texto com `codigo`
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
- [x] **Passo 1: testes que falham** — com `mac = (1, "Tela integrada", notch, principal)` e `ext = (2, "LG HDR WQHD", sem notch)`: `.comNotch` → 1; `.nome("LG HDR WQHD")` → 2; `.nome("LG HDR WQHD")` só com `[mac]` → 1 (caiu na principal) e com `[mac, ext]` de novo → 2 (voltou sozinha); `.comNotch` só com `[ext principal]` → 2; `.mouse` com `temMouse` em ext → 2; `.principal` → a marcada principal; `[]` → nil; `PreferenciaDeTela(codigo: x.codigo) == x` para os quatro casos (nome com ":" dentro incluso); `PreferenciaDeTela(codigo: "lixo") == .comNotch`; JSON de `.nome("LG")` é `"nome:LG"` e volta igual.
- [x] **Passo 2: ver falhar** — `swift test --filter EscolhaDeTelaTests` → erro de compilação.
- [x] **Passo 3: implementar.**
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: escolha da tela da ilha`

### Tarefa 3: agenda dos lembretes (núcleo)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/Lembretes.swift`
- Teste: `Tests/InariNucleoTests/AgendaDeLembretesTests.swift` (suítes `AgendaDeLembretesTests` e `ConfigDeLembretesTests`)

**Interfaces — Produz:**
```swift
public enum TipoDeLembrete: String, Sendable, CaseIterable, Codable {
    case agua, alongar
    public var titulo: String            // "Hora da água" | "Hora de levantar e alongar"
    public func resumo(minutos: Int) -> String  // "faz 60 min desde o último copo" | "faz 50 min sentado"
    public var confirmar: String         // "Bebi" | "Alonguei"
}
/// Configuração gravada (vai dentro de `AjustesDoInari`, Tarefa 5). Cada chave decodifica com `decodeIfPresent` e cai no padrão.
public struct ConfigDeLembretes: Codable, Sendable, Equatable {
    public var agua = true, alongar = true
    public var minutosAgua = 60, minutosAlongar = 50
    public var inicio = 9, fim = 19            // horas cheias; fim exclusivo; 24 = meia-noite
    public var dias: Set<Int> = [2, 3, 4, 5, 6] // `Calendar.weekday`: 1 = dom … 7 = sáb
    public static let minutosValidos = 15...180
    public init() {}
    /// Intervalos presos em 15–180; horas presas em 0–23 (início) e 1–24 (fim); `fim <= inicio` → `fim = min(inicio + 1, 24)`.
    public func normalizada() -> ConfigDeLembretes
    public var ligados: Set<TipoDeLembrete> { get }
    public func minutos(_ t: TipoDeLembrete) -> Int
    /// "Só entre 09:00 e 19:00, seg a sex"; dias corridos viram "seg a sex"; soltos "seg, qua e sex"; os sete "todos os dias"; nenhum "nenhum dia".
    public var resumoDoHorario: String { get }
}
public struct AgendaDeLembretes: Sendable {
    public static let adiamento: TimeInterval = 600
    /// `segundos`: só para a prova manual (INARI_LEMBRETE_SEGUNDOS) — substitui os dois intervalos e ignora horário e dias.
    public init(agora: Date, config: ConfigDeLembretes, fuso: TimeZone = .current, segundos: TimeInterval? = nil)
    /// Nova configuração: refaz o `proximo` de cada tipo a partir da última confirmação (ou do `init`), sem disparar o que já está na tela.
    public mutating func mudar(_ config: ConfigDeLembretes)
    /// Quando o `tipo` vence a seguir (sempre dentro do horário); `nil` se nenhum dia marcado.
    public func proximo(_ tipo: TipoDeLembrete) -> Date?
    /// Tipos ligados vencidos em `agora`, na ordem do vencimento, cada um uma vez; ficam "na tela" até `confirmar` ou `adiar`.
    public mutating func vencidos(agora: Date) -> [TipoDeLembrete]
    public mutating func confirmar(_ tipo: TipoDeLembrete, agora: Date)   // próximo = agora + intervalo, ajustado ao horário
    public mutating func adiar(_ tipo: TipoDeLembrete, agora: Date)       // próximo = agora + 600 s (mesmo fora do horário)
    /// Menor `proximo` entre os ligados que não estão na tela; nil se nenhum.
    public func proximoDespertar() -> Date?
}
```
Regra de ajuste ao horário (config normalizada): candidato `c`; se `c` cai num dia de `dias` entre `inicio` (inclusive) e `fim` (exclusive), vale `c`; senão vale o próximo início de horário (dia marcado, `inicio`:00) + intervalo. O `init` e o `mudar` agendam cada tipo como `ajustar(base + intervalo)`, onde `base` = última confirmação ou o instante do `init`.
- [x] **Passo 1: testes que falham** (fuso fixo `America/Sao_Paulo`, datas montadas por `DateComponents`, `ConfigDeLembretes()` salvo dito): qua 10:00 → `proximo(.agua)` = qua 11:00, `proximo(.alongar)` = qua 10:50; qua 18:30 → `proximo(.agua)` = qui 10:00; sex 18:30 → seg 10:00; sáb 12:00 → seg 10:00 (água) e seg 09:50 (alongar); `vencidos(agora: qua 11:00)` depois de init qua 10:00 → `[.alongar, .agua]` (ordem do vencimento) e uma segunda chamada em 11:05 → `[]` (já mostrado); `confirmar(.agua, agora: 11:05)` → `proximo(.agua)` = 12:05; `adiar(.agua, agora: 11:05)` → 11:15 e volta a vencer em 11:15; Mac dormiu de 10:00 a 15:00 → `vencidos(15:00)` devolve cada tipo uma vez; `config.alongar = false` → `.alongar` nunca vem e `proximoDespertar` ignora; `segundos: 30` em sáb 03:00 → `proximo(.agua)` = sáb 03:00:30; `minutosAgua = 30, inicio = 8, fim = 12, dias = [1, 7]` em sáb 11:50 → `proximo(.agua)` = dom 08:30; `dias = []` → `proximo` nil e `proximoDespertar` nil; `mudar` com `minutosAgua = 90` depois de init qua 10:00 → `proximo(.agua)` = qua 11:30. `ConfigDeLembretesTests`: `normalizada()` de `minutosAgua = 0, inicio = 19, fim = 9` → 15, 19, 20; `resumoDoHorario` padrão = "Só entre 09:00 e 19:00, seg a sex"; `dias = [2, 4, 6]` → "Só entre 09:00 e 19:00, seg, qua e sex"; sete dias → "Só entre 09:00 e 19:00, todos os dias".
- [x] **Passo 2: ver falhar** — `swift test --filter "AgendaDeLembretesTests|ConfigDeLembretesTests"` → erro de compilação.
- [x] **Passo 3: implementar** com `Calendar(identifier: .gregorian)` no fuso dado.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: agenda dos lembretes de água e alongar`

### Tarefa 4: barras das contas, cota da barra e chegada de avisos (núcleo)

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

/// O que a pílula fechada mostra da conta em uso. Só apresentação do que o INA-F2 já lê.
public struct CotaDaBarra: Sendable, Equatable {
    public var uso: Double?        // 0–100 da janela de 5 h; nil = anel cinza vazio
    public var noLimite: Bool      // uso >= LinhaDeConta.limiarVermelho
    public var texto: String?      // "62%" (arredondado); nil sem leitura
    public var dica: String        // "Conta A\n5 h 62% · renova 23:40\nSemana 38% · renova seg" (as linhas `cincoHoras` e `semana`)
}
/// `nil` quando não há conta nenhuma; conta ativa sem leitura → uso nil; nenhuma ativa → uso nil e dica "Nenhuma conta em uso".
public func cotaDaBarra(_ linhas: [LinhaDeConta]) -> CotaDaBarra?

public struct ChegadaDeAvisos: Sendable {
    public init(conhecidos: Set<UUID> = [])
    /// Verdadeiro quando `lista` tem id que nunca foi visto. Atualiza os conhecidos.
    public mutating func chegou(_ lista: [UUID]) -> Bool
}
```
- [x] **Passo 1: testes que falham** — conta com `cincoHoras(uso: 62, renova hoje 23:40)` e `semana(uso: 38, renova seg)` → `usoCincoHoras == 62`, `renovaCincoHoras == "23:40"`, `usoSemana == 38`, `renovaSemana == "seg"`, `cincoHorasNoLimite == false`; uso 85 → `true`; uso 84.9 → `false`; sem cota → os quatro `nil` e `false`. `CotaDaBarraTests`: ativa com 5 h 61,6 % → `uso == 61.6`, `texto == "62%"`, `noLimite == false`, `dica` começa pelo nome e tem as linhas de 5 h e semana; 5 h 85 % → `noLimite`; ativa sem leitura → `uso == nil`, `texto == nil`; nenhuma ativa → `uso == nil`, `dica == "Nenhuma conta em uso"`; `[]` → `nil`. `ChegadaDeAvisos`: `[a]` → true; `[a]` de novo → false; `[a, b]` → true; `[b]` → false; `[a]` (voltou) → false (já conhecido).
- [x] **Passo 2: ver falhar** — `swift test --filter "ApresentacaoDeContasTests|CotaDaBarraTests|ChegadaDeAvisosTests"` → erro de compilação.
- [x] **Passo 3: implementar.**
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: números das barras de conta, cota da barra e chegada de avisos`

### Tarefa 5: ajustes gravados (núcleo)

**Risco:** não
**Depende de:** Tarefas 1, 2, 3
**Arquivos:**
- Criar: `Sources/InariNucleo/AjustesDoInari.swift`
- Teste: `Tests/InariNucleoTests/AjustesDoInariTests.swift`

**Interfaces — Produz:**
```swift
public struct AjustesDoInari: Codable, Sendable, Equatable {
    public var modo: ModoDaIlha = .normal
    public var tela: PreferenciaDeTela = .comNotch
    public var abrirSozinha = true
    public var fecharSozinha = true
    public var som = true
    public var mostrarCota = true
    public var lembretes = ConfigDeLembretes()
    public init() {}
    // init(from:) com decodeIfPresent em cada chave; `lembretes` passa por `normalizada()` ao decodificar.
}
```
- [x] **Passo 1: testes que falham** — `AjustesDoInari()` tem os padrões acima; decodificar `{"modo":"compacto"}` dá compacto e o resto padrão; `{}` dá `AjustesDoInari()`; `{"lembretes":{"minutosAgua":5}}` dá `minutosAgua == 15` e o resto padrão; `{"tela":"nome:LG"}` dá `.nome("LG")`; ida e volta JSON preserva tudo.
- [x] **Passo 2: ver falhar** — `swift test --filter AjustesDoInariTests` → erro de compilação.
- [x] **Passo 3: implementar.**
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: ajustes gravados do Inari`

### Tarefa 6: a ilha (janela, forma, animação, modelo)

**Risco:** sim — diff grande (~600 linhas) e decisão nova de janela
**Depende de:** Tarefas 1–5 e 12
**Arquivos:**
- Criar: `Sources/Inari/Ilha/Paleta.swift`, `Sources/Inari/Ilha/EstadoDaIlha.swift`, `Sources/Inari/Ilha/JanelaDaIlha.swift`, `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/Lembretes/RelogioDeLembretes.swift`, `Sources/Inari/Telas/CartaoDeLembreteView.swift`
- Mudar: `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/AppInari.swift`, `Sources/Inari/Telas/CartaoView.swift`, `Sources/Inari/Telas/ContasView.swift`, `Sources/Inari/Telas/AjustesView.swift` (só as assinaturas do Passo 7), `Sources/InariNucleo/Interacao.swift` (apagar `EstadoDoBalao`), `Tests/InariNucleoTests/InteracaoTests.swift` (apagar `EstadoDoBalaoTests`)
- Apagar: `Sources/Inari/ItemDaBarra.swift`, `Sources/Inari/JanelaBalao.swift`, `Sources/Inari/JanelaPainel.swift`, `Sources/Inari/Telas/PainelView.swift`

**Interfaces:**
- Consome: Tarefas 1–5.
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
var ajustes: AjustesDoInari       // lido/gravado em UserDefaults, chave "inari.ajustes" (JSON); didSet grava
@ObservationIgnored var abrirConfiguracoes: () -> Void = {}   // a Tarefa 10 liga no AppDelegate
var lembretes: [TipoDeLembrete]   // na tela, na ordem do vencimento
func confirmarLembrete(_ t: TipoDeLembrete)
func adiarLembrete(_ t: TipoDeLembrete)
var pedidosDeAbrir: Int           // sobe 1 a cada aviso novo, lembrete novo ou aviso de cota; a janela observa
var abaPedida: Aba?               // .contas quando o pedido é de cota
```
`Aba` sai do `ModeloDoApp` para o `EstadoDaIlha` (o `modelo.aba` some; `ContasView`/`AjustesView` não usam).

Passos (tela não tem teste automático; a prova é o app montado — ver Tarefa 11):
- [x] **Passo 1: `Paleta.swift`** com as cores do Desenho e os dois estilos de botão.
- [x] **Passo 2: `ModeloDoApp`** — ajustes persistidos; `ChegadaDeAvisos` nas pendências (`chegou` → `pedidosDeAbrir += 1` e, com `ajustes.som`, `NSSound(named: "Tink")?.play()`); aviso de cota novo (observar `contas.aviso`) → `abaPedida = .contas; pedidosDeAbrir += 1`; `RelogioDeLembretes` ligado.
- [x] **Passo 3: `RelogioDeLembretes`** — `Task` que dorme até `agenda.proximoDespertar()` (ou 60 s se nil), chama `vencidos(agora:)`, acrescenta em `modelo.lembretes`, chama `humor.lembreteChegou(tipo)` (Tarefa 12) e pede abrir. Chama `agenda.mudar(ajustes.lembretes)` e reinicia quando `ajustes.lembretes` muda; reinicia em `NSWorkspace.didWakeNotification`. Para a prova: se a variável de ambiente `INARI_LEMBRETE_SEGUNDOS` existir, ela vai à agenda como `segundos:` (lida só aqui). `confirmar`/`adiar` repassam à agenda e tiram o tipo da lista; `confirmar` também chama `humor.lembreteConfirmado()`.
- [x] **Passo 4: `JanelaDaIlha`** (`NSPanel`, `.borderless + .nonactivatingPanel`, nível `.statusBar`, `canJoinAllSpaces + stationary + fullScreenAuxiliary + ignoresCycle`, sem sombra da janela — a sombra é da forma, com margem de 30 pt em volta). Responsável por:
  - tela: `DescricaoDeTela` de cada `NSScreen` (`id` = `NSScreenNumber`, `temNotch` = `safeAreaInsets.top > 0`, `temMouse` = contém `NSEvent.mouseLocation`), `escolherTela`; reposiciona em `NSApplication.didChangeScreenParametersNotification`, quando `ajustes.tela` muda e (preferência mouse) a cada abertura;
  - frame: topo da janela = `screen.frame.maxY`, centro x = `screen.frame.midX`; tamanho = forma alvo + margem da sombra. Abrir: cresce a janela para o tamanho aberto **antes**, depois `estado.aberta = true`. Fechar: `estado.aberta = false`, encolhe a janela para a pílula **depois** de 300 ms (ou 180 ms com "Reduzir movimento"). Altura do conteúdo que muda com a ilha aberta: cresce a janela antes de animar; encolhe depois;
  - `ignoresMouseEvents` só na margem transparente não é possível por região: aceite a margem de 30 pt (é transparente e pequena);
  - abrir: clique na pílula/raposinha (`IlhaView` chama `alternar()`); `pedidosDeAbrir` mudou e `ajustes.abrirSozinha` → `abrir(sozinha: true)` na aba `abaPedida ?? .precisaDeVoce` (lembrete e aviso vão para Precisa de você); sozinha não chama `makeKey`;
  - fechar: Recolher, clique na raposinha aberta, Esc (`cancelOperation`), clique fora (monitor global de `leftMouseDown/rightMouseDown` enquanto aberta), e, com `ajustes.fecharSozinha`, aberta sozinha com a lista vazia por 1,5 s sem o mouse em cima; ao fechar, `modelo.contas.cancelarTroca()` (como o painel fazia).
- [x] **Passo 5: `IlhaView`** — `ZStack(alignment: .top)` de largura/altura animadas separadamente: `largura` com `.spring(response: 0.38, dampingFraction: 0.78)`, `altura` com `.spring(response: 0.44, dampingFraction: 0.85).delay(0.06)` ao abrir e `.easeInOut(duration: 0.3)` ao fechar; `UnevenRoundedRectangle(bottomLeadingRadius: aberta ? 28 : 14, bottomTrailingRadius: igual)` preto com sombra `0 20 60 rgba(0,0,0,.5)`; raposinha (`RaposinhaView(humor:)`) com tamanho e posição animados (28 em (10,2) ↔ 80/56 em (22,46)); fechada: à direita, ponto + número (só se houver aviso ou lembrete) e, com `ajustes.mostrarCota`, a cota de `cotaDaBarra(modelo.contas.linhas)` (anel `Circle().trim(from: 0, to: uso/100)` girado −90°, traço 2,5, laranja ou `Paleta.vermelho` se `noLimite`, trilho `Paleta.contorno`; `texto` ao lado; `.help(dica)`; `accessibilityLabel` "Cota da conta em uso: \(texto ?? "sem leitura")"); largura da pílula = `larguraFechada(comAviso:comCota:)`, animada com a mesma mola da abertura; aberta: topo de ícones (SF Symbols `bell`, `person`, `gearshape`, `chevron.up`; `accessibilityLabel` "Precisa de você", "Contas", "Ajustes", "Recolher"), nome + estado, e o conteúdo num `ScrollView` que mede a altura natural com `onGeometryChange` → `estado.alturaDoConteudo`. Conteúdo: Precisa de você = lembretes (`CartaoDeLembreteView`) + `modelo.caixa.itens` (`CartaoView`, passando `modo` e `mudouEm: modelo.caixa.ultimaMudanca`), vazio → "Tudo seguindo"; Contas = `ContasView(modelo: modelo.contas, modo:)`; Ajustes = `AjustesView(modelo:, modo:)`. Entrada: cada bloco com `.opacity`/`.offset(y: -6)` animado com `.easeOut(duration: 0.26).delay(0.26 + 0.06 * i)`. "Reduzir movimento" (`@Environment(\.accessibilityReduceMotion)`): tamanho sem animação, só `.opacity` em 0,18 s.
- [x] **Passo 6: `CartaoDeLembreteView(tipo:, modo:, aoConfirmar:, aoAdiar:)`** — cartão laranja do Desenho; compacto em linha de 38 pt.
- [x] **Passo 7: assinaturas provisórias** para compilar antes das Tarefas 7–10: `CartaoView` ganha `var modo: ModoDaIlha = .normal` (ignorado por ora); `ContasView(modelo:, modo:)` e `AjustesView(modelo: ModeloDoApp, modo:)` com o corpo atual (AjustesView passa a receber o `ModeloDoApp` e usa `modelo.contas` onde usava `contas`).
- [x] **Passo 8: `AppInari`** cria `JanelaDaIlha(modelo:)` no lugar do `ItemDaBarra`; apagar os quatro arquivos antigos e o `EstadoDoBalao` + testes.
- [x] **Passo 9: verificar** — `swift build` → 0 erros; `swift test` → tudo verde; `scripts/montar-app.sh` → imprime o caminho do `.app`.
- [x] **Passo 10: commit** — `feat: ilha no topo no lugar do painel e do balão`

### Tarefa 7: avisos no estilo da ilha

**Risco:** não
**Depende de:** Tarefa 6
**Arquivos:**
- Mudar: `Sources/Inari/Telas/CartaoView.swift`

**Interfaces — Consome:** `Paleta`, `BotaoCheio`, `BotaoContorno`, `MedidasDaIlha.de(modo)`, `ModeloDeCartao`.
Mapeamento: título do Desenho = `m.cabecalho` (projeto · sessão); resumo = `m.titulo` ("Rodar comando…", "Pergunta"); "quando" = idade de `pendencia.criadaEm` ("agora", "4 min", "2 h"); corpo = `m.corpo` em mono sobre preto se a pendência é permissão, texto 13 senão; ações: a primeira de `m.acoes` que não é `.abrirNoClaude` vira `BotaoCheio`, a segunda `BotaoContorno`, `.abrirNoClaude` vira o texto "Abrir sessão" à direita. Perguntas mantêm as opções (marcar com `checkmark.square.fill`/`largecircle.fill.circle` em laranja). "Ver tudo"/"Ver menos" ficam, cor laranja. Desfecho no lugar dos botões, como hoje (mesma altura).
- [x] **Passo 1:** cartão normal conforme o Desenho.
- [x] **Passo 2:** `modo == .compacto` e sem perguntas → linha de 38 pt (ponto, cabeçalho, resumo `m.corpo` numa linha cortada, dois botões de 26; sem "Abrir sessão"; `help(m.dica)` na linha).
- [x] **Passo 3: verificar** — `swift build` → 0 erros.
- [x] **Passo 4: commit** — `feat: cartões de aviso no estilo da ilha`

### Tarefa 8: Contas no estilo da ilha

**Risco:** não
**Depende de:** Tarefa 6
**Arquivos:**
- Mudar: `Sources/Inari/Telas/ContasView.swift`

**Interfaces — Consome:** `LinhaDeConta.usoCincoHoras/usoSemana/renovaCincoHoras/renovaSemana/cincoHorasNoLimite` (Tarefa 4), `Paleta`, `MedidasDaIlha`.
- [x] **Passo 1:** aviso de cota, "Trocando…" e mensagem no topo (texto 12, laranja/secundário); um cartão `Paleta.cartao` com uma linha por conta em `Grid` `82 | 1fr | 1fr | 70`, altura `linhaDeConta`, divisória `Paleta.trilho` entre linhas; barra de 5 pt (trilho + preenchimento: 5 h laranja ou `Paleta.vermelho` se `cincoHorasNoLimite`; semana `Paleta.texto`); rótulo normal "5 h · \(renovaCincoHoras ?? "—")" / "semana · \(renovaSemana ?? "—")", compacto "5 h" / "sem"; percentual à direita do rótulo ("—" sem leitura); `linha.leitura` como `help` da linha e, se `semLeitura`, nome em laranja. "EM USO" na ativa; "Trocar" (`BotaoContorno(altura: 26, borda: Paleta.laranja)`) em `podeTrocar`, com as mesmas condições de `disabled`. A caixa de confirmação aparece sob a linha, como hoje, com botões da `Paleta` ("Fechar o Claude e trocar" em `BotaoCheio`).
- [x] **Passo 2:** botão "Ler cotas"/"Ler agora" abaixo do cartão, `BotaoContorno` pequeno, mesmos estados de hoje.
- [x] **Passo 3: verificar** — `swift build` → 0 erros.
- [x] **Passo 4: commit** — `feat: aba Contas no estilo da ilha`

### Tarefa 9: aba Ajustes da ilha (as mais usadas)

**Risco:** não
**Depende de:** Tarefa 6
**Arquivos:**
- Mudar: `Sources/Inari/Telas/AjustesView.swift`

**Interfaces — Consome:** `modelo.ajustes` e `modelo.abrirConfiguracoes` (Tarefa 6), `PreferenciaDeTela` (Tarefa 2), `ConfigDeLembretes.resumoDoHorario` e `minutos(_:)` (Tarefa 3), `Paleta`. **Produz:** `struct SeletorDeTela: View { @Binding var tela: PreferenciaDeTela }` (a Tarefa 10 usa).
- [x] **Passo 1:** dois cartões lado a lado (`Grid` de 2 colunas iguais, espaço 8) conforme o Desenho. LEMBRETES: "Beber água · \(minutos(.agua)) min" e "Levantar e alongar · \(minutos(.alongar)) min" com chave própria (36 × 20, laranja ligada, `#57534E` desligada, área de toque 44 × 30, `accessibilityLabel` "Lembrar de beber água" / "Lembrar de levantar e alongar") ligada a `ajustes.lembretes.agua/alongar`; linha de texto `resumoDoHorario`. ILHA: Tamanho = dois botões em cápsula preta ("Compacto", "Normal"; o ativo laranja com texto `#141210`); Tela = `SeletorDeTela`; Abrir sozinha com aviso [chave]; Mostrar cota na barra [chave] → `ajustes.mostrarCota`.
- [x] **Passo 2:** `SeletorDeTela` no mesmo arquivo, não privado: `Picker` `.menu` com "MacBook (com notch)", uma entrada por `NSScreen.screens` sem notch pelo `localizedName` (`.nome(nome)`), "A tela onde está o mouse", "A tela principal"; preferência por nome cuja tela está desligada continua na lista, com " (desligada)".
- [x] **Passo 3:** abaixo, na largura toda, `Button("Todas as configurações") { modelo.abrirConfiguracoes() }` em `BotaoContorno(altura: medidas.botao, borda: Paleta.laranja)`. Hooks, "Abrir no login" e "Sair" saem daqui (a Tarefa 10 os leva para a janela).
- [x] **Passo 4: verificar** — `swift build` → 0 erros.
- [x] **Passo 5: commit** — `feat: aba Ajustes da ilha com as mais usadas`

### Tarefa 10: janela de configurações

**Risco:** não
**Depende de:** Tarefas 6 e 9 (`SeletorDeTela`; e os hooks saem da `AjustesView` na 9)
**Arquivos:**
- Criar: `Sources/Inari/Configuracoes/JanelaDeConfiguracoes.swift`, `Sources/Inari/Configuracoes/ConfiguracoesView.swift`, `Sources/Inari/Configuracoes/Catalogo.swift`, `Sources/Inari/Configuracoes/SecaoGeral.swift`, `Sources/Inari/Configuracoes/SecaoIlha.swift`, `Sources/Inari/Configuracoes/SecaoLembretes.swift`, `Sources/Inari/Configuracoes/SecaoContas.swift`, `Sources/Inari/Configuracoes/Hooks.swift`
- Mudar: `Sources/Inari/AppInari.swift` (criar a janela e ligar `modelo.abrirConfiguracoes`)

**Interfaces:**
- Consome: `ModeloDoApp.ajustes`, `ModeloDoApp.contas`, `SeletorDeTela`, `ConfigDeLembretes`, o código de hooks e de "Abrir no login" da `AjustesView` de antes da Tarefa 9 (`git show origin/develop:Sources/Inari/Telas/AjustesView.swift`).
- Produz (ponto de extensão do INA-F4):
```swift
struct SecaoDeConfiguracao: Identifiable {
    let id: String           // "geral", "ilha", "lembretes", "contas"
    let titulo: String       // "Geral", "Ilha", "Lembretes", "Contas"
    let icone: String        // SF Symbol do Desenho
    let ordem: Int           // 10, 20, 30, 40
    let conteudo: @MainActor (ModeloDoApp) -> AnyView
}
enum Catalogo {
    /// Única lista do app: uma linha por seção; quem acrescenta seção põe a linha aqui e o arquivo dela ao lado.
    static let secoes: [SecaoDeConfiguracao]   // [.geral, .ilha, .lembretes, .contas] ordenadas por `ordem`
}
extension SecaoDeConfiguracao { static let geral, ilha, lembretes, contas: SecaoDeConfiguracao }  // cada uma no arquivo dela
@MainActor final class JanelaDeConfiguracoes {
    init(modelo: ModeloDoApp)
    func abrir(secao: String? = nil)   // cria na primeira vez, `NSApp.activate()`, `makeKeyAndOrderFront`; `secao` seleciona
}
```
- [x] **Passo 1: `Hooks.swift`** — `struct HooksView: View` com a parte de hooks da `AjustesView` antiga (estado, eventos, Instalar/Remover, backup, erro, aviso fora do `.app`), sem mudar o comportamento; `struct AbrirNoLoginToggle: View` com o `SMAppService` de antes.
- [x] **Passo 2: seções** — Geral (`AbrirNoLoginToggle`; Toggle "Som ao chegar aviso" → `ajustes.som`; `HooksView`; `Button("Sair do Inari")` desabilitado com `contas.trocando`); Ilha (Picker segmentado Compacto/Normal, `SeletorDeTela`, "Abrir sozinha com aviso", "Fechar sozinha quando a lista esvazia", "Mostrar cota na barra"); Lembretes (por tipo: Toggle + `Stepper("\(n) min", value:, in: 15...180, step: 5)`; "Das" / "às" com `Picker` de horas 0–23 e 1–24 mostradas "09:00"; sete Toggles "seg" … "dom" mapeados para `weekday` 2…7, 1; abaixo, `resumoDoHorario` em texto secundário); Contas (`ForEach(contas.linhas)`: nome em negrito, "EM USO" na ativa, `cincoHoras` e `semana` em texto, `leitura` em secundário — laranja se `semLeitura`; botão "Ler cotas"/"Ler agora" com os mesmos estados da aba Contas; nota "Trocar de conta fica na ilha, na aba Contas.").
- [x] **Passo 3: `ConfiguracoesView`** — `NavigationSplitView { List(Catalogo.secoes, selection:) { Label(titulo, systemImage: icone) } } detail: { secao.conteudo(modelo) }`, barra lateral de 180, `Form` `.formStyle(.grouped)` em cada seção, `.tint(Paleta.laranja)`.
- [x] **Passo 4: `JanelaDeConfiguracoes`** — `NSWindow` `[.titled, .closable, .miniaturizable, .resizable]`, 720 × 480, `minSize` 640 × 420, título "Configurações do Inari", `isReleasedWhenClosed = false`, `setFrameAutosaveName("inari.configuracoes")` (centralizada na primeira vez). `AppInari` cria e faz `modelo.abrirConfiguracoes = { janela.abrir() }`; a ilha fecha sozinha ao perder a chave.
- [x] **Passo 5: verificar** — `swift build` → 0 erros.
- [x] **Passo 6: commit** — `feat: janela de configurações com barra lateral`

### Tarefa 11: documentação e prova no app montado

**Risco:** não
**Depende de:** Tarefas 7, 8, 9, 10
**Arquivos:**
- Mudar: `README.md`, `docs/planos/2026-12-03-inari-ilha.md` (andamento)

- [x] **Passo 1:** README — "Instalar" passo 3 vira "Clique na ilha no topo da tela → engrenagem → Todas as configurações → Geral → Instalar hooks"; seção "Configurações" com as quatro seções e como acrescentar uma (arquivo novo + linha no `Catalogo`); tirar "A aba Contas ainda é um espaço reservado" e o item sobre balão; acrescentar a seção "Ilha" (modos, tela, lembretes, sem ícone na barra).
- [x] **Passo 2: prova (sessão que coordena)** — `swift test` verde; `scripts/montar-app.sh`; abrir `build/Inari.app` e conferir com captura de tela (`screencapture`): pílula no notch; abrir/fechar animado; três abas; compacto e normal; tela externa e "mouse"; cota na pílula (anel, número, vermelho a partir de 85 %, dica no mouse, chave desligando); botão "Todas as configurações" abrindo a janela, as quatro seções, mudança de intervalo e de horário refletida na ilha; lembrete forçado (agenda com intervalo curto via variável de ambiente `INARI_LEMBRETE_SEGUNDOS`, só lida em `RelogioDeLembretes`, documentada no README como ferramenta de teste); aviso real do Claude Code abrindo a ilha.
- [x] **Passo 3: commit** — `docs: ilha no README e prova`

### Tarefa 12: raposinha nova e reações dos lembretes

**Risco:** não
**Depende de:** Tarefa 3 (`TipoDeLembrete`)
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift`, `Sources/Inari/Raposinha/QuadrosWebP.swift`, `Sources/Inari/Raposinha/RaposinhaView.swift`
- Trocar: `Sources/Inari/Recursos/raposinha/` pelo conjunto de `~/Downloads/enso-lembretes` (03/12 23:13)
- Teste: `Tests/InariNucleoTests/ReacaoTests.swift`

**Recursos (cópia, sem converter):** de `Rostinhos PNG/` os PNG 00 a 10 (inclusive `08-resmungo-falando.png`, `09-beber-agua.png` e `10-levantar-e-alongar.png`); de `WebP/` os 01 a 07 e o `09-beber-agua.webp`. **Não** copiar `10-levantar-e-alongar.webp` (o operador vai refazer), nem `GIF/` e `Interacao/`. Conferir com `ls Sources/Inari/Recursos/raposinha | wc -l` → 19 arquivos.

**Interfaces — Produz:**
```swift
public enum Reacao: String, Sendable, CaseIterable {
    case repouso, piscada, comemoracao, ouvindo, triste, falando, carinho, resmungo, beberAgua, alongar
    /// "00-repouso.png", "01-piscada.webp" … "07-resmungo.webp", "09-beber-agua.webp", "10-levantar-e-alongar.png"
    public var arquivo: String
    /// PNG de "Reduzir movimento": "09-beber-agua.png", "10-levantar-e-alongar.png" …
    public var imagemParada: String
    /// Só imagem parada, segurada por `duracaoDaPose` (hoje: `.alongar`, até chegar a animação refeita).
    public var soPose: Bool
    public static let duracaoDaPose: TimeInterval = 3
}
// HumorDaRaposinha ganha:
public mutating func lembreteChegou(_ tipo: TipoDeLembrete)  // .agua → .beberAgua; .alongar → .alongar; depois volta à base
public mutating func lembreteConfirmado()                     // "Bebi"/"Alonguei" → .comemoracao

/// Toca quadro a quadro, decodificando só o quadro da vez (memória de 1 quadro, não da animação inteira).
struct AnimacaoWebP {
    init?(url: URL)                       // `CGImageSourceCreateWithURL` com `kCGImageSourceShouldCache: false`
    var quantidade: Int { get }
    func quadro(_ i: Int) -> QuadroWebP?  // decodifica o quadro i agora (`kCGImageSourceShouldCacheImmediately: false`)
}
```
O nome do arquivo deixa de ser `\(numero)-\(rawValue)`: vira um `nomeBase` explícito por caso (`"09-beber-agua"`, `"10-levantar-e-alongar"`), porque `beberAgua` não bate com o arquivo.

- [x] **Passo 1: testes que falham** em `ReacaoTests`: `Reacao.beberAgua.arquivo == "09-beber-agua.webp"`, `.imagemParada == "09-beber-agua.png"`; `Reacao.alongar.arquivo == "10-levantar-e-alongar.png"`, `.soPose == true`, nenhum outro caso com `soPose`; `lembreteChegou(.agua)` → `.beberAgua` e, depois de `animacaoTerminou()`, volta à base (`.ouvindo` com pendência); `lembreteChegou(.alongar)` → `.alongar`; `lembreteConfirmado()` → `.comemoracao`. Um teste que percorre `Reacao.allCases` e confere que `arquivo` e `imagemParada` existem em `Sources/Inari/Recursos/raposinha` (caminho a partir de `#filePath`) — pega arquivo faltando ou nome errado sem abrir o app.
- [x] **Passo 2: ver falhar** — `swift test --filter ReacaoTests` → erro de compilação.
- [x] **Passo 3: implementar** `Reacao` e `HumorDaRaposinha`; copiar os recursos (lista acima).
- [x] **Passo 4: `AnimacaoWebP`** no lugar de `QuadrosWebP.carregar` (que decodificava todos os quadros antes do primeiro: 166 quadros × 0,5 MB = 82 MB no resmungo novo). `RaposinhaView.tocar`: abre a `AnimacaoWebP`, mostra o quadro `i`, dorme a duração dele, segue para `i + 1`; se `reacao.soPose` (ou o arquivo tiver um quadro só), mostra a imagem e segura `Reacao.duracaoDaPose` antes de `animacaoTerminou()`; "Reduzir movimento" fica como está (PNG, 1,5 s).
- [x] **Passo 5: ver passar** — `swift test --filter ReacaoTests` + `swift build`.
- [x] **Passo 6: commit** — `feat: raposinha nova e reações de beber água e alongar`

A Tarefa 6 liga: lembrete novo → `humor.lembreteChegou(tipo)`; "Bebi"/"Alonguei" → `humor.lembreteConfirmado()`. O `CartaoDeLembreteView` não desenha raposinha própria: a reação é a da raposinha da ilha.

## Ondas

- Onda 1: Tarefas 1, 2, 3, 4
- Onda 2: Tarefas 5 e 12
- Onda 3: Tarefa 6
- Onda 4: Tarefas 7, 8, 9
- Onda 5: Tarefa 10
- Onda 6: Tarefa 11

## Andamento

- 03/12 22:50 — plano escrito; código espera o merge do PR #1.
- 03/12 23:30 — escopo cresceu (pedido do operador via orquestradora): janela de configurações com barra lateral; ajustes gravados viram a Tarefa 5 e levam a configuração dos lembretes; Tarefas 9 e 10 refeitas.
- 03/12 23:50 — cota da conta em uso na pílula fechada (pedido do operador via orquestradora): `CotaDaBarra` na Tarefa 4, largura 300/340 na Tarefa 1, `mostrarCota` na 5, desenho na 6, chaves na 9 e na 10.
- 03/12 23:35 — raposinha nova (pedido do operador via orquestradora): Tarefa 12 na onda 2 — troca 00–07, acrescenta 09-beber-agua e a pose parada 10 (sem o WebP do alongar), `Reacao.beberAgua`/`.alongar` e decodificação de um quadro por vez.
- Tarefa 1: feita (onda 1, commit b685d9a, `swift test --filter GeometriaDaIlhaTests` → vermelho "cannot find 'MedidasDaIlha'" visto pela coordenação, depois verde)
- Tarefa 2: feita (onda 1, commit 863d5b0, `swift test --filter EscolhaDeTelaTests` → 13 passando)
- Tarefa 3: feita (onda 1, commit 4563857, `swift test --filter "AgendaDeLembretesTests|ConfigDeLembretesTests"` → 26 passando)
- Tarefa 4: feita (onda 1, commit 86cf139, `swift test --filter "ApresentacaoDeContasTests|BarrasDeContaTests|CotaDaBarraTests|ChegadaDeAvisosTests|InteracaoTests"` → 56 passando)
- Onda 1 conferida: `swift test` → 318 passando; `swift build` → Build complete.
- Decisão: intervalo maior que a janela de horário (ex.: 18–19 h com 180 min) → vence em `fim − 1 min`, nunca fora do horário — custo se errado: um lembrete por dia às 18:59 em configuração estranha.
- Decisão: `mudar` não refaz o `proximo` de um lembrete já na tela — custo se errado: o novo intervalo só vale depois do "Bebi"/"Adiar".
- Decisão: `resumoDoHorario` usa "a" só com 3+ dias corridos ("seg a sex"); 2 dias "sáb e dom" — custo se errado: texto.
- Decisão: `PreferenciaDeTela` `.comNotch`/`.mouse` sem tela que case → principal — custo se errado: nenhum (é a regra geral).
- Decisão: campos novos de `LinhaDeConta` com padrão `nil`/`false` (não quebra quem constrói a linha) e `renovaSemana` = "hoje" quando renova hoje; conta ativa sem janela de 5 h → "Sem leitura ainda" na dica — custo se errado: texto.
- Tarefa 5: feita (onda 2, commit 1d68192, `swift test --filter AjustesDoInariTests` → 6 passando)
- Tarefa 12: feita (onda 2, commit 7f9f364, `swift test --filter ReacaoTests` → 15 passando; 19 arquivos em `Recursos/raposinha`, sem `10-*.webp`)
- Onda 2 conferida: `swift test` → 329 passando; `swift build` → Build complete. Memória do resmungo no Monitor de Atividade fica para a prova (Tarefa 11).
- Tarefa 6: feita (onda 3, commit 88d53ed, `swift test` → 323 passando, `swift build` limpo, `scripts/montar-app.sh` → build/Inari.app, revisada: 1 Crítico e 3 Importantes corrigidos — adiar desfeito pelo `mudar` (teste `mudarComConfigIgualRespeitaOAdiamento`, vermelho→verde), teclado preso após fechar, trava de 500 ms sem os lembretes, `erroDeCanal` sumido)
- Decisão: aberta, o clique na raposinha faz carinho (3 cliques = resmungo), como no LEIA-ME do operador; fechada, o clique na pílula abre; fechar = Recolher, Esc, clique fora — custo se errado: trocar um gesto.
- Decisão: fechar por clique fora não reativa o app anterior (o app clicado já fica com o teclado) — custo se errado: teclado no app errado após clique fora; conferir na prova.
- Decisão (executora): sem `ScrollView` interno em Contas/Ajustes; "Fechar sozinha" só na aba Precisa de você; aviso de cota só abre sozinha sem aviso pendente; mouse em cima medido por `NSEvent.mouseLocation`; `constrainFrameRect` sem ajuste — custo se errado: pequeno, ajuste local.
- Pendente da Tarefa 6 para a prova (Tarefa 11): dica `.help` da cota no painel não-ativante (se não aparecer, rótulo próprio com `onHover`); teclado devolvido ao fechar; sombra cortada na margem de 30 pt.
- Menor (adiado): reabrir durante os 0,3 s do fechamento corta a forma; `atualizarTela` aplica tamanho na hora; `parar()` não desliga `observarConfig`; desligar um lembrete não tira o cartão da tela; observador de `didWake` não guardado; decodificação falha dos ajustes regrava padrões sem log; "1 contas"; `AjustesView.atualizar` só no `onAppear`; barra de rolagem sobre a borda direita.
- Tarefa 7: feita (onda 4, commit e688332, `swift build` → Build complete)
- Tarefa 8: feita (onda 4, commit 80b85b7, `swift build` → Build complete)
- Tarefa 9: feita (onda 4, commit 7d9357f, `swift build` → Build complete)
- Onda 4 conferida: `swift test` → 323 passando; `swift build` limpo.
- Decisão (executora): a trava de clique dos cartões continua em `modelo.agir(mudouEm:)`, não dentro do `CartaoView`; "quando" do cartão não se atualiza sozinho (sem `TimelineView`) — custo se errado: "agora" fica velho até a lista redesenhar.
- Decisão (executora): "Fechar o Claude e trocar" fica vermelho (ação que fecha o Claude); desabilitado com opacidade 0,5; caixa de confirmação sobre preto — custo se errado: cor.
- Decisão (executora): `SeletorDeTela` considera "sem notch" `safeAreaInsets.top <= 0`, o mesmo critério da `JanelaDaIlha`.
- Tarefa 10: feita (onda 5, commit 4642c40, `swift build` limpo, `swift test` → 323 passando, `scripts/montar-app.sh` → build/Inari.app)
- Decisão (executora): ⌘Q com a janela de configurações na frente sai do app (subclasse de `NSWindow`, o app `.accessory` não tem menu); erro de "Abrir ao ligar o Mac" sob a própria chave; "às" só oferece horas depois de "Das" — custo se errado: pequeno.
- Tarefa 11: Passo 1 feito (commit 82fc6f0); Passo 2 (prova visual) com o operador — captura automática saiu preta (tela travada); roteiro em `~/.claude/ichikawa/briefs/inari/2026-12-04-INA-F3-prova-visual.md`. Medido sem tela: RSS 73 → 72,5 MB e CPU 0–1,7 % em ~60 s com dois lembretes.
- Revisão final (branch inteira): 0 Crítico, 2 Importantes corrigidos (commit d74f734, `swift test` → 323 passando, `swift build` limpo) — botões com estilo próprio ignoravam `.disabled` (agora apagam a 0,4); cartões "Esperando você" e "O turno falhou" no compacto só tinham "Dispensar".
- Decisão: sem ação a decidir (só Dispensar), "Abrir sessão" vira o botão cheio nos dois modos — *assumida, a confirmar* — custo se errado: trocar o destaque de um botão.
- Menor (adiado, revisão final): rótulo duplicado em `SecaoContas.swift:27`; "Abrir no login" no erro de `Hooks.swift:97` e "Abrir no Claude" no README; telas com o mesmo nome no `SeletorDeTela`; `recolher()` devolve o teclado (deveria `devolverTeclado: false`); dica da cota sem `ativa.leitura`; README tirou o aviso de "visual não conferido" antes da prova; ⌘Q falha com Caps Lock e falta ⌘W; clicar na janela de configurações não fecha a ilha.
- Tarefa 11: feita — prova visual dos 13 passos feita pelo operador (INA-Q22, 04/12 02:42, "Tudo certo"); gate antes do merge: `swift test` → 323 passando, `swift build` limpo, `scripts/montar-app.sh` → build/Inari.app.
