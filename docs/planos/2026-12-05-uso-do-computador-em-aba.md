# Uso do computador em aba própria + CPU/memória na barra fechada (INA-F73) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o pedido e o brief fixam o que se constrói (aba própria, opção desligada por padrão); o que ficou em aberto está em "Decisões assumidas".

**Objetivo:** tirar o "Uso do computador" da aba Sessões para uma aba só dele e, com um ajuste (desligado por padrão), mostrar CPU % e memória usada na pílula fechada.
**Arquitetura:** um `ModeloDeUso` novo (app) dono das duas leituras: a do `ps` (`ColetaDeUso`, já existe) só com a aba Uso aberta e à vista, e uma leitura barata do sistema (`LeitorDeCarga`, núcleo, Mach) só com o ajuste ligado e a ilha fechada. A pílula ganha um elemento `uso` como a cota; a geometria da pílula conta a largura dele.
**Stack:** Swift 6, SwiftUI, SwiftPM, Swift Testing.
**Branch:** `f73-uso-computador-aba` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- Textos da interface PT-BR com inglês por `tr("…", "…")`; identificadores em português sem acento.
- `SessoesView.swift` é da INA-F72 em paralelo: ali só sai o trecho de uso (struct `UsoDoComputadorView`, `tipoEmIngles`, a linha `UsoDoComputadorView(modelo:)` do `body` e os três modificadores `coletarUso`). Nada mais muda nesse arquivo.
- Nenhuma coleta roda sem nada que a mostre: `ps` só com a aba Uso aberta; Mach só com o ajuste ligado e a ilha fechada.

## Foco de revisão
- Ajuste ausente no JSON antigo → `usoNaBarra == false` (teste na Tarefa 1).
- Primeira leitura de CPU (sem amostra anterior) não mostra número inventado: `cpu == nil` até a segunda (teste na Tarefa 1).
- Contador de ticks que volta (reinício/estouro) → `nil`, não % negativo nem > 100 (teste na Tarefa 1).
- Pílula com notch e o uso ligado: o texto cabe à direita do notch (teste de geometria na Tarefa 2 e de pixels na Tarefa 3).
- Ilha aberta com o ajuste ligado: a leitura da barra para (Tarefa 3, conferido no código).

## Decisões assumidas
- *Assumida, a confirmar:* a barra lê CPU e memória do sistema pelo Mach (`host_statistics`), não pelo `ps`. Medido: o `ps -A` custa ~0,07 s de CPU por chamada (≈1,4% de um núcleo a cada 5 s); o Mach custa microssegundos. A memória da barra é a "Memória usada" do Monitor de Atividade (app + wired + comprimida), menor que a soma de RSS que a aba mostra no cabeçalho. Custo se errado: trocar a fonte da barra pela `ColetaDeUso`.
- *Assumida:* a barra atualiza a cada 2 s; texto `CPU 12% · 18,3 GB`; o toque abre a aba Uso.
- *Assumida:* a aba Uso fica sempre disponível (não depende do kit), ícone `gauge.with.dots.needle.33percent`, nome curto "Uso"/"Usage", entre Sessões e Música. Palco: número = CPU % da amostra, rótulo "de CPU", linha "memória X de Y".
- *Assumida:* na aba própria o conteúdo vem aberto (sem o botão de recolher); a linha de resumo vira cabeçalho fixo; segue mostrando 8 grupos + "mais N".

### Tarefa 1: leitura barata do sistema e o ajuste

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/CargaDoSistema.swift`
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift`
- Teste: `Tests/InariNucleoTests/CargaDoSistemaTests.swift`, `Tests/InariNucleoTests/AjustesDoInariTests.swift`

