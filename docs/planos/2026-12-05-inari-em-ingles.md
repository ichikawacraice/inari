# Inari em inglês (INA-F64) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief da orquestradora (05/12/2026) já decide idiomas, padrão pelo macOS, seletor nos Ajustes e escopo; a infraestrutura está no ADR `docs/adr/2026-12-05-idioma-por-catalogo-em-codigo.md`.

**Objetivo:** todo texto do app sai em PT-BR e inglês; o padrão segue o macOS; nos Ajustes, Automático / Português / English vence o sistema e persiste.
**Arquitetura:** catálogo em código `tr("pt", "en")` no `InariNucleo`, idioma em uso num `@Observable` global (as telas se redesenham na troca), preferência nos `AjustesDoInari`.
**Stack:** Swift 6, SwiftPM, SwiftUI, Swift Testing, macOS 15.
**Branch:** `f64-ingles` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` dos arquivos tocados + `swift build`

## Restrições globais
- Nada de Xcode, `.xcstrings` ou `.strings`: só `tr(_:_:)`.
- Identificadores em português sem acento. O inglês é natural e curto (é texto de interface), não tradução palavra a palavra; termos de produto ficam: Claude, Codex, GitHub, Inari, hook.
- **Traduz:** tudo o que aparece na tela (rótulos, botões, títulos, rodapés, `.help`, alertas, mensagens de erro mostradas, textos montados no `InariNucleo` para cartão, pílula, contas, agenda, lembretes) e respostas rápidas que o operador manda ao Claude por um botão.
- **Não traduz:** conteúdo de fora (texto da pergunta, nome de sessão, saída do Claude/Codex), chaves de JSON/UserDefaults/Keychain, caminhos, nomes de arquivo, argumentos de processo, padrões que se comparam com saída de outro programa, `NSLog`/`print` de diagnóstico, `id:` de seção.
- Texto que mora em `static let` ou propriedade guardada vira `var` computada (ou função), senão não muda na troca.
- `Text("literal")` com texto vira `Text(tr("…", "…"))`; idem `Button`, `Toggle`, `Label`, `Picker`, `Section`, `LabeledContent`, `.help`, `.accessibilityLabel`.
- Plural e número: monte no ponto (`n == 1 ? … : …`) dentro de cada língua.
- Não mexer nos arquivos da INA-F60 (Tarefa 6 os faz depois do merge dela): `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/Ilha/EstadoDaIlha.swift`, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/ModeloDeSessoes.swift`, `Sources/Inari/Telas/SessoesView.swift`, `Sources/InariNucleo/ItensDoKit.swift`, `Sources/InariNucleo/PainelDeSessoes.swift`, `Sources/InariNucleo/UsoDoComputador.swift`.
- Testes existentes que conferem texto em português seguem iguais (idioma padrão é português); nenhum teste antigo muda de expectativa.

## Foco de revisão
- Sistema em francês ou alemão → inglês (não português). Teste na Tarefa 1.
- Sistema `["fr-FR", "pt-BR"]` → português (primeira que o app fala). Teste na Tarefa 1.
- Ajustes gravados por versão antiga, sem a chave `idioma` → Automático, sem zerar o resto. Teste na Tarefa 1.
- Texto em `static let` não muda na troca ao vivo: conferido na prova no app (Tarefa 7) e na revisão.
- Resposta rápida em inglês ainda é entendida pelo Claude (é texto livre): sem teste; conferido na leitura.

## Decisões assumidas
- *assumida, a confirmar:* `tr("pt", "en")` em código, sem `.strings` (ADR). Custo se errado: trocar o helper por chaves num terceiro idioma.
- *assumida, a confirmar:* "Automático" lê o idioma do macOS na abertura; mudar o idioma do macOS com o app aberto vale na próxima abertura (como os apps da Apple).
- *assumida, a confirmar:* cartão já na ilha fica no idioma em que chegou.
- *assumida, a confirmar:* README segue em inglês (já é) e perde a nota "a interface é em português"; os nomes de botão passam a ser os ingleses. Sem README.en.md.
- *assumida, a confirmar:* um PR só; se a INA-F60 demorar a mergear, a Tarefa 6 vira um segundo PR.

