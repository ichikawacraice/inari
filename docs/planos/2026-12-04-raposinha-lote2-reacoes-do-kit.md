# Raposinha: lote 2, reações do app com as poses do kit v1.3 (INA-F24) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o operador escolheu (INA-Q44, 04/12: "Sim, lote 2") trocar já as reações do app pelas poses do kit, com o ritmo calmo e o dissolve da prévia, prontas para receber quadros novos sem mexer no código. Piloto: `docs/planos/2026-12-04-raposinha-piloto-kit-v13.md`.

**Objetivo:** ouvindo, carinho, resmungo, comemoração, triste, beber água e alongar passam a usar as poses do kit v1.3 (mesma escala do repouso novo: acaba o salto), tocadas no ritmo do app e com dissolve, e trocar a arte depois é só rodar um script.
**Arquitetura:** as sequências do kit entram como PNGs em `Recursos/raposinha/v13/<sequencia>/` com um `v13/sequencias.json` (quadros, durações do manifesto, laço, trecho de ação). O núcleo ganha o catálogo, o ritmo do app e uma fonte de quadros PNG que se toca como a `AnimacaoWebP` (protocolo comum). O `TocadorDeReacao` toca qualquer uma; laço repete até a reação mudar. A `CorpoVivoView` faz o dissolve.
**Stack:** Swift 6, SwiftPM, macOS 15, SwiftUI + Core Animation, swift-testing, `sips` e `jq` no script.
**Branch:** `f24-lote2-reacoes-do-kit` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter "ReacaoTests|TocadorDeReacaoTests|SequenciasDoKitTests|AnimacaoWebPTests"` + `swift build`

## Restrições globais

- Não abrir o app (o Inari do operador está vivo); `scripts/montar-app.sh` monta só no worktree.
- F17 (`AgendaDoRepouso`, pesos e regras) e F18 (respiração, balanço, atenção) não mudam de comportamento.
- Piscada e fala do piloto mantêm 350 ms e ciclos de 600 ms; o recorte `1...14` segue só na piscada antiga.
- Reserva: sem a sequência do kit (pasta, catálogo ou PNG ilegível), toca o WebP antigo da reação, como hoje.
- Identificadores em português sem acento.

## Foco de revisão

- Pendência chega e fica: `ouvindo` é laço e tem de repetir até a pendência acabar, não congelar no último quadro (hoje `animacaoTerminou` devolve a mesma reação e o `.task(id:)` não reinicia). Teste: `TocadorDeReacaoTests.lacoRepeteAteCancelar`.
- Clique no meio do laço → carinho começa na hora. Mesmo teste (cancelamento devolve false).
- Reduzir Movimento numa reação do kit → imagem parada do kit (mesma escala), nunca a antiga quando a nova existe. Teste: `ReacaoTests.paradasDoKitPrimeiro`.
- Quadros novos de quem faz a arte (8 a 12, com `acao`) entram só pelo script, sem código. Teste: `SequenciasDoKitTests.ritmoComAcao`.

## Decisões assumidas

- `ouvindo` usa a pose do kit (com fones de ouvido), que é o mapeamento do próprio kit (`contrato.json`: ouvindo → poseOuvindo). *assumida, a confirmar.*
- `inclinarCabeca` (gesto parado da F17) usava `03-ouvindo.webp` 1–47; o kit não tem essa inclinação. Vira movimento por código sobre o repouso v1.3 (`MovimentoDeRepouso.inclinar`: só gira 9° presa embaixo, sem passo, ida 0,5 s, fica 1,2 s, volta 0,5 s). *assumida, a confirmar.* Gestos novos do kit (pensando, espiando, coçando a orelha, bocejo, farejando) ficam para um lote de gestos.
- Ritmo do app (operador aprovou na prévia): fora de laço, sem `acao` → 1º quadro 0,25 s, quadros do meio dividem 1,4 s, último 0,9 s; laço → durações do manifesto × 2,5; com `acao` → quadros fora da ação no tempo do manifesto e a ação esticada até somar ao menos 1,4 s.
- Dissolve de 120 ms só entre quadros de sequência PNG (não nos WebP de 20 qps nem com Reduzir Movimento).
- PNGs reduzidos a 320 px (como a `v13-piscada.webp`; 80 pt @2x = 160 px).
- Imagem parada (Reduzir Movimento) de cada reação: o quadro de ação do kit — ouvindo `01.png`, os outros `02.png`; reserva = PNG antigo.

### Tarefa 1: ativos e script de importação

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `scripts/importar-sequencias-do-kit.sh`
- Criar (gerados pelo script): `Sources/Inari/Recursos/raposinha/v13/sequencias.json`, `Sources/Inari/Recursos/raposinha/v13/{ouvindo,carinho,resmungo,comemoracao,triste,bebendo-agua,levantando-e-alongando}/NN.png`

**Interfaces:**
- Produz: `scripts/importar-sequencias-do-kit.sh <pasta-inari-do-kit> <sequencia>...` — para cada sequência lê `manifesto.json` (`.sequencias[nome]`: `quadros`, `duracoesMs`, `loopSugerido`, `acao` opcional), apaga e recria `v13/<nome>/`, reduz cada PNG com `sips -Z 320`, e grava/mescla em `v13/sequencias.json` a entrada `{"quadros": ["01.png", …], "duracoesMs": […], "laco": bool, "acao": [i, j] | ausente}` (índices 0-based, inclusive), JSON ordenado (`jq -S`). Sai com erro claro se a sequência não existe no manifesto ou se um PNG falta. `set -euo pipefail`.
- Kit: `/Users/ichikawacraice/Documents/Codex/2026-12-04/referenced-chatgpt-conversation-this-is-an/work/kit/inari`.

- [ ] **Passo 1:** escrever o script; rodar com as 7 sequências → 21 PNGs de 320 × 320 e o JSON com 7 entradas (`jq 'keys|length'` → 7; `ouvindo.laco` → true; `carinho.duracoesMs` → [120,120,300]).
- [ ] **Passo 2:** rodar de novo com uma só (`carinho`) → o JSON continua com 7 entradas (mescla, não sobrescreve).
- [ ] **Passo 3:** commit junto da Tarefa 2 (os testes da 2 conferem os arquivos).

### Tarefa 2: catálogo, ritmo e quadros PNG no núcleo

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/SequenciasDoKit.swift`
- Mudar: `Sources/InariNucleo/AnimacaoWebP.swift` (só `extension AnimacaoWebP: FonteDeQuadros {}` no fim; nada mais)
- Teste: `Tests/InariNucleoTests/SequenciasDoKitTests.swift`