**Interfaces:**
- Produz:
  - `public struct TicksDeCPU: Sendable, Equatable { public var usuario, sistema, nice, ocioso: UInt64; public init(...) }`
  - `public func porcentoDeCPU(antes: TicksDeCPU, depois: TicksDeCPU) -> Double?` — `nil` se o total não cresceu ou algum contador voltou; senão `100 * (ocupado delta) / (total delta)`.
  - `public func memoriaUsada(internas: UInt64, purgaveis: UInt64, presas: UInt64, comprimidas: UInt64, tamanhoDaPagina: UInt64) -> Int64` — `(internas - purgaveis (sem passar de 0) + presas + comprimidas) * pagina`.
  - `public struct CargaDoSistema: Sendable, Equatable { public let cpu: Double?; public let memoria: Int64; public let memoriaTotal: Int64 }` (init público).
  - `public final class LeitorDeCarga: @unchecked Sendable { public init(); public func ler() -> CargaDoSistema }` — guarda os ticks anteriores; `host_statistics(HOST_CPU_LOAD_INFO)` e `host_statistics64(HOST_VM_INFO64)`; total = `ProcessInfo.physicalMemory`.
  - `public func textoDaCargaNaBarra(_ c: CargaDoSistema) -> String` — `"CPU \(textoDePorcento(cpu)) · \(textoDeBytes(memoria))"`; sem CPU, `"CPU – · …"`.
  - `AjustesDoInari.usoNaBarra: Bool = false`, na `CodingKeys`, `init(from:)` (`decodeIfPresent ?? p.usoNaBarra`) e `encode`.

