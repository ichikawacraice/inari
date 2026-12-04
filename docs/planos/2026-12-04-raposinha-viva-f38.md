# INA-F38 · Raposinha viva: acessório do dia, olhares, ideias e roteiros de surpresa — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** a raposinha usa um acessório do dia por horas em todas as animações, olha e se move para o lado com a arte do kit e faz roteiros de surpresa escolhidos por um diretor.
**Arquitetura:** núcleo puro e testado (âncora da cabeça medida nos olhos/nariz, guarda-roupa, roteiros, diretor, humor com fila de batidas); a vista compõe acessório e efeitos em camadas do Core Animation transformadas pela âncora de cada quadro.
**Stack:** Swift 6, SwiftPM, SwiftUI + Core Animation, Swift Testing.
**Branch:** `f38-raposinha-viva` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build` (do CLAUDE.md)

## Desenho

**Intenção.** O operador quer "o mascote mais legal e desejado da internet": a raposinha precisa parecer alguém que
mora na ilha, com gosto próprio e pequenas surpresas, e não um repertório de gestos em sorteio. Três coisas fazem isso:
(1) um **acessório do dia** que ela usa por horas, em todas as animações; (2) **olhar e se mover para o lado** com a
arte do kit (olhares e vistas), não só girando a imagem; (3) **roteiros** curtos de várias batidas (olha para cima →
a lâmpada acende; põe o acessório → coração) escolhidos por um **diretor** que dosa ritmo, raridade e contexto.
Personalidade e regras de vida: `docs/raposinha/biblia.md`.

**Objetivos.** Acessório do dia persistente (sobrevive a reabrir o app) e trocado com cena; olhares (9 direções) e
vistas (¾, perfil, costas) do kit; efeitos sobre a cabeça (lâmpada, coração, estrelinhas, interrogação, exclamação,
nuvem, confete, três zês); catálogo de roteiros com gatilho, batidas, raridade e cooldown; diretor puro e testado;
bíblia; pedidos de arte prontos para o que falta (`docs/raposinha/pedidos-de-arte.md`).

**Não-objetivos.** Rive (frente separada); som; acessórios colecionáveis; mudar as reações aos eventos do Claude
(F24/F28 ficam como estão).

**Anti-objetivos (fracasso mesmo funcionando).** Atrapalhar: surpresa no meio de aviso, pendência ou trabalho; virar
metrônomo (mesmo roteiro em seguida, ritmo regular); acessório "flutuando" fora da cabeça; gastar CPU (meta do F18:
repouso < 2 %).

**Restrições.** Quadros do app em 320 px (o kit é 1024², apoio y=820, eixo x=512); "Reduzir movimento" e oclusão já
desligam o corpo vivo.

### O que a medição decidiu (pergunta-chave do brief)

Os 23 acessórios do kit são camadas de 1024² **alinhadas ao repouso frontal** (`referencia/00-repouso.png`, igual a
`modelo/olhar-centro.png` e ao primeiro quadro de cada sequência). Sobre outros quadros a cabeça se move (escondendo
desce até 19 %, dormindo desce 5 %), então colar a camada fixa faz o óculos flutuar. Protótipo descartável (128 px,
manchas escuras com luminância < 70 e alfa ≥ 200, vizinhança de 4):

| quadro | maiores manchas (área @x,y) | leitura |
|---|---|---|
| repouso | 117 @50,74 · 107 @83,70 · 18 @69,79 | olhos + nariz |
| escondendo 03 | 117 @50,88 · 106 @83,84 · 18 @69,93 | olhos acompanham a descida |
| dormindo 04 | 20 @69,84 · 13 @83,75 · 13 @50,80 | olhos fechados; o nariz dá a translação |
| ¾ direita | 123 @66,67 · 61 @93,67 · 21 @85,73 | par de olhos mais estreito |
| perfil / costas | um olho só / nada | sem âncora |

**Consequência:** compor por código serve para o acessório do dia em **todas** as sequências frontais, nos olhares e
nas vistas ¾. Perfil e costas precisam de arte própria por acessório (pedido de arte); até chegar, o diretor só
escolhe roteiros de perfil/costas sem acessório na cabeça. A âncora é medida **no app, a cada quadro mostrado** (128 px,
custo ínfimo): arte nova que o operador entregar já sai ancorada, sem tabela para manter em sincronia.

### Abordagens consideradas

| | Como | Troca | |
|---|---|---|---|
| A | Quadro desenhado para cada sequência × acessório | arte perfeita; 28 seq × 4 acessórios ≈ 1 300 PNGs, cada acessório novo multiplica | descartada |
| B | Tabela de âncoras gerada por script offline (JSON no repo) | nada em tempo de execução; arte nova exige rodar script e manter o JSON | descartada |
| **C** | **Âncora medida no app pelos olhos/nariz; camada do acessório transformada por quadro** | custo ínfimo; arte nova funciona sozinha; perfil/costas sem acessório até haver arte | **escolhida** |

Diretor: (i) sorteio ponderado (a `AgendaDoRepouso` de hoje) — sem cena nem ritmo; (ii) **diretor com orçamento de
surpresa** (como o "AI Director" de jogos: calma longa, surpresa rara, nada em seguida) — escolhido; (iii) árvore de
comportamento — mais poder que o necessário, difícil de testar.

Execução dos roteiros: (i) a vista executa as batidas e espera a pose acabar observando o humor — dois donos do
estado; (ii) **o humor guarda a fila de batidas** e `animacaoTerminou` avança — escolhido: uma máquina de estados, um
evento do Claude interrompe o roteiro naturalmente, tudo testável no núcleo.

### Decisões
- Do operador (brief): acessório por várias horas, em todas as animações; trocar com animação; olhar e mover para o
  lado; lâmpada e coração; diretor que escolhe a próxima surpresa; arte que faltar vira prompt.
- Fases: **este PR** = núcleo inteiro, composição no app, recursos do kit, bíblia e pedidos de arte; **fase 2** =
  integrar a arte nova que o operador devolver (acessórios em perfil/costas, acessórios novos, notas musicais).

## Restrições globais
- Textos de interface em PT-BR; identificadores em português sem acento.
- Nada exige Xcode: `swift build`, `swift test`, scripts de shell.
- CPU com a ilha recolhida em repouso < 2 % (F18 mediu 0,9 %).
- Quadro de referência do kit: 1024², apoio y = 820 (80,08 % da altura), origem no canto superior esquerdo.
- Não mexer em `Sources/InariNucleo/PerguntasDoKit.swift`, `VigiaRecursiva.swift`, `Sources/Inari/ModeloDePerguntas.swift` (área do INA-F36).

## Foco de revisão
1. Evento do Claude, clique ou base nova no meio de um roteiro: interrompe na hora, tira o acessório temporário, volta à base. Teste `eventoInterrompeRoteiroETiraAcessorioDaCena` (Tarefa 4).
2. Troca do dia vencida com ela ocupada: espera o repouso; o look só muda na batida `vestirDoDia`. Testes `trocaPendenteSoMudaNaBatida` (T4) e `trocaPendentePassaNaFrente` (T3).
3. Quadro sem olhos e sem nariz (escondida, costas): âncora nula → acessório some. Teste `semOlhosNemNarizNaoAncora` (T1).
4. Reabrir o app no meio do dia mantém o look; vencido sorteia outro diferente. Testes `gravarECarregarIdaEVolta`, `sorteioNuncaRepeteOLookAtual` (T2).
5. O mesmo roteiro nunca duas vezes seguidas; rara respeita 6 min; épica 40 min. Testes `nuncaRepeteEmSeguida`, `raraRespeitaIntervalo` (T3).

## Decisões assumidas
*Todas assumidas, a confirmar; custo se erradas: trocar constantes ou pesos.*
- Duração do look: 2–5 h sorteada. "Sem nada" também é look do dia.
- Pesos do look: sem nada 2, fone 3, óculos 3, coroa 1 (rara); gorro 3 só entre 22 h e 6 h. Dormindo ela usa gorro sempre.
- A troca do dia espera o repouso; com "Reduzir movimento" troca direto, sem cena.
- Rara ≤ 1 a cada 6 min; épica ≤ 1 a cada 40 min; espera entre roteiros 6–18 s (a da `AgendaDoRepouso`).
- Acessório some com fade de 0,12 s onde a âncora não mede; perfil/costas só sem acessório na cabeça.
- `AgendaDoRepouso` sai: o diretor a substitui (os gestos dela viram roteiros comuns de uma batida).
- Relógio acelerado para a prova: variável de ambiente `INARI_RELOGIO_DA_RAPOSINHA` (fator ≥ 1).

## Mapa de arquivos

| Arquivo | Responsabilidade |
|---|---|
| `Sources/InariNucleo/AncoraDaCabeca.swift` (novo) | medir olhos/nariz num RGBA 128², calcular a âncora contra a referência |
| `Sources/InariNucleo/GuardaRoupa.swift` (novo) | `Acessorio`, `LookDoDia`, sorteio do look, ler/gravar `raposinha.json` |
| `Sources/InariNucleo/Roteiro.swift` (novo) | `Olhar`, `Vista`, `Efeito`, `Batida`, `Raridade`, `Condicao`, `Roteiro`, `CatalogoDeRoteiros` |
| `Sources/InariNucleo/DiretorDaRaposinha.swift` (novo) | espera e escolha do próximo roteiro |
| `Sources/InariNucleo/Reacao.swift` | `Reacao.cena`; humor com fila de batidas, efeito e looks; sai `AgendaDoRepouso` |
| `Sources/InariNucleo/Caminhos.swift` | `Caminhos.raposinha` |
| `Sources/Inari/Raposinha/CorpoVivoView.swift` | camadas de acessório (recortada no apoio) e de efeito, transformadas pela âncora |
| `Sources/Inari/Raposinha/RaposinhaView.swift` | laço do diretor, toca `.cena`, mede a âncora de cada quadro, entrega acessório e efeito |
| `Sources/Inari/ModeloDoApp.swift` | carrega/sorteia/grava o look; propõe a troca quando vence |
| `scripts/importar-modelo-do-kit.sh` (novo) | copia `modelo/` e `acessorios/` do kit reduzidos a 320 px |
| `Sources/Inari/Recursos/raposinha/kit/modelo/`, `kit/acessorios/` (novos) | 15 + 23 PNGs |
| `docs/raposinha/biblia.md`, `docs/raposinha/pedidos-de-arte.md` (novos) | personalidade, regras, catálogo; prompts de arte |

---

### Tarefa 1: âncora da cabeça

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/AncoraDaCabeca.swift`
- Teste: `Tests/InariNucleoTests/AncoraDaCabecaTests.swift`

