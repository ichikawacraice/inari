# Aba Perguntas (INA-F36) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief aprovado na INA-Q55 (`~/.claude/ichikawa/briefs/inari/2026-12-04-INA-F36.md`) já fixa fonte, gravação, interface e critério de pronto; as lacunas estão em "Decisões assumidas".

**Objetivo:** o Inari lista e responde as perguntas do kit `orquestracao` (`~/.claude/ichikawa/perguntas/<projeto>/Q<n>.json`) numa aba nova "Perguntas", com um aviso único "N perguntas pendentes" na pílula por 5 s.
**Arquitetura:** núcleo puro em `InariNucleo/PerguntasDoKit.swift` (leitura tolerante, sigla, agrupamento, gravação atômica que preserva campos, regra do aviso); vigia recursiva por FSEvents em `InariNucleo/VigiaRecursiva.swift`; o app ganha `ModeloDePerguntas` (estado observável) e `PerguntasView` (aba). O Inari só lê e responde: não cria, não numera, não entrega a resposta à sessão.
**Stack:** Swift 6, SwiftPM, macOS 15, SwiftUI, swift-testing, CoreServices (FSEvents).
**Branch:** `f36-aba-perguntas` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build` (do CLAUDE.md)

## Restrições globais

- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada exige Xcode; sem dependência nova.
- Raiz do kit: `ICHIKAWA_HOME` se definido e não vazio; senão `~/.claude/ichikawa`. Perguntas em `<raiz>/perguntas/<projeto>/Q<n>.json`.
- Ignorar: subpasta `arquivo/`, arquivos `*.tmp`, nomes que não casam `^Q\d+\.json$`, pasta de projeto que não casa `^[\w.-]+$` ou começa por `.`, arquivo acima de 256 KiB.
- Nunca criar a pasta `perguntas/` nem a raiz do kit (o Inari não é dono dela).
- Gravação = a do kit (`estado.mjs` `gravarJson`/`atualizar`): temp `<arquivo>.<pid>.tmp` + `rename`, `JSON.stringify(v, null, 2)` + `\n`, campos e ordem preservados, `atualizadoEm` sempre renovado, datas em ISO com milissegundos e `Z` (`2026-12-04T20:25:13.188Z`).
- Texto padrão de aceitar: `Sim, siga a recomendação.`

## Foco de revisão

- Pergunta respondida pela página/CLI entre a leitura e o clique → o Inari relê, vê que não está `aberta`, não grava, e o cartão some na releitura (Tarefa 1, `naoGravaSeJaRespondida`).
- Arquivo com campo desconhecido e chaves fora da ordem habitual → depois de responder, o campo segue lá e a ordem é a mesma (Tarefa 1, `responderPreservaCampos`).
- Arquivo quebrado ou com campo faltando no meio de vários bons → a lista traz os bons; campo faltando vira texto vazio; só JSON inválido/sem `id` some (Tarefa 1, `leTolerante`).
- Duas perguntas novas chegando com o aviso já na tela → um só aviso, o N troca, o prazo recomeça (Tarefa 2, `visivelTrocaON`).
- Pasta do kit ausente → aba vazia, nada é criado (Tarefa 1, `raizInexistente`; Tarefa 3, `pastaAusente`).

## Decisões assumidas

- *assumida, a confirmar* — **Sigla igual à do kit**, não "nome da pasta" como diz o brief: `siglas.json` (objeto `{projeto: "SIG"}`, só vale `^[A-Z0-9]{3}$`) e, sem ela, as 3 primeiras letras/dígitos do nome em maiúsculas, completadas com `X` (`Izanagi` → `IZA`, `inari` → `INA`). É a regra de `estado.mjs` `sigla()`; o `siglas.json` hoje nem existe, então "nome da pasta" mostraria `inari-Q24` em vez de `INA-Q24`. Custo se errado: trocar uma função.
- *assumida, a confirmar* — **O aviso mora na pílula fechada**: por 5 s o título da pílula vira "N perguntas pendentes" (ou "1 pergunta pendente") e tocar na pílula nesse intervalo abre a aba Perguntas. Não é notificação do sistema (o Inari não usa nenhuma hoje). As perguntas não entram no `avisosNaTela` (não acendem o ponto laranja nem abrem a ilha sozinhas): o brief pede aviso que some.
- *assumida, a confirmar* (do brief) — mostrar o aviso uma vez ao abrir o app se houver abertas.
- *assumida, a confirmar* — com o aviso visível, subir recomeça os 5 s; descer troca o N sem renovar; 0 esconde.
- *assumida, a confirmar* — vigia recursiva por FSEvents sobre a **raiz do kit**, filtrando caminhos com `/perguntas/`, mais releitura de segurança a cada 60 s (cobre o kit instalado depois do Inari). Não reaproveita `VigiaDePasta`: ela é de um nível só e cria a pasta.
- *assumida, a confirmar* (pela orquestradora, 04/12) — **sem a pasta `perguntas/`, a aba Perguntas e o aviso não aparecem**; quando a pasta passa a existir, a aba aparece sem reiniciar o app (vigia na raiz do kit, ou a releitura de 60 s quando nem a raiz existia). O Inari funciona inteiro sem o ichikawa-plugins.
- *assumida, a confirmar* — `estado` desconhecido ou faltando deixa o arquivo fora da lista (contrato v1 do kit). O arquivo regravado mantém as permissões do original.

## Mapa de arquivos

- Criar `Sources/InariNucleo/PerguntasDoKit.swift` — `PerguntaDoKit`, `PastaDePerguntas` (ler, responder, dispensar), `siglaDoProjeto`, `agruparPorSigla`, `RegraDoAvisoDePerguntas`, `textoDoAvisoDePerguntas`.
- Criar `Sources/InariNucleo/VigiaRecursiva.swift` — FSEventStream recursivo com filtro de caminho.
- Criar `Tests/InariNucleoTests/PerguntasDoKitTests.swift`, `Tests/InariNucleoTests/VigiaRecursivaTests.swift`.
- Criar `Sources/Inari/ModeloDePerguntas.swift`, `Sources/Inari/Telas/PerguntasView.swift`.
- Mudar `Sources/Inari/Ilha/EstadoDaIlha.swift`, `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Ilha/JanelaDaIlha.swift`.
- Doc: seção "Perguntas do kit" no doc de `docs/` que já descreve a caixa por arquivo (procure "caixa" em `docs/`; se não houver, `README.md`).

### Tarefa 1: núcleo das perguntas (leitura, sigla, agrupamento, gravação)

**Risco:** não (grava arquivo de outro programa, mas com releitura e preservação testadas; diff < 400)
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/PerguntasDoKit.swift`
- Teste: `Tests/InariNucleoTests/PerguntasDoKitTests.swift`