- [ ] **Passo 1: testes que falham** — `CargaDoSistemaTests`: `porcentoDeCPU(antes:(10,10,0,80), depois:(40,20,0,140))` == 40 (ocupado 40 de 100); `depois` igual a `antes` → `nil`; `depois.ocioso < antes.ocioso` → `nil`; `memoriaUsada(internas:100, purgaveis:20, presas:30, comprimidas:10, tamanhoDaPagina:4096)` == 120*4096; `purgaveis > internas` não fica negativo; `LeitorDeCarga().ler()`: `cpu == nil`, `memoriaTotal > 0`, `0 < memoria <= memoriaTotal`; segunda leitura logo depois: `cpu` ∈ `0...100` ou `nil`. `AjustesDoInariTests`: `usoNaBarra` começa `false`, `{}` decodifica `false`, ida e volta com `true` preserva.
- [ ] **Passo 2: ver falhar** — `swift test --filter "CargaDoSistemaTests|AjustesDoInariTests"` → não compila (`porcentoDeCPU` não existe).
- [ ] **Passo 3: implementar** em `CargaDoSistema.swift` e o ajuste.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 2: a pílula conta a largura do uso

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/GeometriaDaIlha.swift`
- Teste: `Tests/InariNucleoTests/GeometriaDaIlhaTests.swift`

**Interfaces:**
- Produz: `public enum MedidasDoUsoNaPilula { public static let largura: CGFloat = 116; public static var naFaixa: CGFloat { largura + 10 } }`; parâmetro `comUso: Bool = false` nas duas `larguraFechada` (a de 4 e a com título), depois de `comMusica`. Na base, `comUso` conta como mais um elemento (+40). Na com título: `guard caracteresDoTitulo > 0 || comMusica || comUso`, e `direita` soma `MedidasDoUsoNaPilula.naFaixa` com `comUso`.

- [ ] **Passo 1: teste que falha** — `larguraFechada(comAviso:false, comCota:true, comUso:true, caracteresDoTitulo:0, notch:0)` ≥ `46 + 14 + 66 + 126`; com `notch: 200`: `(largura - 200)/2 - 14 >= MedidasDoUsoNaPilula.largura + 66`; sem `comUso` os valores antigos não mudam (os testes que já existem seguem verdes).
- [ ] **Passo 2: ver falhar** — `swift test --filter GeometriaDaIlhaTests` → não compila.
- [ ] **Passo 3: implementar.**
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.

### Tarefa 3: ModeloDeUso, aba Uso, pílula e ajustes

**Risco:** não
**Depende de:** Tarefas 1 e 2
**Arquivos:**
- Criar: `Sources/Inari/ModeloDeUso.swift`, `Sources/Inari/Telas/UsoDoComputadorView.swift`
- Mudar: `Sources/Inari/ModeloDeSessoes.swift` (sai `uso`, `usoAberto`, `coleta`, `tarefaDeUso`, `visivel`, `intervaloDoUso`, `coletarUso`, `atualizarColetaDeUso`; `TitulosDasSessoes` deixa de ser `private` e o modelo expõe `let titulos`), `Sources/Inari/Telas/SessoesView.swift` (só o trecho de uso — ver Restrições), `Sources/Inari/ModeloDoApp.swift` (`let uso`, `cargaNaBarra`, `larguraDaPilula` com `comUso`, `uso.parar()` no fim), `Sources/Inari/Ilha/EstadoDaIlha.swift` (`case uso`), `Sources/Inari/Ilha/IlhaView.swift` (ícone, palco, bloco, cena `nil`, `aoAbrirUso`, `.onChange` que liga as coletas, `DireitaDaPilula(uso:)`), `Sources/Inari/Ilha/JanelaDaIlha.swift` (`aoAbrirUso` → `abrirEmUso()`), `Sources/Inari/Telas/AjustesView.swift` e `Sources/Inari/Configuracoes/SecaoIlha.swift` (chave "Mostrar CPU e memória com a ilha fechada" / "Show CPU and memory with the island closed").
- Teste: `Tests/InariTests/PilulaFechadaTests.swift`

**Interfaces:**
- Consome: Tarefas 1 e 2.
- Produz:
  - `@MainActor @Observable final class ModeloDeUso { private(set) var amostra: AmostraDeUso?; private(set) var carga: CargaDoSistema?; init(titulos: TitulosDasSessoes); func ajustar(aba: Bool, barra: Bool); func parar() }` — `aba` liga o laço do `ps` (5 s, como hoje); `barra` liga o laço do `LeitorDeCarga` (2 s); desligar cancela a tarefa e, na barra, zera `carga`.
  - `IlhaView`: `.onChange(of: ColetasDoUso(aba: aberta && estado.aba == .uso, barra: !aberta && modelo.ajustes.usoNaBarra), initial: true) { modelo.uso.ajustar(aba: $1.aba, barra: $1.barra) }` (struct `Equatable` privada).
  - `ModeloDoApp.cargaNaBarra: CargaDoSistema?` = `ajustes.usoNaBarra ? uso.carga : nil`.
  - `DireitaDaPilula(… uso: CargaDoSistema? = nil, aoTocarNoUso: () -> Void = {})`: com `uso`, desenha `textoDaCargaNaBarra` em 12 pt semibold, `monospacedDigit`, `Paleta.texto`, largura fixa `MedidasDoUsoNaPilula.largura`, entre o selo de perguntas e a cota; toque abre a aba Uso; `accessibilityLabel` "Uso do computador: …".
  - `UsoDoComputadorView(modelo: ModeloDeUso)`: o conteúdo atual, sem o botão de recolher; cabeçalho com "CPU x · memória a de b".

- [ ] **Passo 1: teste que falha** — `PilulaFechadaTests.usoFicaDentroDaPilula`: `DireitaDaPilula(titulo:nil, avisos:0, cota: 62%, uso: CargaDoSistema(cpu: 12, memoria: 18 GB, memoriaTotal: 36 GB), largura: larguraFechada(comAviso:false, comCota:true, comUso:true, caracteresDoTitulo:0, notch:0), …)` renderizada como no teste existente: o laranja da cota aparece (o uso não empurra a cota para fora).
- [ ] **Passo 2: ver falhar** — `swift test --filter PilulaFechadaTests` → não compila.
- [ ] **Passo 3: implementar** tudo acima.
- [ ] **Passo 4: ver passar** — `swift test --filter "PilulaFechadaTests|UsoDoComputadorTests|PainelDeSessoesTests"` + `swift build`.

## Ondas
Onda 1: Tarefas 1, 2
Onda 2: Tarefa 3

## Andamento
- Tarefa 1: feita (onda 1, commit e88c572, `swift test --filter "CargaDoSistemaTests|AjustesDoInariTests"` → 22 passando)
- Decisão: `LeitorDeCarga` guarda um `mach_host_self()` só — cada chamada soma um direito de porta que ninguém devolve — custo se errado: nenhum.
- Tarefa 2: feita (onda 1, commit 66c9b51, `swift test --filter GeometriaDaIlhaTests` → 13 passando)
- Tarefa 3: feita (onda 2, commit 48c9e18, afetados → 68 passando, `swift build` ok)
- Decisão: texto do uso na pílula em `Paleta.secundario` (informativo, não alerta), não `Paleta.texto` — custo se errado: trocar a cor.
- Decisão: `ModeloDeUso` cria um `LeitorDeCarga` novo a cada vez que a barra liga, para a 1ª CPU não ser a média desde a última ligada — custo se errado: nenhum.
- Gate: `swift test` 1109/1110 (falha de tempo em `SocketTests.semServidorVoltaRapido`, pré-existente; isolada passa 3/3), `scripts/montar-app.sh` ok.