### Tarefa 1: idioma, preferência e `tr`

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/Idioma.swift`
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift` (campo `idioma`, CodingKeys, init(from:), encode)
- Teste: `Tests/InariNucleoTests/IdiomaTests.swift`

**Interfaces — Produz:**
```swift
public enum Idioma: String, Sendable, CaseIterable {
    case portugues, ingles
    public var locale: Locale            // pt_BR / en_US
    public var codigo: String            // "pt-BR" / "en" (para AppleLanguages)
    public static func doSistema(_ preferidos: [String] = Locale.preferredLanguages) -> Idioma
}
public enum PreferenciaDeIdioma: String, Codable, Sendable, CaseIterable {
    case automatico, portugues, ingles
    public func efetivo(preferidos: [String] = Locale.preferredLanguages) -> Idioma
    public var rotulo: String            // tr("Automático (do sistema)", "Automatic (system)"), "Português", "English" (os dois últimos fixos, no próprio idioma)
}
@Observable public final class IdiomaDoApp: @unchecked Sendable {
    public static let atual: IdiomaDoApp
    public var idioma: Idioma            // começa .portugues; get/set guardados por Mutex (Synchronization), com access/withMutation do registrar
    @TaskLocal public static var forcado: Idioma?
    public static var vigente: Idioma    // forcado ?? atual.idioma
}
public func tr(_ portugues: String, _ ingles: String) -> String
```
- `AjustesDoInari.idioma: PreferenciaDeIdioma = .automatico`.

- [ ] **Passo 1: testes que falham** (`@Suite struct IdiomaTests`):
  - `sistemaEmPortuguesEscolhePortugues`: `Idioma.doSistema(["pt-BR"]) == .portugues`, `(["pt-PT"]) == .portugues`
  - `sistemaEmInglesOuOutroEscolheIngles`: `(["en-US"]) == .ingles`, `(["fr-FR"]) == .ingles`, `([]) == .ingles`
  - `primeiraLinguaConhecidaVence`: `(["fr-FR", "pt-BR"]) == .portugues`, `(["de", "en-GB", "pt-BR"]) == .ingles`
  - `escolhaNosAjustesVenceOSistema`: `PreferenciaDeIdioma.ingles.efetivo(preferidos: ["pt-BR"]) == .ingles`; `.portugues.efetivo(preferidos: ["en-US"]) == .portugues`; `.automatico.efetivo(preferidos: ["en-US"]) == .ingles`
  - `escolhaPersisteNosAjustes`: ajustes com `idioma = .ingles` → `JSONEncoder` → `JSONDecoder` → `.ingles`
  - `ajustesAntigosSemIdiomaFicamAutomatico`: decodificar `{"som": false}` → `idioma == .automatico` e `som == false`
  - `trSegueOIdiomaForcado`: `IdiomaDoApp.$forcado.withValue(.ingles) { tr("Olá", "Hello") } == "Hello"`; com `.portugues` → `"Olá"`
- [ ] **Passo 2: ver falhar** — `swift test --filter IdiomaTests` → erro de compilação (`Idioma` não existe)
- [ ] **Passo 3: implementar** `Idioma.swift` e o campo nos ajustes. `doSistema`: para cada preferido, prefixo antes de `-`/`_`, minúsculo: `pt` → português, `en` → inglês, primeiro que casar; nenhum → inglês.
- [ ] **Passo 4: ver passar** — `swift test --filter "IdiomaTests|AjustesDoInari"` + `swift build` → PASS, 0 erros
- [ ] **Passo 5: commit** — `feat: idioma do app e preferência nos ajustes (INA-F64)`