**Interfaces — produz:**
```swift
public enum EstadoDaPergunta: String, Sendable { case aberta, respondida, descartada }
public struct PerguntaDoKit: Sendable, Equatable, Identifiable {
    public var id: String { "\(projeto)/\(numero)" }
    public let projeto: String        // nome da pasta
    public let numero: String         // campo `id` do arquivo ("Q24")
    public let sigla: String          // "INA"
    public var rotulo: String { "\(sigla)-\(numero)" }
    public let titulo: String         // faltando ou não-texto → ""
    public let caso: String           // idem
    public let seNaoDecidir: String?
    public let recomendacao: String?
    public let item: String?
    public let sessao: String?
    public let estado: EstadoDaPergunta
    public let criadoEm: Date?
    public let arquivo: URL
}
public func raizDoKit(ambiente: [String: String] = ProcessInfo.processInfo.environment) -> URL
public func siglaDoProjeto(_ projeto: String, configuradas: [String: String]) -> String
public enum ResultadoDaGravacao: Sendable, Equatable { case gravada, jaNaoEstaAberta, sumiu }
public struct PastaDePerguntas: Sendable {
    public let raiz: URL
    public var perguntas: URL { get }          // raiz/perguntas
    public init(raiz: URL)
    public func ler() -> [PerguntaDoKit]       // todas as válidas, qualquer estado
    public func abertas() -> [PerguntaDoKit]
    public func responder(_ p: PerguntaDoKit, com resposta: String, agora: Date) throws -> ResultadoDaGravacao
    public func dispensar(_ p: PerguntaDoKit, agora: Date) throws -> ResultadoDaGravacao
}
public struct GrupoDePerguntas: Sendable, Equatable { public let sigla: String; public let perguntas: [PerguntaDoKit] }
public func agruparPorSigla(_ abertas: [PerguntaDoKit]) -> [GrupoDePerguntas]
public let respostaPadraoDoKit = "Sim, siga a recomendação."
public func dataISOdoKit(_ d: Date) -> String   // "2026-12-04T20:25:13.188Z"
```