**Interfaces:**
- Produz:
  ```swift
  public struct MedidaDaCabeca: Equatable, Sendable {
      /// Centros em fração do quadro (0…1, origem em cima à esquerda). Olhos: esq (menor x) e dir; nil se não mediu o par.
      public let olhoEsq: CGPoint?, olhoDir: CGPoint?
      public let nariz: CGPoint?
      public let areaDoOlho: Double   // média das duas manchas, em fração da área do quadro; 0 sem par
  }
  public struct AncoraDaCabeca: Equatable, Sendable {
      public let dx: Double, dy: Double      // translação em fração do quadro (y para baixo)
      public let escala: Double              // 1 = igual à referência
      public let giro: Double                // radianos, sentido horário na imagem (y para baixo)
      public let centro: CGPoint             // ponto médio dos olhos da referência, em fração (pivô de giro e escala)
      public static let neutra: AncoraDaCabeca  // dx 0, dy 0, escala 1, giro 0, centro (0.5, 0.56)
  }
  public enum MedidorDaCabeca {
      public static let lado = 128
      public static func medir(rgba: [UInt8], lado: Int) -> MedidaDaCabeca   // RGBA8 premultiplicado, linha 0 = topo
      public static func medir(_ imagem: CGImage) -> MedidaDaCabeca          // desenha em 128² sRGB e chama a de cima
      public static func ancora(_ m: MedidaDaCabeca, referencia r: MedidaDaCabeca, anterior: AncoraDaCabeca?) -> AncoraDaCabeca?
  }
  ```