### Tarefa 2: aplicar o idioma e o seletor nos Ajustes

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/Inari/AppInari.swift`, `Sources/Inari/Configuracoes/SecaoGeral.swift`, `Sources/Inari/Configuracoes/JanelaDeConfiguracoes.swift`, `Sources/Inari/Configuracoes/Catalogo.swift`, `Sources/Inari/Configuracoes/ConfiguracoesView.swift`, `Sources/Inari/Ilha/JanelaDaIlha.swift`, `scripts/Info.plist`

**Interfaces — Consome:** Tarefa 1.
- No `applicationDidFinishLaunching`, antes de `iniciar()`: `IdiomaDoApp.atual.idioma = modelo.ajustes.idioma.efetivo()`.
- `SecaoGeral`: primeira `Section` ganha `Picker(tr("Idioma", "Language"), selection: $modelo.ajustes.idioma)` com `PreferenciaDeIdioma.allCases` e `rotulo`; `.onChange(of: modelo.ajustes.idioma)` → `IdiomaDoApp.atual.idioma = novo.efetivo()` e `UserDefaults.standard.set([idioma.codigo], forKey: "AppleLanguages")` (para `.automatico`: `removeObject(forKey: "AppleLanguages")`). Todo o resto do texto do arquivo em `tr`.
- `Catalogo`/`SecaoDeConfiguracao`: `titulo` passa a ser computado (guardar `() -> String`), para a lista lateral mudar na troca; o `init` aceita `titulo: @autoclosure @escaping () -> String` para os `static let` das outras seções seguirem compilando. Títulos das seções em `tr` (as outras seções trocam o literal na tarefa dona do arquivo).
- Raízes SwiftUI das janelas (configurações e ilha): `.environment(\.locale, IdiomaDoApp.atual.idioma.locale)`; título da janela de configurações em `tr` e atualizado na troca.
- `Info.plist`: `CFBundleDevelopmentRegion` = `pt-BR`, `CFBundleLocalizations` = `[pt-BR, en]`.

- [ ] **Passo 1: implementar** (tela; sem teste de unidade, a regra está testada na Tarefa 1)
- [ ] **Passo 2: ver compilar** — `swift build` → 0 erros
- [ ] **Passo 3: commit** — `feat: escolha de idioma nos Ajustes (INA-F64)`

### Tarefa 3: textos do núcleo — ilha e cartões

**Risco:** não (o tamanho do diff conta no item; revisão no fim, Tarefa 7)
**Depende de:** Tarefa 1
**Arquivos (Mudar):** em `Sources/InariNucleo/`: `ModeloDeCartao`, `TituloDaPilula`, `Interacao`, `RespostasRapidas`, `EnvioDeMensagem`, `CartaoDoApp`, `TrocaSugerida`, `Reacao`, `ResumoDoTurno`, `VigiaDeTravamento`, `Coordenador`, `CaixaDeCartoes`, `Pendencia`, `PedidoDePermissao`, `EventoDeHook`, `RegraDeSempre`, `TecladoDaIlha`, `ModoReuniao`, `TocandoAgora`, `CorpoVivo`, `ProcessoDaMidia`, `ListaDeConversas`, `PerguntasDoKit`, `GitHub`, `ControleDoApp`, `SessaoNova`, `Produto`, `RetomadaPorCota`, `Decisao` (todos `.swift`)
- Teste: `Tests/InariNucleoTests/IdiomaTests.swift` (acrescentar)

- [ ] **Passo 1: teste que falha** — `cartaoSaiEmIngles`: com `IdiomaDoApp.$forcado.withValue(.ingles)`, montar pelo mesmo caminho que `ModeloDeCartaoTests` usa um cartão de pedido de permissão e conferir que um texto da moldura (título ou rótulo do botão principal) é o inglês escolhido; o mesmo em `.portugues` dá o texto de hoje.
- [ ] **Passo 2: ver falhar** — `swift test --filter IdiomaTests` → FAIL (sai em português)
- [ ] **Passo 3: implementar** — cada texto visível em `tr`, seguindo as Restrições globais
- [ ] **Passo 4: ver passar** — `swift test --filter "IdiomaTests|ModeloDeCartao|TituloDaPilula|Interacao|RespostasRapidas|Coordenador|Reacao|ResumoDoTurno|VigiaDeTravamento|CaixaDeCartoes|RegraDeSempre|TrocaSugerida"` + `swift build`
- [ ] **Passo 5: commit** — `feat: textos da ilha e dos cartões em inglês (INA-F64)`

### Tarefa 4: textos do núcleo — contas, cotas, agenda, lembretes

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos (Mudar):** em `Sources/InariNucleo/`: `ApresentacaoDeContas` (o `DateFormatter` usa `IdiomaDoApp.vigente.locale`), `TrocaDeConta`, `AdicionarConta`, `LojaDoCodex` (o `Locale(identifier: "pt_BR")` da linha ~265 passa a `IdiomaDoApp.vigente.locale` se formata texto visível), `LojaDeContas` (idem ~164), `LeitorDoCodex`, `PrevisaoDeCota`, `LeitorDeCotas`, `Cofre`, `CofreComMigracao`, `Assinatura`, `Caminhos`, `PastaDoApp`, `Agenda`, `Lembretes`, `CalendarioDeDatas`, `AncoraDaCabeca`, `Cotas`
- Teste: acrescentar em `Tests/InariNucleoTests/ApresentacaoDeContasTests.swift` um teste `rotuloEmIngles` com `IdiomaDoApp.$forcado.withValue(.ingles)` sobre uma função de apresentação que hoje devolve texto em português.

- [ ] **Passo 1–2:** teste falha (sai em português) — `swift test --filter ApresentacaoDeContasTests`
- [ ] **Passo 3: implementar** como na Tarefa 3
- [ ] **Passo 4: ver passar** — `swift test --filter "ApresentacaoDeContas|TrocaDeConta|AdicionarConta|LojaDoCodex|LojaDeContas|LeitorDoCodex|PrevisaoDeCota|LeitorDeCotas|Cofre|Agenda|Lembretes|CalendarioDeDatas"` + `swift build`
- [ ] **Passo 5: commit** — `feat: textos de contas, agenda e lembretes em inglês (INA-F64)`

### Tarefa 5: textos das telas do app

**Risco:** não
**Depende de:** Tarefa 2 (Catalogo com `titulo` computado)
**Arquivos (Mudar):** `Sources/Inari/Telas/` (todos menos `SessoesView`), `Sources/Inari/Raposinha/*`, `Sources/Inari/Ilha/` (`AbaDaMusica`, `AtalhoGlobal`, `MusicaNaPilula`, `Paleta`, `SombraDaIlha`, `VeuDaReuniao`), `Sources/Inari/Configuracoes/` (`Hooks`, `SecaoContas`, `SecaoIlha`, `SecaoGitHub`, `SecaoLembretes`), `Sources/Inari/Lembretes/*`, `Sources/Inari/` (`ModeloDeContas`, `ModeloDeRetomada`, `ModeloDePerguntas`, `ModeloDaMusica`, `ModeloDaAgenda`, `ModeloDoGitHub`, `CriadorDeSessaoDoClaude`, `ApertadorDoClaude`, `EnviadorDoClaude`, `TravaDoClaude`). O `DateFormatter` de `ContasView` (~linha 82) passa a usar o `locale` do idioma (não pode ser `static let` com locale fixo).
- [ ] **Passo 1: implementar** — todos os textos visíveis em `tr`, inclusive rótulos de uma palavra (`"Geral"`, `"Permitido"`)
- [ ] **Passo 2: conferir** — `grep -nE 'Text\("|Button\("|Toggle\("|Label\("|Section\("|Picker\("|LabeledContent\("|\.help\("' <arquivos>` → nenhum literal de texto sem `tr`
- [ ] **Passo 3: ver compilar e passar** — `swift build` + `swift test --filter InariTests`
- [ ] **Passo 4: commit** — `feat: telas do app em inglês (INA-F64)`

### Tarefa 6: arquivos da INA-F60 (depois do merge dela)

**Risco:** não
**Depende de:** Tarefas 1–5 e o merge da INA-F60 na `develop` (`git fetch origin && git rebase origin/develop`)
**Arquivos (Mudar):** os oito da INA-F60 listados nas Restrições globais (os que existirem na `develop`), e qualquer arquivo de tela novo que a INA-F58 tenha mergeado.
- [ ] **Passo 1: implementar** como Tarefas 3–5
- [ ] **Passo 2: ver passar** — `swift test` + `swift build`
- [ ] **Passo 3: commit** — `feat: sessões e ilha em inglês (INA-F64)`

### Tarefa 7: docs, conferência final e prova

**Risco:** sim — diff grande (bem acima de ~400 linhas): `orquestracao:revisor` sobre o diff inteiro
**Depende de:** Tarefas 1–6
**Arquivos (Mudar):** `README.md` (tira a nota "The app's interface is in Brazilian Portuguese"; diz que segue o idioma do macOS e troca em Settings → General → Language; nomes de botão em inglês), `docs/contratos.md` só se descreve textos de tela.
- [ ] **Passo 1:** varredura `grep -rnE '"([^"\\]|\\.)*[À-ú]' Sources --include='*.swift' | grep -v 'tr('` → só sobra o que as Restrições dizem que não traduz (anotar no PR)
- [ ] **Passo 2:** gate — `swift test` + `swift build` + `scripts/montar-app.sh`
- [ ] **Passo 3:** prova no app (pedir a vez à orquestradora): Automático com o macOS em pt-BR → português; Ajustes → English → ilha, pílula, contas, agenda e Ajustes em inglês na hora; fechar e abrir → segue em inglês; Português → volta. Capturas nos dois idiomas em `side-session-notes/.../INA-F64-prova/`. Depois, `scripts/voltar-para-develop.sh`.
- [ ] **Passo 4: commit** — `docs: README com a troca de idioma (INA-F64)`

## Ondas
- Onda 1: Tarefa 1
- Onda 2: Tarefas 2, 3, 4
- Onda 3: Tarefa 5
- Onda 4: Tarefa 6 (quando a INA-F60 mergear)
- Onda 5: Tarefa 7

## Andamento
- Tarefa 1: feita (feita pela coordenadora, `swift test --filter "IdiomaTests|AjustesDoInari"` → 20 passando)
- Tarefa 2: feita (coordenadora; `swift build` limpo). Decisão: o idioma gravado é aplicado em `AppInari.main()` antes do `ModeloDoApp` nascer (`AplicadorDeIdioma.aplicarGravado`), lendo `inari.ajustes` direto — o `carregarAjustes` do modelo é privado — custo se errado: chave duplicada em dois lugares.
- Tarefas 3, 4, 5: feitas (onda 2; Tarefa 5 dividida em duas executoras; suíte inteira 1019 passando).
- Decisão: rótulos procurados no app do Claude pela Acessibilidade (`CartaoDoApp`, `EnvioDeMensagem`, `SessaoNova`, `CriadorDeSessaoDoClaude`) ficam em português — são do app do Claude, não do Inari — custo se errado: com o app do Claude em inglês, apertar botões pela ilha já não funcionava antes e segue não funcionando.
- Tarefa 6: feita depois do merge da INA-F60 (#75), em duas executoras; `tipoEmIngles` na SessoesView mostra em inglês os tipos de trabalho que o núcleo compara em português. Suíte inteira 1057 passando. INA-F58 ainda não mergeou: os textos dela ficam para quem mergear depois (`tr` já existe).
Revisão final (orquestracao:revisor): 0 Crítico, 1 Importante, 8 Menor.
Corrigido: Importante 1 (`CFBundleDevelopmentRegion` = `en`, teste `reservaDoPacoteEIngles`).
Decisão: corrigir também o Menor 3 (resposta gravada no kit volta a ser fixa em português, teste `respostaGravadaNoKitFicaEmPortugues`) e o Menor 5 (README prometia botões que só funcionam com o Claude em português) — o 3 é valor de contrato entre dois repositórios e o 5 é promessa falsa a quem lê — custo se errado: nenhum, o rótulo na tela segue traduzido.
Menor (adiado): 2 "Time per stage" com chaves cruas; 4 nota cita "Create session" traduzido; 6 janela "week" traduzida na origem; 7 datas dd/MM vs MM/dd e AM/PM no seletor; 8 inglês diferente entre AjustesView e SecaoIlha; 9 inglês estranho (Drank, Away on, already moving, put in, note…).