**Interfaces:**
- Produz:
  ```swift
  public protocol FonteDeQuadros: AnyObject {
      var quantidade: Int { get }
      func proximo() -> (imagem: CGImage, duracao: TimeInterval)?
  }
  public struct SequenciaDoKit: Decodable, Equatable, Sendable {
      public let quadros: [String]
      public let duracoesMs: [Int]
      public let laco: Bool
      public let acao: [Int]?            // [i, j], 0-based inclusive
  }
  public struct CatalogoDoKit: Sendable {
      public init?(url: URL)             // lê sequencias.json; nil se faltar ou não decodificar
      public init(_ sequencias: [String: SequenciaDoKit])
      public subscript(nome: String) -> SequenciaDoKit? { get }
  }
  public enum RitmoDoApp {
      public static func duracoes(_ s: SequenciaDoKit) -> [TimeInterval]   // regra em "Decisões assumidas"
  }
  public final class QuadrosPNG: FonteDeQuadros {
      /// nil se algum PNG faltar ou não decodificar (para cair na reserva).
      public init?(pasta: URL, quadros: [String], duracoes: [TimeInterval])
  }
  ```
- [ ] **Passo 1: testes que falham** — `ritmoSemAcao` (`[120,120,300]`, não laço → `[0.25, 1.4, 0.9]`; 4 quadros `[120,120,120,300]` → `[0.25, 0.7, 0.7, 0.9]`); `ritmoDeLaco` (`[120,120,300]` laço → `[0.3, 0.3, 0.75]`); `ritmoComAcao` (8 quadros de 80 ms, `acao: [3, 4]` → quadros 0–2 e 5–7 em 0,08, quadros 3 e 4 em 0,7 cada); `catalogoReal` (o `v13/sequencias.json` dos recursos decodifica, tem as 7, e todo quadro listado existe); `quadrosPNGLeTodos` (`QuadrosPNG` do `carinho` → 3 quadros, 320 px, durações as passadas, depois nil); `quadrosPNGSemArquivoEhNil`.
- [ ] **Passo 2: ver falhar** — `swift test --filter SequenciasDoKitTests` → erro de compilação.
- [ ] **Passo 3: implementar.**
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.

### Tarefa 3: reações usam o kit, laço e dissolve

**Risco:** não
**Depende de:** Tarefa 2
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift` (fontes, paradas, `movimento`, `MovimentoDeRepouso.inclinar`)
- Mudar: `Sources/InariNucleo/TocadorDeReacao.swift`
- Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift`, `Sources/Inari/Raposinha/CorpoVivoView.swift`
- Teste: `Tests/InariNucleoTests/ReacaoTests.swift`, `Tests/InariNucleoTests/TocadorDeReacaoTests.swift`