- [x] **Passo 1: testes que falham** (`@Suite struct PerguntasDoKitTests`, raiz em pasta temporária como `CaixaDeCartoesTests`):
  - `leTolerante`: em `perguntas/inari/` grava `Q1.json` completo + `"extra": {"a": [1]}`, `Q2.json` sem `caso` e com `titulo: 5`, `Q3.json` = `{`, `Q4.json.123.tmp`, `arquivo/Q9.json`, `notas.txt`, `Q5.json` com `estado: "outro"`; `ler()` devolve exatamente Q1 e Q2 (Q2 com `caso == ""` e `titulo == ""`), `Q1.rotulo == "INA-Q1"`.
  - `siglaComoOKit`: sem configuradas: `inari`→`INA`, `Izanagi`→`IZA`, `ab`→`ABX`, `site-editor-wake`→`SIT`; com `["inari": "INF", "x": "zz"]`: `inari`→`INF`, `x`→`XXX` (`"zz"` é inválida). E `PastaDePerguntas` lê `<raiz>/siglas.json`: com `{"inari":"INF"}` gravado, `Q1.rotulo == "INF-Q1"`.
  - `raizInexistente`: `PastaDePerguntas(raiz: <tmp>/nao-existe).ler() == []` e `<tmp>/nao-existe` continua sem existir.
  - `agrupaEOrdena`: abertas de `inari` (criadoEm 10:00 e 09:00) e `Izanagi` (08:00) → grupos `[IZA, INA]` (pela mais antiga de cada grupo); dentro do grupo, mais antiga primeiro; sem `criadoEm` por último, desempate numérico (`Q2` antes de `Q10`). Respondidas e descartadas não entram em `abertas()`.
  - `responderPreservaCampos`: arquivo com chaves na ordem `id, extra, titulo, estado, resposta, criadoEm, atualizadoEm, lida` → `responder(p, com: "Faça B", agora: <2026-12-04T20:25:13.188Z>)` == `.gravada`; o arquivo relido por `JSONOrdenado.ler` tem `estado:"respondida"`, `resposta:"Faça B"`, `respondidaEm` e `atualizadoEm` = `"2026-12-04T20:25:13.188Z"`, `lida:false`, `extra` igual; as chaves originais na mesma ordem e `respondidaEm` no fim; o texto termina em `"\n}\n"` e usa recuo de 2 espaços; nenhum `*.tmp` sobra na pasta.
  - `naoGravaSeJaRespondida`: lê a pergunta aberta, depois reescreve o arquivo com `estado:"respondida"` → `responder` == `.jaNaoEstaAberta` e os bytes ficam iguais; arquivo apagado → `.sumiu`.
  - `dispensar`: grava `estado:"descartada"` e `atualizadoEm`, sem tocar em `resposta` nem `lida`.