- Algoritmo (o que os testes não determinam sozinhos): pixel escuro = alfa ≥ 200 e luminância `(3R+6G+B)/10 < 70`;
  componentes conexas de vizinhança 4. **Par de olhos**: as duas maiores manchas com área ≥ 0,25 % do quadro
  (≥ 41 px em 128²), |Δy| ≤ 0,35·|Δx| e |Δx| entre 15 % e 40 % do lado. **Nariz**: a mancha com área entre 0,06 % e
  0,25 % do quadro mais próxima do ponto 35 % abaixo do meio do par (sem par: a mais próxima de (0,54, 0,62)).
- `ancora`: com par na medida e na referência → escala = dist(olhos)/dist(ref) (aceita 0,8…1,25), giro = ângulo(dir−esq)
  − ângulo da ref (aceita ±25°), dx/dy = meio(olhos) − meio(ref), centro = meio(ref). Sem par mas com nariz (na medida e
  na referência) → dx/dy = nariz − nariz(ref), escala e giro herdados de `anterior` (ou 1 e 0), centro = meio(ref).
  Fora dos limites ou sem nada → nil. **Na referência sem par** → nil.

- [ ] **Passo 1: testes que falham** — imagens sintéticas em 128² (fundo laranja `(247,116,42,255)`, discos escuros `(38,19,9,255)`):
  - `paresDeOlhosMedem`: discos raio 6 em (50,74) e (83,70), nariz raio 2,5 em (69,79) → `olhoEsq ≈ (50/128, 74/128)` (±0,01), `olhoDir ≈ (83/128, 70/128)`, `nariz ≈ (69/128, 79/128)`.
  - `mesmoQuadroDaAncoraNeutra`: `ancora(m, referencia: m, anterior: nil)` → dx 0, dy 0, escala 1, giro 0 (±0,001).
  - `cabecaQueDesceAcompanha`: mesmos discos +14 px em y → `dy ≈ 14/128`, `dx ≈ 0`.
  - `cabecaInclinadaGira`: olhos girados 10° em torno do meio → `giro ≈ 10° em rad` (±1°), escala ≈ 1.
  - `olhoFechadoUsaONariz`: olhos como traços 10×1 px, nariz +6 px em y; `anterior` com escala 1,05 → `dy ≈ 6/128`, `escala == 1.05`.
  - `semOlhosNemNarizNaoAncora`: imagem só laranja → `nil`; imagem transparente → `nil`.
  - `escalaForaDoLimiteRecusa`: olhos afastados 2× → `nil`.
  - `medirCGImageIgualAoBuffer`: desenha o mesmo sintético num `CGImage` 320² e mede ≈ o buffer (±0,01).
- [ ] **Passo 2: ver falhar** — `swift test --filter AncoraDaCabecaTests` → FAIL, `cannot find 'MedidorDaCabeca'`
- [ ] **Passo 3: implementar** `AncoraDaCabeca.swift` com as interfaces acima (CoreGraphics; `CGContext` RGBA premultiplicado, `withUnsafeMutableBytes`).
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros
- [ ] **Passo 5: commit** — `feat: mede a cabeça da raposinha pelos olhos e nariz (INA-F38)`

