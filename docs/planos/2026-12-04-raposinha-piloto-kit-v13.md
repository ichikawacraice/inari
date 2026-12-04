# Raposinha: piloto de repouso, piscada e fala do kit v1.3 (INA-F24) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o pedido do operador e o LEIA-ME do kit fixam os ativos, os tempos (350 ms, 600 ms), o recorte antigo só na reserva e a imagem parada; o que sobrou de aberto está em "Decisões assumidas".

**Objetivo:** o app passa a mostrar o repouso, a piscada (5 quadros, 350 ms) e a fala (ciclo de 600 ms) do kit v1.3, com os ativos antigos como reserva.
**Arquitetura:** cada `Reacao` ganha uma lista de fontes em ordem de preferência (`FonteDeReacao`: arquivo, recorte opcional, duração-alvo opcional) e uma lista de imagens paradas. O laço de quadros sai da `RaposinhaView` para o núcleo (`TocadorDeReacao`), que abre a primeira fonte que decodifica e toca ciclos inteiros; a vista só desenha. O decodificador `AnimacaoWebP` não muda.
**Stack:** Swift 6, SwiftPM, macOS 15, SwiftUI + Core Animation, swift-testing.
**Branch:** `f24-piloto-repouso-piscada-fala` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter ReacaoTests` / `--filter AnimacaoWebPTests` / `--filter TocadorDeReacaoTests` + `swift build`

## Origem dos ativos

Kit v1.3, `inari/piloto-app/` (zip `~/Downloads/inari-kit-de-arte.zip`, 04/12 12:21; mesmo SHA-256 da cópia em `~/Documents/Codex/2026-12-04/…/work/kit/inari/piloto-app/`). Cópia sem converter, com nome próprio:

| Kit | App (`Sources/Inari/Recursos/raposinha/`) | Conteúdo |
|---|---|---|
| `repouso.png` | `v13-repouso.png` | 1024 × 1024, 1 quadro |
| `piscada.webp` | `v13-piscada.webp` | 320 × 320, 5 quadros × 70 ms = 350 ms |
| `fala.webp` | `v13-fala.webp` | 320 × 320, 5 quadros, 600 ms |

## Restrições globais

- Não matar nem reabrir o Inari em uso (`Projects/inari/build/Inari.app`): F20 e F21 fazem provas com ele vivo. A validação visual é numa bancada fora do app (Tarefa 4).
- Preservar F17 (gestos sorteados, `AgendaDoRepouso`) e F18 (`CorpoVivoView`): nada nelas muda.
- O recorte `1...14` só vale para `01-piscada.webp`; o `1...47` só para `03-ouvindo.webp`.
- Identificadores em português sem acento; textos de interface em PT-BR (nenhum texto novo aqui).

## Foco de revisão

- Ativo novo ausente ou corrompido → toca o antigo como antes (com o recorte antigo). Teste: `TocadorDeReacaoTests.reservaUsaORecorteAntigo`.
- Troca de reação no meio da fala → para na hora, sem chamar `animacaoTerminou` (quem trocou já decidiu a próxima). Teste: `TocadorDeReacaoTests.canceladoParaSemTerminar`.
- Reduzir Movimento na piscada ou na fala → imagem parada com o enquadramento do repouso novo, não a careta antiga. Teste: `ReacaoTests.reduzirMovimentoUsaORepousoNovo`.
- Fala que repete o ciclo curto → dura o mesmo que a antiga (10 s), terminando num ciclo inteiro. Teste: `ReacaoTests.falaRepeteCiclosAteADuracaoAntiga`.

## Decisões assumidas

- **Nenhum evento dispara a fala hoje** (`.falando` só existe no `enum`; `HumorDaRaposinha` nunca a escolhe). "Preservar a duração e o cancelamento do evento que a dispara" vira: a reação `.falando` dura o que a antiga dura (10 s, 17 ciclos de 600 ms = 10,2 s) e é cancelada na troca de reação, como toda reação. Qual evento deve fazer falar fica para o lote seguinte. *assumida, a confirmar.* Custo se errado: trocar uma constante.
- O repouso novo vale também para `olharDeLado` e `olharPraCima` (movimento por código sobre o PNG do repouso). *assumida, a confirmar.*
- Imagem parada de Reduzir Movimento: `v13-repouso.png` para repouso, piscada, fala e olhares; reserva = o PNG antigo de cada um. *assumida, a confirmar.*
- As demais reações (comemoração, ouvindo, triste, carinho, resmungo, água, alongar, inclinar) seguem com a arte antiga; ficam para os lotes seguintes.

### Tarefa 1: fontes por reação no núcleo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift` (troca `arquivo`, `trecho`, `imagemParada` por `fontes` e `paradas`)
- Criar: `Sources/Inari/Recursos/raposinha/v13-repouso.png`, `v13-piscada.webp`, `v13-fala.webp` (cópia do kit)
- Teste: `Tests/InariNucleoTests/ReacaoTests.swift` (ajusta os testes que usam as propriedades antigas, linhas ~85–160)