- [x] **Passo 2: ver falhar** — `swift test --filter PerguntasDoKitTests` → FAIL (não compila).
- [x] **Passo 3: implementar** em `Sources/InariNucleo/PerguntasDoKit.swift`. Leitura com `JSONOrdenado.ler`, campo a campo; gravação: reler, conferir `estado` `aberta` ou faltando, `definir` cada campo, `texto(recuo: .espacos(2)) + "\n"`, temp `"\(arquivo.path).\(getpid()).tmp"`, copiar `posixPermissions` do original, `rename`. Datas: `ISO8601DateFormatter` `[.withInternetDateTime, .withFractionalSeconds]` em UTC; ao ler `criadoEm`, aceitar com e sem milissegundos.
- [x] **Passo 4: ver passar** — `swift test --filter PerguntasDoKitTests` + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: núcleo que lê e responde as perguntas do kit (INA-F36)`

### Tarefa 2: regra do aviso "N perguntas pendentes"

**Risco:** não
**Depende de:** Tarefa 1 (mesmo arquivo)
**Arquivos:**
- Mudar: `Sources/InariNucleo/PerguntasDoKit.swift` (acrescentar ao fim)
- Teste: `Tests/InariNucleoTests/PerguntasDoKitTests.swift` (nova `@Suite struct AvisoDePerguntasTests`)

**Interfaces — produz:**
```swift
public let duracaoDoAvisoDePerguntas: TimeInterval = 5
public struct AvisoDePerguntas: Sendable, Equatable { public let quantidade: Int; public let ateQuando: Date }
public struct RegraDoAvisoDePerguntas: Sendable {
    public private(set) var aviso: AvisoDePerguntas?
    public init()
    public mutating func contagem(_ n: Int, agora: Date)
    public mutating func tempo(_ agora: Date)   // esconde se agora >= ateQuando
}
public func textoDoAvisoDePerguntas(_ n: Int) -> String
extension PastaDePerguntas { public var existe: Bool { get } }   // `perguntas/` existe e é pasta
```
  Teste extra: `existeSoComAPasta` — raiz temporária sem `perguntas/` → `false`; criada → `true`.
- [x] **Passo 1: testes que falham**:
  - `primeiraLeituraMostra`: `contagem(2, t0)` → `aviso == AvisoDePerguntas(quantidade: 2, ateQuando: t0+5)`; numa regra nova, `contagem(0, t0)` → `nil`.
  - `subirMostraEDescerNao`: `contagem(2,t0)`, `tempo(t0+5)` → `nil`; `contagem(1,t0+6)` → `nil`; `contagem(3,t0+7)` → `(3, t0+12)`.
  - `visivelTrocaON`: `contagem(1,t0)`, `contagem(2,t0+2)` → `(2, t0+7)`; `contagem(1,t0+3)` → `(1, t0+7)`; `contagem(0,t0+4)` → `nil`.
  - `tempoAntesDoPrazoNaoEsconde`: `contagem(1,t0)`, `tempo(t0+4.9)` → visível.
  - `texto`: `textoDoAvisoDePerguntas(1) == "1 pergunta pendente"`, `(4) == "4 perguntas pendentes"`.
- [x] **Passo 2: ver falhar** — `swift test --filter AvisoDePerguntasTests` → FAIL.
- [x] **Passo 3: implementar** (guarda a última contagem; antes da primeira chamada não há base).
- [x] **Passo 4: ver passar** — `swift test --filter AvisoDePerguntasTests` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: regra do aviso de perguntas pendentes (INA-F36)`

### Tarefa 3: vigia recursiva

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/VigiaRecursiva.swift`
- Teste: `Tests/InariNucleoTests/VigiaRecursivaTests.swift`

**Interfaces — produz:**
```swift
public final class VigiaRecursiva: @unchecked Sendable {
    public init(pasta: URL, fila: DispatchQueue, latencia: TimeInterval = 0.3,
                filtro: @escaping @Sendable (String) -> Bool = { _ in true },
                aoMudar: @escaping @Sendable () -> Void)
    @discardableResult public func iniciar() -> Bool   // pasta ausente → false, não cria nada
    public func parar()
}
```
Flags `FileEvents | NoDefer | UseCFTypes`; `aoMudar` uma vez por lote quando algum caminho passa no `filtro`; `FSEventStreamSetDispatchQueue(fila)`.
- [x] **Passo 1: testes que falham** (`@Suite struct VigiaRecursivaTests`; espera por evento com continuação e prazo de 5 s — nunca dormir fixo esperando o evento):
  - `avisaEmSubpasta`: pasta temporária com `perguntas/inari/`; filtro `{ $0.contains("/perguntas/") }`; gravar `perguntas/inari/Q1.json` → `aoMudar` chega.
  - `filtroBarra`: só grava `outra/coisa.json`, depois `perguntas/x/Q1.json`; quando o primeiro `aoMudar` chega, o segundo arquivo já existe (o lote do primeiro não chamou).
  - `pastaAusente`: `iniciar()` em pasta inexistente == `false` e ela segue inexistente.
- [x] **Passo 2: ver falhar** — `swift test --filter VigiaRecursivaTests` → FAIL.
- [x] **Passo 3: implementar** com `import CoreServices`; contexto por `Unmanaged.passUnretained(self)`; `parar()` = `Stop/Invalidate/Release`; `deinit` chama `parar()`.
- [x] **Passo 4: ver passar** — `swift test --filter VigiaRecursivaTests` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: vigia recursiva por FSEvents (INA-F36)`

### Tarefa 4: modelo e aba Perguntas no app

**Risco:** não
**Depende de:** Tarefas 1, 2, 3
**Arquivos:**
- Criar: `Sources/Inari/ModeloDePerguntas.swift`, `Sources/Inari/Telas/PerguntasView.swift`
- Mudar: `Sources/Inari/Ilha/EstadoDaIlha.swift:4`, `Sources/Inari/Ilha/IlhaView.swift` (`topo`, `textoDoEstado`, `blocos`, `direitaDaPilula`), `Sources/Inari/ModeloDoApp.swift` (`perguntas`, `iniciar`/`parar`, `tituloDaPilula`, `larguraDaPilula`), `Sources/Inari/Ilha/JanelaDaIlha.swift` (`alternar`)
- Doc: seção "Perguntas do kit" (ver mapa)