### Tarefa 2: guarda-roupa e look do dia

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/GuardaRoupa.swift`
- Mudar: `Sources/InariNucleo/Caminhos.swift` (acrescentar `raposinha`)
- Teste: `Tests/InariNucleoTests/GuardaRoupaTests.swift`

**Interfaces:**
- Produz:
  ```swift
  public enum Acessorio: String, Codable, Sendable, CaseIterable {
      case fone, oculos, coroa, gorro
      /// PNG em `kit/acessorios/`: fone-de-ouvido.png, oculos-de-leitura.png, coroa.png, gorro-de-dormir.png
      public var arquivo: String
  }
  public struct LookDoDia: Codable, Equatable, Sendable {
      public let acessorio: Acessorio?   // nil = sem nada
      public let ate: Date
      public init(acessorio: Acessorio?, ate: Date)
      public func vencido(em agora: Date) -> Bool   // agora >= ate
  }
  public enum GuardaRoupa {
      public static let duracaoMinima: TimeInterval = 2 * 3600
      public static let duracaoMaxima: TimeInterval = 5 * 3600
      /// Pesos: nil 2, fone 3, oculos 3, coroa 1; gorro 3 só se a hora (de `calendario`) for >= 22 ou < 6.
      /// Nunca devolve o mesmo acessório de `atual` (nem nil→nil). Duração sorteada entre mín e máx, dividida por `fator`.
      public static func sortear<G: RandomNumberGenerator>(em agora: Date, atual: LookDoDia?, calendario: Calendar,
          fator: Double, usando gerador: inout G) -> LookDoDia
      public static func carregar(_ url: URL) -> LookDoDia?          // nil se faltar ou não decodificar
      public static func gravar(_ look: LookDoDia, em url: URL) throws // JSON (datas ISO-8601) via escreverAtomico
  }
  // Caminhos
  public static var raposinha: URL   // ~/Library/Application Support/Inari/raposinha.json
  ```

- [ ] **Passo 1: testes que falham**
  - `sorteioNuncaRepeteOLookAtual` (200 sementes do `GeradorFixo` de `ReacaoTests.swift`): `atual` com `.fone` → nunca `.fone`; `atual` com nil → nunca nil.
  - `gorroSoDeNoite`: às 14 h, 300 sorteios → nenhum `.gorro`; às 23 h, 300 sorteios → ao menos um `.gorro`.
  - `duracaoEntreDuasECincoHoras`: `ate − agora` em `[7200, 18000]`; com `fator: 10` em `[720, 1800]`.
  - `vencidoNaHora`: `vencido(em: ate)` true; um segundo antes false.
  - `gravarECarregarIdaEVolta`: grava num diretório temporário e lê igual; arquivo com lixo → `carregar` nil; ausente → nil.
- [ ] **Passo 2: ver falhar** — `swift test --filter GuardaRoupaTests` → FAIL, `cannot find 'GuardaRoupa'`
- [ ] **Passo 3: implementar** (calendário injetado para o teste; `JSONEncoder.dateEncodingStrategy = .iso8601`)
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`
- [ ] **Passo 5: commit** — `feat: acessório do dia da raposinha, sorteado e guardado (INA-F38)`

### Tarefa 3: roteiros e diretor

**Risco:** não
**Depende de:** Tarefa 2 (`Acessorio`)
**Arquivos:**
- Criar: `Sources/InariNucleo/Roteiro.swift`, `Sources/InariNucleo/DiretorDaRaposinha.swift`
- Teste: `Tests/InariNucleoTests/DiretorDaRaposinhaTests.swift`

**Interfaces:**
- Consome: `Acessorio` (T2), `Reacao` (existente).
- Produz:
  ```swift
  public enum Olhar: String, Sendable, CaseIterable {
      case cima, cimaDireita = "cima-direita", direita, baixoDireita = "baixo-direita", baixo
      case baixoEsquerda = "baixo-esquerda", esquerda, cimaEsquerda = "cima-esquerda", centro
      public var arquivo: String { "olhar-\(rawValue).png" }   // em kit/modelo/
  }
  public enum Vista: String, Sendable, CaseIterable {
      case frente, tresQuartosEsq = "tres-quartos-esq", perfilEsq = "perfil-esq"
      case tresQuartosDir = "tres-quartos-dir", perfilDir = "perfil-dir", costas
      public var arquivo: String { "vista-\(rawValue).png" }   // em kit/modelo/
      public var mostraAcessorio: Bool   // frente e ¾ true; perfil e costas false
  }
  public enum Efeito: String, Sendable, CaseIterable {
      case lampada, coracao, estrelinhas, confete
      case interrogacao = "ponto-de-interrogacao", exclamacao = "ponto-de-exclamacao"
      case nuvem = "nuvem-de-pensamento", sono = "tres-z-de-sono"
      public var arquivo: String { "\(rawValue).png" }         // em kit/acessorios/
  }
  public enum Batida: Equatable, Sendable {
      case pose(Reacao)                                        // sequência do kit (espera terminar)
      case olhar(Olhar, segundos: TimeInterval)                // troca a imagem pelo olhar e segura
      case vista(Vista, segundos: TimeInterval, passo: Double) // vira e anda `passo` × largura (− esquerda)
      case pausa(TimeInterval)
      case efeito(Efeito)                                      // não bloqueia
      case vestir(Acessorio)                                   // acessório da cena (temporário), não bloqueia
      case tirar                                               // tira o da cena, não bloqueia
      case vestirDoDia                                         // aplica o look pendente, não bloqueia
  }
  public enum Raridade: Sendable { case comum, rara, epica }
  public enum Condicao: Sendable, Hashable {
      case comAcessorio            // look do dia com acessório
      case semAcessorioNaCabeca    // nenhum acessório visível
      case semFone                 // acessório visível ≠ fone
      case deFone                  // acessório visível == fone
      case noite                   // hora >= 22 ou < 6
      case trocaPendente
  }
  public struct Roteiro: Sendable, Equatable {
      public let id: String
      public let batidas: [Batida]
      public let peso: Int
      public let raridade: Raridade
      public let cooldown: TimeInterval
      public let requer: Set<Condicao>
  }
  public enum CatalogoDeRoteiros { public static let todos: [Roteiro] }
  public struct ContextoDoDiretor: Sendable {
      public var agora: Date; public var hora: Int
      public var acessorio: Acessorio?      // visível agora
      public var trocaPendente: Bool
      public init(agora: Date, hora: Int, acessorio: Acessorio?, trocaPendente: Bool)
  }
  public struct DiretorDaRaposinha: Sendable {
      public static let esperaMinima: TimeInterval = 6
      public static let esperaMaxima: TimeInterval = 18
      public static let intervaloDeRara: TimeInterval = 360
      public static let intervaloDeEpica: TimeInterval = 2400
      public init(catalogo: [Roteiro] = CatalogoDeRoteiros.todos, fator: Double = 1)
      public func espera<G: RandomNumberGenerator>(usando: inout G) -> TimeInterval   // [mín, máx] / fator
      public mutating func escolher<G: RandomNumberGenerator>(_ c: ContextoDoDiretor, usando: inout G) -> Roteiro
  }
  ```