**Interfaces:**
- Produz:
  ```swift
  public struct FonteDeReacao: Equatable, Sendable {
      public let arquivo: String
      public let trecho: ClosedRange<Int>?      // só WebP antigo
      public let duracaoAlvo: TimeInterval?     // repete ciclos inteiros até ~isto
      public init(_ arquivo: String, trecho: ClosedRange<Int>? = nil, duracaoAlvo: TimeInterval? = nil)
      /// 1 sem alvo; senão max(1, round(alvo / duracaoDoCiclo)).
      public func ciclos(duracaoDoCiclo: TimeInterval) -> Int
  }
  extension Reacao {
      public var fontes: [FonteDeReacao]   // em ordem de preferência
      public var paradas: [String]         // Reduzir Movimento, em ordem de preferência
  }
  ```
  Constante `Reacao.duracaoDaFalaAntiga: TimeInterval = 10`.
  Fontes: repouso/olharDeLado/olharPraCima → `v13-repouso.png`, `00-repouso.png`; piscada → `v13-piscada.webp`, `01-piscada.webp` (trecho 1...14); falando → `v13-fala.webp` (alvo 10), `05-falando.webp`; inclinarCabeca → `03-ouvindo.webp` (1...47); as outras → `<nomeBase>.webp`.
  Paradas: repouso/olhares → `v13-repouso.png`, `00-repouso.png`; piscada → `v13-repouso.png`, `01-piscada.png`; falando → `v13-repouso.png`, `05-falando.png`; as outras → `<nomeBase>.png`.

- [ ] **Passo 1: testes que falham** — `piscadaUsaASequenciaNovaInteira` (`fontes[0] == FonteDeReacao("v13-piscada.webp")`, `fontes[1] == FonteDeReacao("01-piscada.webp", trecho: 1...14)`); `recorteSoNoWebPAntigo` (para toda reação, fonte com `trecho != nil` não começa com `v13-`); `falaRepeteCiclosAteADuracaoAntiga` (`Reacao.falando.fontes[0].ciclos(duracaoDoCiclo: 0.6) == 17`, `fontes[1].ciclos(duracaoDoCiclo: 10) == 1`); `reduzirMovimentoUsaORepousoNovo` (`paradas.first == "v13-repouso.png"` para repouso, piscada, falando, olharDeLado, olharPraCima); o teste de existência de arquivos (linha ~155) passa a conferir toda `fontes[].arquivo` e `paradas[]`; os demais testes antigos reescritos com `fontes`/`paradas`.
- [ ] **Passo 2: ver falhar** — `swift test --filter ReacaoTests` → erro de compilação (`fontes` não existe).
- [ ] **Passo 3: implementar** em `Reacao.swift`; copiar os 3 ativos do kit com os nomes da tabela.
- [ ] **Passo 4: ver passar** — mesmo comando → PASS. (`swift build` ainda quebra na `RaposinhaView`; a Tarefa 2 conserta, então 1 e 2 vão no mesmo commit.)