**Interfaces — produz:**
```swift
@MainActor @Observable final class ModeloDePerguntas {
    private(set) var grupos: [GrupoDePerguntas]
    private(set) var disponivel: Bool             // pasta.existe na última releitura
    var abertas: Int { get }                      // sem as recém-respondidas
    private(set) var aviso: AvisoDePerguntas?
    var textoDoAviso: String? { get }
    var erro: String?
    private(set) var desfechos: [String: String]  // PerguntaDoKit.id → "Respondida" | "Dispensada"
    init(pasta: PastaDePerguntas = PastaDePerguntas(raiz: raizDoKit()))
    func iniciar(); func parar()
    func aceitarRecomendacao(_ p: PerguntaDoKit)
    func responder(_ p: PerguntaDoKit, com texto: String)
    func dispensar(_ p: PerguntaDoKit)
}
enum Aba: Hashable { case precisaDeVoce, perguntas, contas, ajustes }
```
- [x] **Passo 1: `ModeloDePerguntas`** — `iniciar()`: `recarregar()`; `VigiaRecursiva(pasta: pasta.raiz, filtro: { $0.contains("/perguntas/") })` → `Task { @MainActor in recarregar() }`; releitura a cada 60 s. `recarregar()`: `agruparPorSigla(pasta.abertas())`, mantendo as recém-decididas por `Caixa.permanencia` (padrão de `recarregarCaixa`, `ModeloDoApp.swift:406`); `regra.contagem(abertas, agora:)`; aviso visível → `Task.sleep` até `ateQuando`, depois `regra.tempo(Date())`. Gravação: trava `aceitaClique(agora:ultimaMudanca:)` com a última mudança da lista; `.gravada` → desfecho; `.jaNaoEstaAberta`/`.sumiu` → `recarregar()` sem erro; `throw` → `erro = "Não consegui gravar a resposta de \(p.rotulo): \(error.localizedDescription)"`.
- [x] **Passo 2: `PerguntasView`** — por grupo, cabeçalho da sigla (11 pt semibold, `Paleta.secundario`); cartão no estilo de `CartaoDaCaixaView`: `rotulo` (13 bold) + título (12, secundário, 2 linhas); `caso`; bloco "Se ninguém decidir" (secundário); bloco "Recomendação" (laranja); "Item \(sigla)-\(item)" quando há item; botões "Aceitar recomendação" (`BotaoCheio`, só com recomendação não vazia), campo "Ou escreva a sua resposta" + "Responder" (`BotaoContorno`, desabilitado vazio, `aoPedirTeclado` como na caixa), "Dispensar" (`BotaoContorno`). Com desfecho, o rótulo no lugar dos botões. Vazio: "Nenhuma pergunta aberta" (13, secundário). `erro` em laranja no topo.
- [x] **Passo 1b: sem kit** — `recarregar()` grava `disponivel = pasta.existe`; indisponível → `grupos = []`, a regra não recebe contagem e o aviso some. Se a vigia não iniciou (raiz ausente), a releitura de 60 s tenta `iniciar()` de novo quando a raiz aparecer. Na ilha: `modelo.perguntas.disponivel == false` esconde o ícone da aba e, se `estado.aba == .perguntas`, volta para `.precisaDeVoce`.
- [x] **Passo 3: ilha** — `Aba.perguntas`; ícone `questionmark.bubble`, rótulo "Perguntas", entre o sino e Contas, com distintivo do número de abertas (10 pt bold) quando > 0; `textoDoEstado`: `"1 aberta"` / `"\(n) abertas"` / `"nenhuma aberta"`; `blocos` desenha `PerguntasView`. `ModeloDoApp`: `let perguntas = ModeloDePerguntas()`, `iniciar()`/`parar()` junto dos outros; `tituloDaPilula` devolve `perguntas.textoDoAviso` quando não nulo (vence o título normal); `larguraDaPilula` usa esse título; `direitaDaPilula` aparece também com aviso. `JanelaDaIlha.alternar()`: fechada e com `modelo.perguntas.aviso != nil` → `abrir(sozinha: false, aba: .perguntas)`.
- [x] **Passo 4: ver passar** — `swift build` + `swift test --filter "PerguntasDoKitTests|AvisoDePerguntasTests|VigiaRecursivaTests|PilulaFechadaTests"` → PASS, 0 erros.
- [x] **Passo 5: doc** — seção "Perguntas do kit": fonte, o que o Inari grava, o que não faz (criar, numerar, entregar), o aviso.
- [x] **Passo 6: commit** — `feat: aba Perguntas lista e responde as perguntas do kit (INA-F36)`