- Regras de `escolher`: elegível = todas as `requer` valem; `agora − último uso(id) ≥ cooldown/fator`; id ≠ último
  escolhido; rara só se `agora − última rara ≥ intervaloDeRara/fator`; épica idem com `intervaloDeEpica`. Com
  `trocaPendente` e o roteiro `troca-do-dia` elegível, devolve ele. Senão sorteio ponderado entre os elegíveis. Nenhum
  elegível → `piscadinha`. Registra uso, última rara/épica.
- **Catálogo (texto exato)** — `(id, batidas, peso, raridade, cooldown s, requer)`:
  | id | batidas | peso | rar. | cd | requer |
  |---|---|---|---|---|---|
  | piscadinha | pose(.piscada) | 6 | comum | 0 | — |
  | inclinar | pose(.inclinarCabeca) | 2 | comum | 0 | — |
  | espiadinha | olhar(.esquerda,1.2), olhar(.direita,1.0) | 3 | comum | 60 | — |
  | nuvens | olhar(.cima,1.4) | 2 | comum | 60 | — |
  | de-canto | olhar(.baixoDireita,1.0), olhar(.cimaEsquerda,0.8) | 1 | comum | 120 | — |
  | bocejo | pose(.bocejo) | 1 | comum | 300 | — |
  | coceira | pose(.cocarOrelha) | 1 | comum | 180 | — |
  | farejar | pose(.farejar) | 1 | comum | 180 | — |
  | espiar | pose(.espiar) | 1 | comum | 180 | — |
  | notinha | pose(.lendoNotinha) | 1 | comum | 300 | — |
  | digitar | pose(.digitarSozinha) | 1 | comum | 600 | — |
  | soneca | efeito(.sono), pose(.bocejo) | 3 | comum | 300 | noite |
  | troca-do-dia | olhar(.baixo,0.6), vestirDoDia, pausa(0.5), efeito(.coracao), pose(.piscada) | 1 | comum | 0 | trocaPendente |
  | ideia | olhar(.cimaDireita,0.8), efeito(.lampada), pausa(1.6), pose(.piscada) | 2 | rara | 900 | — |
  | pensando | pose(.pensar) | 1 | rara | 900 | — |
  | curiosa | olhar(.cimaEsquerda,1.0), efeito(.interrogacao), pausa(1.2), pose(.inclinarCabeca) | 2 | rara | 600 | — |
  | ue | efeito(.exclamacao), pose(.surpresa) | 1 | rara | 900 | — |
  | passeio | vista(.tresQuartosDir,1.4,passo 0.15), vista(.tresQuartosEsq,1.4,passo −0.15) | 2 | rara | 600 | — |
  | musica | vestir(.fone), efeito(.estrelinhas), pose(.ouvirMusica), tirar | 2 | rara | 1200 | semFone |
  | musica-de-fone | pose(.ouvirMusica) | 2 | rara | 1200 | deFone |
  | vaidosa | olhar(.baixo,1.0), efeito(.coracao), pose(.piscada) | 2 | rara | 1200 | comAcessorio |
  | voltinha | vista(.tresQuartosEsq,0.5,0), vista(.perfilEsq,0.6,−0.1), vista(.costas,0.9,0), vista(.perfilDir,0.6,0.1), vista(.tresQuartosDir,0.5,0), efeito(.estrelinhas) | 1 | épica | 3600 | semAcessorioNaCabeca |
  | festa | efeito(.confete), pose(.comemoracao) | 1 | épica | 3600 | — |
  | rainha | vestir(.coroa), efeito(.estrelinhas), pose(.piscada), pausa(3), tirar | 1 | épica | 3600 | semAcessorioNaCabeca |

  `comAcessorio` olha o acessório **visível** (`ContextoDoDiretor.acessorio != nil`).

- [ ] **Passo 1: testes que falham**
  - `nuncaRepeteEmSeguida`: 500 escolhas seguidas (agora avança 10 s por escolha, sem acessório, dia) → nenhum id igual ao anterior.
  - `cooldownRespeitado`: em 500 escolhas, duas de `espiadinha` distam ≥ 60 s.
  - `raraRespeitaIntervalo`: em 2 000 escolhas (10 s cada), duas raras distam ≥ 360 s; duas épicas ≥ 2 400 s; e ao menos uma rara aparece.
  - `trocaPendentePassaNaFrente`: contexto com `trocaPendente` → `troca-do-dia` na primeira escolha.
  - `perfilECostasSoSemAcessorio`: com `acessorio: .oculos`, 2 000 escolhas → nunca roteiro com `vista` de `mostraAcessorio == false`.
  - `musicaPoeOFoneSoSemFone`: com `.fone` nunca `musica`; sem acessório nunca `musica-de-fone`.
  - `sonecaSoDeNoite`: `hora: 14` nunca `soneca`.
  - `fatorEncurtaEsperaECooldown`: `fator: 10` → `espera` em `[0.6, 1.8]`.
  - `gestosCabemNaEsperaMinima` (movido de `ReacaoTests`): cada `pose` de roteiro comum dura < `esperaMinima`, salvo `ouvirMusica` e `digitarSozinha` (mesma conta do teste antigo).