### Tarefa 2: tocador no núcleo e vista enxuta

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/TocadorDeReacao.swift`
- Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift` (`tocar`, `url`)
- Teste: `Tests/InariNucleoTests/TocadorDeReacaoTests.swift`, `Tests/InariNucleoTests/AnimacaoWebPTests.swift` (um teste novo)

**Interfaces:**
- Consome: `FonteDeReacao`, `Reacao.fontes`, `Reacao.paradas`, `AnimacaoWebP`.
- Produz:
  ```swift
  @MainActor public enum TocadorDeReacao {
      /// Primeira fonte cujo arquivo resolve e decodifica.
      public static func abrir(_ fontes: [FonteDeReacao], url: (String) -> URL?) -> (fonte: FonteDeReacao, url: URL, animacao: AnimacaoWebP)?
      /// Primeiro quadro da primeira imagem parada que decodifica.
      public static func parada(_ nomes: [String], url: (String) -> URL?) -> CGImage?
      /// Toca `fonte.ciclos(...)` ciclos inteiros (cada ciclo = uma AnimacaoWebP nova da mesma URL),
      /// respeitando o trecho, com prazo contínuo (desconta o tempo de compor). Chama `mostrar`
      /// a cada quadro. Devolve false se a Task foi cancelada (sem terminar), true ao fim.
      public static func tocar(_ aberta: (fonte: FonteDeReacao, url: URL, animacao: AnimacaoWebP),
                               mostrar: (CGImage) -> Void) async -> Bool
  }
  ```
  Duração do ciclo = soma das durações dos quadros do trecho, medida no primeiro ciclo. Animação de 1 quadro: mostra e devolve true. Trecho: descarta os quadros antes de `lowerBound` sem mostrar (como hoje).
  `RaposinhaView.tocar` passa a: movimento → primeiro quadro de `abrir(fontes)` + `mover`; Reduzir Movimento → `parada(reacao.paradas)` + 1,5 s; senão `abrir` (falhou → `animacaoTerminou`) e `tocar`; `animacaoTerminou` só se `tocar` devolveu true e a Task não foi cancelada.

- [ ] **Passo 1: testes que falham** (usam a pasta real de recursos, como `AnimacaoWebPTests`) — `piscadaNovaMostraCincoQuadros` (5 chamadas de `mostrar`, devolve true); `reservaUsaORecorteAntigo` (`abrir` com `[FonteDeReacao("nao-existe.webp"), FonteDeReacao("01-piscada.webp", trecho: 1...14)]` escolhe a 2ª; `tocar` mostra 14 quadros); `canceladoParaSemTerminar` (Task com a fala nova cancelada logo após o 1º quadro → devolve false, quadros < 85); `paradaPulaOQueNaoDecodifica` (`parada(["nao-existe.png", "v13-repouso.png"])` → imagem 1024 × 1024). Em `AnimacaoWebPTests`: `kitV13`: `v13-piscada.webp` 5 quadros somando 0,35 s, `v13-fala.webp` 5 quadros somando 0,6 s (tolerância 0,001), `v13-repouso.png` 1 quadro.
- [ ] **Passo 2: ver falhar** — `swift test --filter TocadorDeReacaoTests` → erro de compilação.
- [ ] **Passo 3: implementar** `TocadorDeReacao.swift` e enxugar `RaposinhaView`.
- [ ] **Passo 4: ver passar** — `swift test --filter "ReacaoTests|TocadorDeReacaoTests|AnimacaoWebPTests"` + `swift build` → PASS, 0 erros.
- [ ] **Passo 5: commit (Tarefas 1+2)** — `feat: raposinha usa repouso, piscada e fala do kit v1.3 com reserva nos ativos antigos (INA-F24)`