## Ondas

- Onda 1: Tarefas 1, 3
- Onda 2: Tarefa 2
- Onda 3: Tarefa 4

## Prova no app real (pela dona, depois da Tarefa 4)

- Gate: `swift test` + `swift build` + `scripts/montar-app.sh`; abrir o build do worktree.
- `perguntas nova` num projeto de teste → aparece na aba; aviso "1 pergunta pendente" na pílula some em 5 s.
- Aceitar pelo Inari → conferir o JSON (`estado`, `resposta`, `respondidaEm`, `lida:false`, campos preservados). Segunda pergunta → Dispensar → `descartada`.
- Descartar/limpar as perguntas de teste; `scripts/voltar-para-develop.sh`.

## Andamento

- Pré-voo: Tarefa 4 consome 1–3 pelas interfaces; batem.
- Decisão: arquivo que vira inválido ou sem `id` entre leitura e gravação → `.sumiu` — deixou de ser pergunta — custo baixo.
- Decisão (orquestradora, 04/12): sem `perguntas/`, aba e aviso escondidos; acrescentado `PastaDePerguntas.existe` (Tarefa 2) e Passo 1b (Tarefa 4).
- Tarefa 1: feita (onda 1, commit 0f0d261, swift test --filter PerguntasDoKitTests → 12 passed)
- Tarefa 3: feita (onda 1, commit 24354c3, swift test --filter VigiaRecursivaTests → 3 passed)
- Menor (adiado): `filtroBarra` não prova a exclusão quando os dois arquivos caem no mesmo lote.
- Tarefa 2: feita (onda 2, commit 569eb7f, swift test --filter AvisoDePerguntasTests|PerguntasDoKitTests → 18 passed; feita pela dona)
- Tarefa 4: feita (onda 3, commit 1f8579f, swift test → 622 passed, swift build ok)
- Decisão (executor): filtro da vigia também casa `/perguntas` no fim — a criação da pasta dispara a releitura sem esperar 60 s.
- Revisão final (orquestracao:revisor, branch inteira): 0 Crítico, 2 Importantes, ambos corrigidos com teste.
  - Importante 1: o kit grava cartão na caixa a cada `perguntas nova` → mesma pergunta em duas abas e duas respostas possíveis. Corrigido: `cartoesDaCaixaVisiveis` esconde `origem == "kit-orquestracao"` com a aba no ar (teste `CartoesDoKitTests`); `disponivel` já no init e `aoMudarDisponivel` relê a caixa.
  - Importante 2: releitura lia os ~1.260 arquivos na thread principal. Corrigido: leitura em `Task.detached` com geração, cache por caminho + data + tamanho (teste `CacheDePerguntasTests`). `swift test` → 625 passed.
- Menor (adiado): retorno do FSEvents pode usar a vigia já liberada se `parar()` cruzar um retorno em andamento (só ao sair do app).
- Menor (adiado, parcial): `parar()` agora marca `parado` e o laço testa o cancelamento depois do sleep; a gravação enfileirada ainda pode reagendar o fim do aviso.
- Menor (adiado): resposta digitada some sem aviso quando outra fonte respondeu antes (`.jaNaoEstaAberta`).
- Menor (adiado): falha do `rename` perde o `errno` (`CocoaError(.fileWriteUnknown)`).
- Menor (adiado): a regra do aviso conta números, não ids — troca 1-por-1 na mesma leitura não avisa.
- Menor (adiado): siglas calculadas colidem (`wicomm-atelie` e `wicomm-design` → WIC); mostrar o projeto quando colidir.
- Menor (adiado): por 5 s o aviso de perguntas vence o título de um pedido de permissão na pílula; tocar abre Perguntas.
- Menor (adiado): `perguntas.mudouEm` na trava de clique de "Precisa de você"; `erro` sem como dispensar; surrogate isolado faz a pergunta sumir; pastas temporárias dos testes não são apagadas.
- Pendência fora do Inari: o kit deveria parar de gravar o cartão na caixa quando o Inari lê `perguntas/` (os cartões ficam em `entrada/` escondidos).