- [ ] **Passo 2: ver falhar** — `swift test --filter DiretorDaRaposinhaTests` → FAIL, `cannot find 'DiretorDaRaposinha'`
- [ ] **Passo 3: implementar** `Roteiro.swift` e `DiretorDaRaposinha.swift`.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`
- [ ] **Passo 5: commit** — `feat: diretor escolhe os roteiros da raposinha (INA-F38)`

### Tarefa 4: humor com roteiros, efeitos e looks

**Risco:** sim — diff grande (o PR passa de ~400 linhas)
**Depende de:** Tarefas 2 e 3
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift` (`Reacao.cena`, `HumorDaRaposinha`, remover `AgendaDoRepouso`)
- Mudar: `Tests/InariNucleoTests/ReacaoTests.swift` (remover os testes da `AgendaDoRepouso`; o de duração foi para a T3)
- Teste: `Tests/InariNucleoTests/HumorComRoteiroTests.swift` (novo)

**Interfaces:**
- Consome: `Roteiro`, `Batida`, `Efeito`, `Acessorio`, `LookDoDia`.
- Produz (em `HumorDaRaposinha`):
  ```swift
  // Reacao
  case cena   // batida de olhar/vista/pausa em curso; fontes = [reservaParada]; paradas = repouso
  // HumorDaRaposinha
  public struct ToqueDeEfeito: Hashable, Sendable { public let efeito: Efeito; public let numero: Int }
  public private(set) var cena: Batida?            // .olhar/.vista/.pausa em curso, senão nil
  public private(set) var efeito: ToqueDeEfeito?   // último efeito disparado (número sobe a cada um)
  public private(set) var look: LookDoDia?
  public private(set) var lookPendente: LookDoDia?
  public var emRoteiro: Bool { get }
  public var acessorioVisivel: Acessorio? { get }  // dormindo (base .dormindo) → .gorro; senão o da cena; senão look?.acessorio
  public mutating func roteiro(_ r: Roteiro) -> Bool   // só com atual == .repouso e sem birra; false se ignorou
  public mutating func vestirLook(_ l: LookDoDia)       // aplica já (início do app, Reduzir movimento)
  public mutating func proporLook(_ l: LookDoDia)       // guarda como pendente; aplicado pela batida vestirDoDia
  ```
- Regras: `roteiro` põe a fila e avança. Avançar: batidas que não bloqueiam (`efeito` → `efeito` com número+1;
  `vestir`/`tirar` → acessório da cena; `vestirDoDia` → `look = lookPendente`, pendente nil) correm em sequência
  até uma que bloqueia: `pose(r)` → `atual = r`; `olhar/vista/pausa` → `cena = batida`, `atual = .cena`; ambas sobem
  `repeticao`. Fila vazia → fim do roteiro: tira o acessório da cena, `cena = nil`, `voltarAoRepouso()`.
  `animacaoTerminou()` em roteiro avança; fora dele, como hoje. **Interrupção:** `tocar`, `tocarLembrete`, base nova que
  corta (`recalcularBase` com `cede`), `ilhaAbriu` que toca notinha → largam o roteiro (fila, cena e acessório da
  cena). Em roteiro, `cede` e `ilhaAbriu` tratam `atual` como gesto do repouso. `gesto(_:)` sai junto com a agenda.

- [ ] **Passo 1: testes que falham** (`HumorComRoteiroTests`)
  - `roteiroTocaAsBatidasEmOrdem`: roteiro `ideia` → `atual == .cena` com `cena == .olhar(.cimaDireita, 0.8)`; `animacaoTerminou` → `efeito?.efeito == .lampada` e `cena == .pausa(1.6)`; de novo → `atual == .piscada`; de novo → `atual == .repouso`, `emRoteiro == false`.
  - `roteiroSoComecaEmRepouso`: com pendência (`ouvindo`) → `roteiro(...) == false` e nada muda.
  - `eventoInterrompeRoteiroETiraAcessorioDaCena`: `musica` até a pose `ouvirMusica` (`acessorioVisivel == .fone`); `sinal(.pedidoEnviado)` → `atual == .digitando`, `acessorioVisivel == look?.acessorio`, `emRoteiro == false`.
  - `cliqueInterrompeRoteiro`: no meio de `passeio`, `clique` → gesto de carinho, `cena == nil`.
  - `trocaPendenteSoMudaNaBatida`: `vestirLook(óculos)`, `proporLook(coroa)` → `acessorioVisivel == .oculos`; roteiro `troca-do-dia` até a pausa → `.coroa`, `lookPendente == nil`.
  - `dormindoUsaGorro`: com `look` óculos, 600 s parada (`tempoPassou`) → `acessorioVisivel == .gorro`; acordar (`sinal`) → `.oculos`.
  - `efeitoSobeONumero`: dois roteiros com efeito → `efeito?.numero` sobe 1 a cada efeito.
- [ ] **Passo 2: ver falhar** — `swift test --filter HumorComRoteiroTests` → FAIL (`roteiro` não existe)
- [ ] **Passo 3: implementar** em `Reacao.swift`; remover `AgendaDoRepouso` e os testes dela em `ReacaoTests.swift`.
- [ ] **Passo 4: ver passar** — `swift test --filter "HumorComRoteiroTests|ReacaoTests|TocadorDeReacaoTests"` + `swift build` (o build do app falha até a T6 se a `RaposinhaView` ainda chamar `AgendaDoRepouso`/`gesto`: nesta tarefa, troque o laço `agendarGestos` por um que só dorme, marcado `// T6`)
- [ ] **Passo 5: commit** — `feat: humor da raposinha toca roteiros, efeitos e o look do dia (INA-F38)`

### Tarefa 5: recursos do kit (olhares, vistas, acessórios)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `scripts/importar-modelo-do-kit.sh`
- Criar: `Sources/Inari/Recursos/raposinha/kit/modelo/*.png` (15), `Sources/Inari/Recursos/raposinha/kit/acessorios/*.png` (23)