### Tarefa 3: documentação

**Risco:** não · **Depende de:** Tarefa 2
**Arquivos:** Mudar: `README.md` (uma linha sobre os ativos v13 e a reserva) e este plano (andamento).
- [ ] Commit `docs: …`.

### Tarefa 4: bancada isolada (validação, fora do repositório)

**Risco:** não · **Depende de:** Tarefa 2 · feita pela sessão dona
**Arquivos:** `…/side-session-notes/local_32a216cd-…/INA-F24-bancada/` (main.swift compilado com `swiftc` junto de `Sources/InariNucleo/*.swift`).
- Renderiza com `CALayer` (mesmos filtros da `VistaDoCorpo`: `resizeAspect`, `trilinear`, `linear`) a 28 pt @1x, 28/56/80 pt @2x: repouso antigo, repouso novo, os 5 quadros da piscada, os 5 da fala, a parada de Reduzir Movimento → prancha PNG sobre preto.
- Mede o enquadramento (caixa alfa normalizada, eixo x e apoio) do repouso novo × 1º quadro da piscada × 1º da fala × repouso antigo.
- Mede no relógio, chamando o `TocadorDeReacao` de verdade: piscada ≈ 350 ms, fala 17 ciclos ≈ 10,2 s, troca de reação no meio da fala (cancelamento em ~1 s) e retorno ao repouso (o humor volta à base com `animacaoTerminou`).
- Gate: `swift test`, `swift build`, `scripts/montar-app.sh` (monta no worktree, **não abre** o app).

## Próximos lotes (recado de quem faz a arte, 04/12 12:31)

Ordem pedida: (1) validar o piloto na ilha real a 28/56/80 pt, com Reduzir Movimento e retorno ao repouso; (2) ligar as demais poses aos eventos reais, um disparador e um teste por pose (as 30 sequências estão em `quadros/` do kit, durações em `manifesto.json`); (3) acabar o rig (pivôs, pupilas independentes, gestos sutis a 28 pt); (4) decidir se o Rive entra na versão distribuída, depois do teste na ilha.

Ritmo (operador, 04/12: "dá nem pra ver o que tá acontecendo" no resmungo e na água): no manifesto a ação é o quadro do meio, com 120 ms. O lote 2 usa o ritmo próprio do app, não o do manifesto: 1º quadro 250 ms, ação ~1,4 s, último 900 ms; laços 2,5× mais lentos; piscada e fala mantêm 350/600 ms. A prévia compara os dois (seletor "Ritmo do kit"). Se ficar com cara de slide, mais quadros intermediários são com quem faz a arte, ou o Rive (interpola entre poses).

Rive, já entregue (`~/Documents/Codex/2026-12-04/…/outputs/`):
- `inari.riv` (9 MB), exportado e validado no runtime oficial. **Tem vinheta na abertura** (plano atual do Rive).
- `inari-projeto-rive.zip` → `inari-rive/contrato.json`: artboard `Inari`, máquina `Expressoes do Inari`, entradas `olharX`/`olharY` (−1…1), `humor` (repouso, feliz, triste, surpresa, bravo, sono, pensando), `falando` (booleano, ciclo enquanto ativo) e 30 gatilhos `pose…` (um por sequência).
- Instrução: só depois do piloto raster; testar numa build isolada com o raster de reserva. Runtime candidato: pacote SwiftPM `rive-ios` (binário), a conferir no macOS sem Xcode.
- Conflito a decidir: o salto de escala do piloto (INA-Q44) some se as demais poses raster entrarem no lote 2; o Rive substituiria tudo.

## Ondas

Onda 1: Tarefas 1+2 (um executor, um commit) · Onda 2: Tarefas 3 e 4.

## Andamento

- [ ] Tarefas 1+2
- [ ] Tarefa 3
- [ ] Tarefa 4 / gate