**Interfaces:**
- Consome: `FonteDeQuadros`, `CatalogoDoKit`, `RitmoDoApp`, `QuadrosPNG`.
- Produz:
  - `FonteDeReacao` ganha `public let sequencia: String?` e `public init(sequencia: String)` (arquivo = `""`, trecho e alvo nil). As fontes de WebP/PNG seguem com `init(_ arquivo:…)`.
  - Fontes: ouvindo → `[sequencia "ouvindo", "03-ouvindo.webp"]`; carinho → `[sequencia "carinho", "06-carinho.webp"]`; resmungo → `"resmungo"`/`07-resmungo.webp`; comemoracao → `"comemoracao"`/`02-comemoracao.webp`; triste → `"triste"`/`04-triste.webp`; beberAgua → `"bebendo-agua"`/`09-beber-agua.webp`; alongar → `"levantando-e-alongando"`/`10-levantar-e-alongar.webp`; inclinarCabeca → as do repouso (`v13-repouso.png`, `00-repouso.png`). Repouso, piscada, fala e olhares como estão.
  - Paradas: ouvindo → `["v13/ouvindo/01.png", "03-ouvindo.png"]`; carinho → `["v13/carinho/02.png", "06-carinho.png"]`; idem resmungo, comemoracao, triste, `v13/bebendo-agua/02.png`+`09-beber-agua.png`, `v13/levantando-e-alongando/02.png`+`10-levantar-e-alongar.png`; inclinarCabeca → as do repouso.
  - `Reacao.inclinarCabeca.movimento == .inclinar`; `MovimentoDeRepouso` ganha `case inclinar`.
  - `TocadorDeReacao`:
    ```swift
    public struct Aberta { public let fonte: FonteDeReacao; public let quadros: any FonteDeQuadros
                           public let laco: Bool; public let suave: Bool   // suave = sequência PNG
                           let reabrir: () -> (any FonteDeQuadros)? }
    public static func abrir(_ fontes: [FonteDeReacao], url: (String) -> URL?, catalogo: CatalogoDoKit?) -> Aberta?
    public static func tocar(_ aberta: Aberta, mostrar: (CGImage) -> Void) async -> Bool
    ```
    Fonte com `sequencia`: pega no catálogo, `url("v13/<nome>")` como pasta, durações de `RitmoDoApp`; falta qualquer coisa → próxima fonte. `laco`: repete ciclos até a Task ser cancelada (devolve false). `parada(_:url:)` não muda (já aceita `"v13/…/02.png"` via `url`).
  - `RaposinhaView`: catálogo carregado uma vez (`static let catalogo = CatalogoDoKit(url: …"v13/sequencias.json")`); `url(_:)` resolve também caminhos com subpasta (`v13/carinho` → pasta; `v13/carinho/02.png` → arquivo) — monte com `Bundle.module.resourceURL!.appendingPathComponent("Recursos/raposinha/" + nome)` e confira existência; `mover(.inclinar)` gira `±9°` alternando o lado, sem passo; passa `transicao: aberta.suave && !reduzirMovimento ? 0.12 : 0` à `CorpoVivoView`.
  - `CorpoVivoView`: `let transicao: TimeInterval`; em `mostrar`, com `transicao > 0` e imagem anterior, um `CATransition` `.fade` dessa duração na camada `imagem` (chave própria, não a `"vivo"`); com 0, como hoje.
- [ ] **Passo 1: testes que falham** — `ReacaoTests.reacoesDoAppUsamOKit` (para as 7, `fontes[0].sequencia` é o nome do kit e `fontes[1].arquivo` o WebP antigo); `paradasDoKitPrimeiro` (`Reacao.carinho.paradas.first == "v13/carinho/02.png"`, `ouvindo` → `v13/ouvindo/01.png`); `inclinarEhMovimento` (`.inclinarCabeca.movimento == .inclinar`, nenhuma fonte com trecho `1...47`); existência: toda parada e todo arquivo de fonte existe (sequência: pasta e quadros pelo catálogo). `TocadorDeReacaoTests.sequenciaDoKitTocaComRitmoDoApp` (`abrir` de `Reacao.triste.fontes` com o catálogo real → `fonte.sequencia == "triste"`, `suave`, durações somam 2,55 s — confira por `RitmoDoApp`, sem tocar); `semCatalogoCaiNaReserva` (catálogo nil → `04-triste.webp`); `lacoRepeteAteCancelar` (ouvindo: cancelar a Task de dentro do `mostrar` no 4º quadro, ou seja, já no 2º ciclo → devolve false com 4 quadros mostrados).
- [ ] **Passo 2: ver falhar** — filtro da verificação → erro de compilação/falha.
- [ ] **Passo 3: implementar.**
- [ ] **Passo 4: ver passar** — filtro da verificação + `swift build`.
- [ ] **Passo 5: commit (Tarefas 1–3)** — `feat: reações da raposinha usam as poses do kit v1.3 com ritmo do app e dissolve (INA-F24)`

### Tarefa 4: documentação e validação (sessão dona)

- README: a linha da arte passa a citar as 7 reações do kit, o script de importação e que a inclinação de cabeça é por código.
- Bancada (`side-session-notes/…/INA-F24-bancada/`): enquadramento das 7 sequências contra o repouso v1.3; laço e cancelamento no relógio.
- Gate: `swift test`, `swift build`, `scripts/montar-app.sh`.

## Ondas

Onda 1: Tarefas 1–3 (um executor, em ordem, um commit) · Onda 2: Tarefa 4.

## Andamento

- [x] Tarefas 1–3 (executor; 43 testes do filtro ok; bancada: 1º quadro das 7 sequências = repouso v1.3, laço 9 quadros em 4 s e cancela no clique)
- [ ] Tarefa 4 / gate