- [ ] **Passo 1:** script `importar-modelo-do-kit.sh <pasta-inari-do-kit>` no estilo do `importar-sequencias-do-kit.sh` (`set -euo pipefail`, confere tudo antes de apagar): recria `kit/modelo/` com `modelo/olhar-*.png` e `modelo/vista-*.png`, e `kit/acessorios/` com `acessorios/*.png`, cada um por `sips -Z 320`.
- [ ] **Passo 2: rodar** — `scripts/importar-modelo-do-kit.sh /private/tmp/claude-501/s/101716411699/scratchpad/kit/inari` → `ls kit/modelo | wc -l` = 15, `ls kit/acessorios | wc -l` = 23; `sips -g pixelWidth` de um = 320.
- [ ] **Passo 3: commit** — `feat: olhares, vistas e acessórios do kit nos recursos (INA-F38)`

### Tarefa 6: composição no app e laço do diretor

**Risco:** sim — diff grande; mexe no desenho e no relógio da raposinha
**Depende de:** Tarefas 1, 4, 5
**Arquivos:**
- Mudar: `Sources/Inari/Raposinha/CorpoVivoView.swift`, `Sources/Inari/Raposinha/RaposinhaView.swift`, `Sources/Inari/ModeloDoApp.swift`

**Interfaces:**
- Consome: `MedidorDaCabeca`, `AncoraDaCabeca` (T1); `GuardaRoupa`, `Caminhos.raposinha` (T2); `DiretorDaRaposinha`, `ContextoDoDiretor`, `Olhar/Vista/Efeito.arquivo` (T3); `humor.roteiro`, `cena`, `efeito`, `acessorioVisivel`, `look`, `vestirLook`, `proporLook` (T4); PNGs da T5.
- `CorpoVivoView(quadro:ancora:acessorio:efeito:reduzirMovimento:transicao:)` com `ancora: AncoraDaCabeca?`, `acessorio: CGImage?`, `efeito: (imagem: CGImage, tipo: Efeito, numero: Int)?`.

- [ ] **Passo 1: camadas** em `VistaDoCorpo`, filhas de `respiracao` acima de `imagem`: `recorteDoAcessorio` (`masksToBounds`, cobre do topo até o apoio: altura `820/1024` do lado, presa em cima) › `acessorio`; e `efeito`. Acessório e efeito ocupam o quadro inteiro (mesmo tamanho da imagem) e recebem a transformação da âncora: `anchorPoint` = `(centro.x, 1 − centro.y)`, transform = translação `(dx·L, −dy·L)` · giro `−giro` · escala `escala` (a camada tem y para cima). Âncora nil → opacidade 0 em 0,12 s; volta → 1.
- [ ] **Passo 2: trocas e efeitos (Core Animation, sem relógio do app)**: acessório novo entra com "puf" (escala 0,6 → 1 com `CASpringAnimation`, opacidade 0 → 1); acessório que sai encolhe a 0,6 e some em 0,2 s. Efeito novo (`numero` mudou): `CAAnimationGroup` de 2,2 s — pop de escala 0,5 → 1 (mola), segura, sobe 4 % do lado e some nos últimos 0,5 s; `coracao` sobe 10 %; `lampada` pisca a opacidade `[0, 1, 0.4, 1]` no primeiro 0,5 s ("acende"); `estrelinhas` pisca `[1, 0.5, 1]`. Pivô do pop: centro da caixa alfa do efeito (do manifesto, em fração: lâmpada (0,85, 0,30), coração (0,85, 0,41), estrelinhas (0,49, 0,47), confete (0,49, 0,38), interrogação (0,90, 0,36), exclamação (0,90, 0,36), nuvem (0,84, 0,35), sono (0,85, 0,33)). Reduzir movimento: sem efeitos, acessório parado sem transição.
- [ ] **Passo 3: RaposinhaView** — (a) troca `agendarGestos` por `dirigir()`: `DiretorDaRaposinha(fator:)` com `fator` de `INARI_RELOGIO_DA_RAPOSINHA` (Double ≥ 1, padrão 1); laço `espera` → se `!reduzirMovimento && humor.reacao == .repouso`, `escolher` com `ContextoDoDiretor(agora: Date(), hora: Calendar.current.component(.hour, from:), acessorio: humor.acessorioVisivel, trocaPendente: humor.lookPendente != nil)` e `humor.roteiro(_:)`. (b) `.cena`: `.olhar(o, s)` mostra `kit/modelo/<o.arquivo>` com dissolve, segura `s`, chama `animacaoTerminou`; `.vista(v, s, passo)` mostra `kit/modelo/<v.arquivo>`, anda `passo × lado` com `.spring(response: 0.45, dampingFraction: 0.75)`, segura `s`, termina; `.pausa(s)` segura o quadro atual. O deslocamento só volta ao centro (com a mesma mola) quando a reação seguinte não é `.cena` de vista. (c) âncora: a referência é `MedidorDaCabeca.medir` de `kit/modelo/olhar-centro.png` (uma vez); cada quadro mostrado é medido e vira `ancora(_, referencia:, anterior: última)`; quadro de vista com `mostraAcessorio == false` → âncora nil. (d) acessório: `CGImage` de `kit/acessorios/<humor.acessorioVisivel.arquivo>` (cache por nome); efeito: de `humor.efeito`.
- [ ] **Passo 4: ModeloDoApp** — no início: `GuardaRoupa.carregar(Caminhos.raposinha)`; se nil ou vencido, `sortear(…, atual: carregado, calendario: .current, fator:)` e grava; `humor.vestirLook`. No `relogioDoSono` (a cada 15 s): se `humor.look` venceu e não há pendente → sorteia; com `NSWorkspace.shared.accessibilityDisplayShouldReduceMotion` `vestirLook`, senão `proporLook`. Grava `raposinha.json` sempre que `humor.look` mudar (`didSet` de `humor`), erro de gravação ignorado com `try?`.
- [ ] **Passo 5: verificar** — `swift build` + `swift test --filter "AncoraDaCabecaTests|GuardaRoupaTests|DiretorDaRaposinhaTests|HumorComRoteiroTests|ReacaoTests|TocadorDeReacaoTests"` → PASS
- [ ] **Passo 6: commit** — `feat: raposinha veste o acessório do dia e faz roteiros na ilha (INA-F38)`

### Tarefa 7: bíblia e pedidos de arte

**Risco:** não
**Depende de:** Tarefa 3 (catálogo)
**Arquivos:**
- Criar: `docs/raposinha/biblia.md`, `docs/raposinha/pedidos-de-arte.md`

- [ ] **Passo 1:** bíblia: personalidade, regras de vida, acessório do dia, olhar/mover, efeitos, catálogo de roteiros (o da T3), como acrescentar roteiro e acessório, referências de mecânica.
- [ ] **Passo 2:** pedidos de arte: bloco de estilo comum + um prompt por peça, nome de arquivo e onde importar.
- [ ] **Passo 3: commit** — `docs: bíblia da raposinha e pedidos de arte (INA-F38)`

## Ondas
- Onda 1: Tarefas 1, 2, 5, 7 (a 7 escrita pela sessão que coordena, com o catálogo deste plano)
- Onda 2: Tarefa 3
- Onda 3: Tarefa 4
- Onda 4: Tarefa 6

## Prova (gate do item)
`swift test` + `swift build` + `scripts/montar-app.sh`; app montado com `INARI_RELOGIO_DA_RAPOSINHA=20`, gravação só da
região da ilha mostrando acessório do dia em várias animações, olhar, passeio, ideia (lâmpada) e troca do dia
(coração); CPU em repouso pelo `top` com a ilha recolhida; `scripts/voltar-para-develop.sh` ao fim.

## Andamento

- Tarefa 5: feita (onda 1, commit 12c7590, `ls kit/modelo | wc -l` → 15, `ls kit/acessorios | wc -l` → 23)
- Tarefa 1: feita (onda 1, commit a1c3b20, `swift test --filter AncoraDaCabecaTests` → 8/8)
- Tarefa 2: feita (onda 1, commit 25d6861, `swift test --filter GuardaRoupaTests` → 7/7)
- Tarefa 7: feita (onda 1, commit 1253c8a, docs; caminho enviado à orquestradora)
- Decisão: as executoras da onda 1 pararam com o app fechado antes do relato; conferi os arquivos contra o plano e rodei os testes eu mesma — custo se errado: vermelho não visto antes do verde nessas duas tarefas.
- Tarefa 3: feita (onda 2, commit 3d12b2b, `swift test --filter DiretorDaRaposinhaTests` → 10/10; vermelho visto: `cannot find 'DiretorDaRaposinha'`)
- Tarefa 4: feita (onda 3, commit d6cac11, `swift test --filter "HumorComRoteiroTests|ReacaoTests|TocadorDeReacaoTests|DiretorDaRaposinhaTests"` → 87/87; vermelho visto: `no member 'efeito'`)
- Decisão: revisão por agente da T4 junta com a da branch inteira no fim (o risco dela é o tamanho do PR, não a tarefa: ~150 linhas) — custo se errado: achado da T4 só aparece depois da T6.
- Decisão: `vestirDoDia` sem look pendente não mexe no look (executora) — evita apagar o look por engano.
- Decisão: saem `Reacao.gestosDeRepouso` e `atividadesDoDiaADia` (só a agenda os usava); `cede` e `ilhaAbriu` usam `emRoteiro`.
- Tarefa 6: feita (onda 4, commit 93f1c40, `swift build` → ok; 102 testes afetados passando)
- Decisão: look gravado ao vir do relógio de 15 s e no `parar()` (`@Observable` não aceita `didSet`) — custo se errado: kill do app perde uma troca de menos de 15 s.
- Decisão: `dirigir()` reinicia quando "Reduzir movimento" muda; cooldowns zeram junto.
- Revisão da branch (orquestracao:revisor): corrigir antes. Importantes corrigidos numa rodada: nariz pegava boca/olho fechado e o acessório saltava 0,10–0,17 (salto máximo do nariz 0,03 contra a âncora anterior; escala mínima do par de olhos 0,75); efeito não zerava ao interromper o roteiro; acessório visível durante `trocarChapeu`; com "Reduzir movimento" o look pendente nunca entrava (`vestirPendente`); `layout()` não reaplicava a âncora; âncora segura por até 2 quadros sem medida. `swift test` → 637 passando; vermelho visto só nos testes da âncora.
- Menor (adiado): a mola do puf anima `transform` inteiro e segura a posição antiga da cabeça por até 1 s.
- Decisão: o teste de arte real só checa os quadros sem par de olhos contra a âncora anterior (espiando e alongando descem a cabeça de verdade, dy até 0,20) — custo se errado: salto em quadro com olhos passa sem teste.
- Prova no app real (19:01–19:05, `INARI_RELOGIO_DA_RAPOSINHA=20`): gravação da ilha (30 s úteis; outra sessão trocou o build no meio) mostra os óculos do dia acompanhando a cabeça em olhar esq/dir/cima, surpresa ("ué") e pose de digitar, sem salto. CPU com a ilha recolhida, `top` 15 × 2 s: 0,1 % em repouso, pico de 5–8 % por ~10 s, média 1,8 %. Não visto na gravação: passeio, lâmpada e troca do dia (cobertos pelos testes do diretor e do humor).
