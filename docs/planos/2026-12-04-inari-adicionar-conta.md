# INA-F8 · Adicionar conta e dar nome — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o pedido é paridade com a página de contas do plugin, que já define o comportamento (fluxo "adicionar e voltar" e o form "Dar nome").

**Objetivo:** pela aba Contas do Inari, guardar o login de uma conta nova (fluxo "adicionar e voltar" da página de contas) e dar ou trocar o nome de qualquer conta, gravando no formato que a página continua lendo.
**Arquitetura:** `LojaDeContas.nomear` grava o nome no `estado.json`; `TrocaDeConta.adicionar` (extensão em arquivo novo) porta `adicionarEVoltar` de `troca/troca.mjs`: fecha o app, guarda o login atual, limpa o login, abre na tela de entrada, espera a outra conta entrar, guarda o login dela e volta para a conta de antes. Textos em `ApresentacaoDeContas.swift`; tela em `ModeloDeContas` + `ContasView`.
**Stack:** Swift 6, SwiftPM, macOS 15, Swift Testing.
**Branch:** `f8-adicionar-conta` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

Referência (só leitura): `~/.claude/plugins/cache/ichikawa-plugins/contas/07c74175d9fd/src/troca/troca.mjs` (`adicionarEVoltar`, `nomear`), `troca/perfis.mjs` (`limparLogin`), `painel/publico/app.js` (form "Dar nome").

## Restrições globais

- Tudo o que grava passa por `escreverAtomico`/`copiarArquivo` (temporário + `rename`, 0600). Nenhuma mensagem de erro leva texto de config ou de token.
- `estado.json` com 2 espaços, campos desconhecidos preservados; torto → recusa sem gravar (como `registrar`).
- A trava é o mesmo `troca.lock` da troca, presa do começo ao fim do adicionar (as duas reaberturas e a espera).
- Textos da interface em PT-BR; identificadores em português sem acento.
- Nenhum teste toca o app, a pasta de logins ou o Keychain reais; o controle é o `ControleFalso`.

## Foco de revisão

- A conta nova nunca entra (prazo de 15 min ou Cancelar): o app volta para a conta de antes, com o login dela restaurado.
- O app não reabre sozinho no 1º fechamento: a espera segue (a pessoa abre à mão) e a tela diz isso.
- A pessoa entra com a mesma conta de antes: o login dela é atualizado, nada se perde, a mensagem diz "mesma conta".
- O login novo não grava (perfil falha): o app volta mesmo assim para a conta de antes e o erro diz `naoGuardou`.
- Nome repetido (sem diferenciar maiúscula, contra o nome exibido de cada conta, inclusive o começo do uuid) recusa.

## Decisões assumidas

1. *Assumida, a confirmar:* só o fluxo "adicionar e voltar" (o único que a página usa); o "adicionar" que deixa o app na tela de entrada fica de fora. Custo se errado: uma tarefa a mais depois.
2. *Assumida, a confirmar:* o Inari não grava o `adicionar.json` da página. A página vê a trava presa e mostra "outra troca em andamento"; o Cancelar dela não mata o Inari (ela confere o comando do pid). Custo se errado: a página não mostra a fase do adicionar feito pelo Inari.
3. *Assumida, a confirmar:* no 2º fechamento, falha ao gravar `ativa` no `estado.json` não desfaz a volta (as duas ferramentas leem a conta ativa do `config.json` do app). Na página, essa falha voltava o backup — que já era o da conta nova.
4. *Assumida, a confirmar:* nome com até 40 caracteres depois do `trim` (a página não limita; a coluna do nome no Inari tem 82 pt). Custo se errado: nome longo cortado com reticências.
5. *Assumida, a confirmar:* depois de adicionar uma conta nova (diferente da de antes), a caixa "Dar nome" abre sozinha na linha dela.
6. Testes do adicionar ficam numa segunda `@Suite` dentro de `TrocaDeContaTests.swift`: o fixture (`Ambiente`, `ControleFalso`, `contaA`…) é `private` e os nomes colidem com `ListaDeConversasTests.swift`.

## Tarefas

### Tarefa 1: dar nome (`LojaDeContas.nomear`)

**Risco:** não (grava só o nome no `estado.json`; revisado junto com o item)
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/LojaDeContas.swift`
- Teste: `Tests/InariNucleoTests/LojaDeContasTests.swift`

**Interfaces:**
- Produz:
  - `public enum ErroDeNome: Error, Equatable { case vazio, longo, repetido, contaDesconhecida, estadoTorto, naoGravou }` com `public var mensagem: String`: `vazio` "Diga o nome novo." · `longo` "Nome com até 40 letras." · `repetido` "Esse nome já é de outra conta." · `contaDesconhecida` "Essa conta não está mais na lista." · `estadoTorto` "O estado.json da pasta de contas está num formato que o Inari não conhece; nada foi gravado." · `naoGravou` "Não consegui gravar o nome."
  - `public static let tamanhoMaximoDoNome = 40`
  - `public func nomear(_ id: String, nome: String) throws(ErroDeNome) -> String` (devolve o nome limpo)
  - `public func desmarcarAtiva() throws` (grava `"ativa": ""`, como `e.ativa = ''` do JS)

- [x] **Passo 1: testes que falham** (`LojaDeContasTests`):
  - `nomearGravaONomeEMantemSalvoEmECampos`: estado com conta X `{nome:"Velho", salvoEm:"2020-…", extra:7}` e chave de topo desconhecida → `nomear(X, nome: "  Novo  ")` devolve `"Novo"`; `estado.json` relido tem `nome == "Novo"`, `salvoEm` igual, `extra == 7`, chave de topo mantida, recuo de 2 espaços.
  - `nomearContaAtivaForaDoEstadoCriaAEntradaComSalvoEmNulo`: ativa no `config.json` sem entrada no estado → grava `{ "nome": "Novo", "salvoEm": null }`.
  - `nomearRecusaVazioLongoRepetidoEDesconhecida`: `"   "` → `.vazio`; 41 letras → `.longo`; nome de outra conta em outra caixa (`"conta b"` contra `"Conta B"`) → `.repetido`; começo do uuid de outra conta sem nome (8 primeiros) → `.repetido`; id fora da lista → `.contaDesconhecida`; nada gravado (bytes do `estado.json` iguais) em todos.
  - `nomearOMesmoNomeDaPropriaContaPassa`: renomear X para `"VELHO"` passa.
  - `nomearComEstadoTortoRecusa`: `estado.json` = `"{"` → `.estadoTorto`, arquivo igual. (Com estado torto a lista vem só com a ativa: use a ativa como X.)
  - `desmarcarAtivaGravaVazio`: `ativa` vira `""`, resto igual.
- [x] **Passo 2: ver falhar** — `swift test --filter LojaDeContasTests` → FAIL, "has no member 'nomear'".
- [x] **Passo 3: implementar** — `nomear`: `trim` (whitespacesAndNewlines); confere vazio/longo (conta `Character`); `contas()` (erro de leitura → `.contaDesconhecida`) dá os candidatos e os nomes exibidos; id fora → `.contaDesconhecida`; repetido por `lowercased(with: Locale(identifier: "pt_BR"))` contra o `nome` exibido das outras; grava como `registrar` (mantém campos da conta; `salvoEm` existente ou `.nulo`). `estadoParaGravar` falho → `.estadoTorto`; `gravarEstado` falho → `.naoGravou`.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: dar nome a conta na loja de contas (INA-F8)`

### Tarefa 2: adicionar e voltar (`TrocaDeConta.adicionar`)

**Risco:** sim — login e segredo do app do Claude (`config.json`, cookies, perfis)
**Depende de:** Tarefa 1 (`desmarcarAtiva`)
**Arquivos:**
- Criar: `Sources/InariNucleo/AdicionarConta.swift`
- Mudar: `Sources/InariNucleo/TrocaDeConta.swift` (novos casos de `ErroDeTroca`, mensagem de `semLogin`; `salvarPerfil`, `restaurarPerfil`, `fazerBackup`, `travar`, `erroDaLeitura` deixam de ser `private` para a extensão usar)
- Teste: `Tests/InariNucleoTests/TrocaDeContaTests.swift` (nova `@Suite struct AdicionarContaTests` no fim do arquivo)

**Interfaces:**
- Consome: `LojaDeContas.registrar`, `marcarAtiva`, `desmarcarAtiva`; `ListaDeConversas.emAndamento`, `organizacoes`, `marcarRetomada`; `ControleDoApp`.
- Produz:
  ```swift
  public enum FaseDoAdicionar: Sendable, Equatable {
      case fechando
      case esperando(prazo: Date, abriuSozinho: Bool)
      case voltando
  }
  public struct ResultadoDoAdicionar: Sendable, Equatable {
      public var conta: String          // a que entrou
      public var igualAAnterior: Bool
      public var voltouPara: String
      public var cortadas: [ConversaCortada]
  }
  extension TrocaDeConta {
      public static let prazoDoAdicionar: Duration = .seconds(15 * 60)
      public func adicionar(
          prazo: Duration = TrocaDeConta.prazoDoAdicionar,
          intervalo: Duration = .seconds(2),
          assentar: Duration = .seconds(8),
          cancelado: @escaping @Sendable () -> Bool = { false },
          esperar: @escaping @Sendable (Duration) async -> Void = { try? await Task.sleep(for: $0) },
          fase: @escaping @Sendable (FaseDoAdicionar) -> Void = { _ in }
      ) async throws(ErroDeTroca) -> ResultadoDoAdicionar
  }
  ```
  Novos casos de `ErroDeTroca` e mensagens exatas:
  - `semAtiva`: "O Claude não está com nenhuma conta aberta, então não há para onde voltar. Entre no Claude com a sua conta e tente de novo."
  - `prazo(minutos: Int)`: "A outra conta não entrou em N min; o Claude voltou para a conta de antes."
  - `cancelado`: "Cancelado; o Claude voltou para a conta de antes."
  - `naoGuardou`: "Não consegui guardar o login da conta que entrou; o Claude voltou para a conta de antes."
  - `semLogin` passa a: "Essa conta não tem login guardado. Use Adicionar conta, aqui na aba Contas, e entre com ela no Claude."

**Algoritmo** (ordem do `adicionarEVoltar` do JS; não há corpo equivalente no código atual):
1. `app.lerConfig()` (erro → `erroDaLeitura`) e `antes = app.contaAtiva()`; `nil` → `.semAtiva`. Nada fechado ainda.
2. `travar()`; `defer` solta.
3. **1º fechamento:** `fase(.fechando)`; `andamento = lista.emAndamento(agora:)`; `saiuEm = relogio()`; `controle.fechar()` (falha → `.naoFechou`, sem abrir, nada gravado). Se `contaAtiva() != antes` → abre o app e lança `.falhou("A conta do Claude mudou durante a troca; nada foi gravado.")`. Backup (falha → abre e lança `.falhou("Não consegui fazer o backup do login atual; nada foi gravado.")`). Mudança: `salvarPerfil(antes)`, `loja.registrar(antes)`, `limparLogin()` (tira as 3 chaves do `config.json` mantendo a ordem das outras, apaga os cookies do app — `removeItem` ignorando ausente), `try? loja.desmarcarAtiva()`. Falha na mudança → `restaurarBackup`, abre, lança (mesmas mensagens de `mudar` da troca; volta do backup que falha junta as duas como em `trocarTravado`). `controle.abrir()` falha → segue com `abriuSozinho = false`.
4. **Espera:** `prazoEm = relogio() + prazo`; `fase(.esperando(prazo: prazoEm, abriuSozinho:))`. Laço: `cancelado()` → motivo cancelado; `(try? app.contaAtiva()) ?? nil` não nulo → entrou; `relogio() >= prazoEm` → prazo; senão `await esperar(intervalo)`. Depois `fase(.voltando)`; se entrou, `await esperar(assentar)`.
5. **2º fechamento:** `controle.fechar()` falha → lança `.falhou("O Claude não fechou para voltar à conta de antes. O login dela está guardado: troque para ela aqui na aba Contas.")`. `ativaAgora = (try? app.contaAtiva()) ?? nil`. Backup (falha → abre e lança `.falhou` com a mesma frase "O login dela está guardado…"). Se `ativaAgora != nil`: `salvarPerfil(ativaAgora)` + `loja.registrar(ativaAgora)` → `novaConta`; falha → `naoGuardou = true` (não interrompe). `restaurarPerfil(antes)`; falha → `restaurarBackup`, abre, lança `.falhou("Não consegui pôr de volta o login da conta de antes.")`. `try? loja.marcarAtiva(antes)` (decisão 3). Retomada: `lista.marcarRetomada(conta: antes, orgs: lista.organizacoes(da: antes), desde: saiuEm, andamento: andamento)` se houver orgs. `controle.abrir()` falha → `.abriuNao` quando há `novaConta` (a conta foi guardada); sem conta nova, vence o motivo (prazo/cancelado/naoGuardou).
6. **Desfecho:** `novaConta` → `ResultadoDoAdicionar(conta:, igualAAnterior: novaConta == antes, voltouPara: antes, cortadas:)`; `naoGuardou` → `.naoGuardou`; prazo → `.prazo(minutos: Int(prazo.components.seconds / 60))`; cancelado → `.cancelado`.

- [x] **Passo 1: testes que falham** (`AdicionarContaTests`, com o `Ambiente` do arquivo; o `aoAbrir` do `ControleFalso` simula a entrada: na 1ª abertura grava no `config.json` do app as 3 chaves de uma conta C nova `cccccccc-3333-4333-8333-cccccccccccc` com tokens `TOKENSECRETOC`, e `Cookies` = "cookieC"; `esperar` = `{ _ in }`; relógio que avança quando preciso):
  - `contaNovaEntraEGuardaOLoginEVoltaParaA`: resultado `conta == C`, `igualAAnterior == false`, `voltouPara == A`; perfil `contas/C/config.json` tem só as 3 chaves de C em tabulação e `contas/C/Cookies == "cookieC"`; `config.json` do app == `configDeA` byte a byte; `cookies == "cookieA"`; `estado.json` tem C com `nome == "cccccccc"` e `salvoEm`, `ativa == A`, campos desconhecidos mantidos; eventos `["fechar","abrir","fechar","abrir"]`; trava solta.
  - `noMeioDaEsperaOAppEstaSemLogin`: no `aoAbrir` da 1ª abertura, antes de simular a entrada, conferir que o `config.json` não tem nenhuma das 3 chaves, mantém `tema`/`opcoes`/`fim` na ordem e que `Cookies` não existe; o perfil de A já está guardado.
  - `fasesNaOrdem`: fases recebidas == `[.fechando, .esperando(prazo: agoraFixo + 900 s, abriuSozinho: true), .voltando]`.
  - `semContaAtivaRecusaSemFechar`: `config.json` sem `oauth:tokenCacheV2` → `.semAtiva`, eventos vazios.
  - `prazoVoltaParaAComAMesmaConfig`: `aoAbrir` não simula entrada; relógio avança 60 s por chamada; `prazo: .seconds(120)` → `.prazo(minutos: 2)`; `config.json` == `configDeA`, `cookies == "cookieA"`; nenhum perfil novo além de A.
  - `canceladoVoltaParaA`: `cancelado` vira `true` depois da 1ª abertura → `.cancelado`, app em A.
  - `mesmaContaEntraDeNovoAtualizaOLogin`: `aoAbrir` grava A com `TOKENSECRETONOVOA` → `igualAAnterior == true`, `contas/A/config.json` tem o token novo, app restaurado com o token novo.
  - `abrirFalhaNoPrimeiroFechamentoAEsperaSegue`: `abrir` falha só na 1ª vez (a entrada é simulada no `aoAbrir` mesmo assim) → sucesso; fase `.esperando(…, abriuSozinho: false)`.
  - `loginNovoQueNaoGravaVoltaParaAENaoGuardou`: perfil de C bloqueado (criar `contas/C` como arquivo comum antes) → `.naoGuardou`; app em A.
  - `travaDePidVivoRecusaSemFechar`: igual à da troca, com `adicionar()`.
  - `fecharFalhaNoPrimeiroNaoGravaNada`: `falharFechar` → `.naoFechou`, `config.json` == `configDeA`, nenhum backup.
  - `mensagensNovasSemToken`: as mensagens de `semAtiva`, `prazo(minutos: 15)`, `cancelado`, `naoGuardou` e `semLogin` não contêm "TOKEN" nem "oauth"; `semLogin` contém "Adicionar conta".
- [x] **Passo 2: ver falhar** — `swift test --filter AdicionarContaTests` → FAIL, "has no member 'adicionar'".
- [x] **Passo 3: implementar** `AdicionarConta.swift` pelo algoritmo acima; `limparLogin()` como método `private` da extensão. O `ControleFalso` pode ganhar contador de aberturas e `falharAbrirNaVez: Int?`.
- [x] **Passo 4: ver passar** — `swift test --filter "TrocaDeContaTests|AdicionarContaTests"` + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: adicionar conta e voltar para a de antes (INA-F8)`

### Tarefa 3: textos do adicionar

**Risco:** não
**Depende de:** Tarefa 2 (`FaseDoAdicionar`, `ResultadoDoAdicionar`)
**Arquivos:**
- Mudar: `Sources/InariNucleo/ApresentacaoDeContas.swift`
- Teste: `Tests/InariNucleoTests/ApresentacaoDeContasTests.swift`

**Interfaces:**
- Produz:
  - `public struct ConfirmacaoDeAdicionar: Sendable, Equatable { voltarPara: String; conversasEmTurno: [String]; abertaEm: Date; func aceitaConfirmar(agora:) -> Bool (≥ 0,5 s); var texto: String }`
  - `public func textoDaFaseDoAdicionar(_ fase: FaseDoAdicionar, voltarPara: String, fuso: TimeZone = .current) -> String`
  - `public func textoDoFimDoAdicionar(_ r: ResultadoDoAdicionar, nomeDeAntes: String) -> String`

- [x] **Passo 1: testes que falham** — textos exatos:
  - `ConfirmacaoDeAdicionar.texto` base: "O Claude vai fechar e abrir na tela de entrada. Entre com a outra conta em até 15 min; depois ele volta sozinho para \(voltarPara)." + o mesmo sufixo de conversas da `ConfirmacaoDeTroca` (0 / 1 / N, com "retomada(s)"). Extrair o sufixo para uma função `private` compartilhada.
  - `.fechando` → "Fechando o Claude… (pode levar até 30 s)"
  - `.esperando(prazo, abriuSozinho: true)` → "Entre com a outra conta no Claude até HH:mm. Depois ele volta sozinho para \(voltarPara)." (HH:mm no `fuso`; teste com `TimeZone(identifier: "America/Sao_Paulo")`)
  - `.esperando(_, abriuSozinho: false)` → "O Claude não abriu sozinho: abra-o e entre com a outra conta até HH:mm. Depois ele volta sozinho para \(voltarPara)."
  - `.voltando` → "Guardando o login e voltando para \(voltarPara)… (pode levar 1 a 2 min)"
  - fim, conta nova → "Conta adicionada. Agora dê um nome a ela." (+ " N conversas retomadas." / " 1 conversa retomada." quando houver)
  - fim, `igualAAnterior` → "Você entrou com a mesma conta (\(nomeDeAntes)); o login dela foi atualizado."
- [x] **Passo 2: ver falhar** — `swift test --filter ApresentacaoDeContasTests` → FAIL.
- [x] **Passo 3: implementar** — reusar o texto de retomadas de `textoDoFimDaTroca` se já existe função para isso.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: textos do adicionar conta (INA-F8)`

### Tarefa 4: aba Contas — botão Adicionar conta e Dar nome

**Risco:** não (tela; o fluxo de risco está na Tarefa 2)
**Depende de:** Tarefas 1, 2, 3
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/Telas/ContasView.swift`

**Interfaces:**
- Consome: `TrocaDeConta.adicionar`, `conversasEmTurno()`, `LojaDeContas.nomear`, textos da Tarefa 3.
- Produz em `ModeloDeContas`:
  - `private(set) var pedidoDeAdicionar: ConfirmacaoDeAdicionar?` e `private(set) var conferindoAdicionar = false`
  - `private(set) var faseDoAdicionar: FaseDoAdicionar?` (não nulo = adicionando)
  - `private(set) var editandoNome: String?` (id da linha) e `private(set) var erroDoNome: String?`
  - `var ocupado: Bool { trocando || lendo || faseDoAdicionar != nil }`
  - `func pedirAdicionar()`, `func cancelarPedidoDeAdicionar()`, `func confirmarAdicionar(agora: Date)`, `func cancelarAdicionar()` (só na fase `.esperando`), `func editarNome(_ id: String)`, `func salvarNome(_ nome: String)`, `func cancelarNome()`

- [x] **Passo 1: modelo** — `pedirAdicionar`: recusa se `ocupado` ou `pedido != nil`; confere `conversasEmTurno()` fora do `MainActor` (como `pedirTroca`) e monta `ConfirmacaoDeAdicionar(voltarPara: nome da linha ativa, …)`; sem linha ativa, `mensagem = ErroDeTroca.semAtiva.mensagem` e não abre. `confirmarAdicionar`: trava de 0,5 s; zera o `Mutex<Bool>` de cancelar (`import Synchronization`); define `faseDoAdicionar = .fechando` já no clique; roda `troca.adicionar` num `Task.detached` com `cancelado` lendo o `Mutex` e `fase` que faz `Task { @MainActor in self?.faseDoAdicionar = $0 }` (fase que chega depois do fim é descartada: só aplica se ainda adicionando); ao fim: sucesso → `mensagem = textoDoFimDoAdicionar`, e se `!igualAAnterior` → `editandoNome = r.conta`; falha → `mensagem = erro.mensagem`; `faseDoAdicionar = nil`, `aviso = nil` só se a conta ativa mudou (não muda: não zerar), `atualizarLista()`. `parar()` não cancela o adicionar (como a troca). `pedirTroca`, `lerCotas`, `reler`, `editarNome` passam a recusar também com `faseDoAdicionar != nil`. `salvarNome`: `loja.nomear` (síncrono, no `MainActor` — grava um arquivo pequeno); ok → `editandoNome = nil`, `erroDoNome = nil`, `atualizarLista()`; erro → `erroDoNome = erro.mensagem`.
- [x] **Passo 2: tela** — em `ContasView`:
  - Durante o adicionar, no lugar da mensagem: `textoDaFaseDoAdicionar(fase, voltarPara:)` em `Paleta.secundario`; na fase `.esperando`, botão "Cancelar" (`BotaoContorno(altura: 26)`) que chama `cancelarAdicionar()`.
  - Embaixo, ao lado do botão de cotas, `HStack` com "Adicionar conta" (`BotaoContorno(altura: 26)`), desligado com `ocupado || pedido != nil || pedidoDeAdicionar != nil || conferindoAdicionar`.
  - Com `pedidoDeAdicionar` (ou conferindo): caixa igual à `caixa(_:)` da troca acima do botão, texto "Conferindo as conversas…" enquanto confere, botões "Cancelar" e "Fechar o Claude e adicionar" (`BotaoCheio`, `Paleta.vermelho`).
  - Nome da linha: `Button` de estilo `.plain` sobre o `Text(linha.nome)` com `.help("Dar nome")` e `.contextMenu { Button("Dar nome") }`, ambos chamam `editarNome(linha.id)`; desligado com `ocupado`.
  - Com `editandoNome == linha.id`: caixa abaixo da linha (mesmo estilo da caixa de troca) com `TextField("Nome da conta", text:)` começando com o nome atual, `.onSubmit` salva, "Cancelar" (`.cancelAction`) e "Salvar" (`BotaoCheio` laranja); `erroDoNome` em `Paleta.laranja` acima dos botões. `onDisappear` da aba fecha a edição.
- [x] **Passo 3: ver compilar** — `swift build` → 0 erros; `swift test --filter "ApresentacaoDeContasTests|LojaDeContasTests"` → PASS.
- [x] **Passo 4: commit** — `feat: aba Contas adiciona conta e dá nome (INA-F8)`

### Tarefa 5: documentação

**Risco:** não
**Depende de:** Tarefas 2, 3
**Arquivos:**
- Mudar: `docs/contratos.md` (seção Contas)

- [x] **Passo 1:** em `docs/contratos.md`, nova subseção `### Adicionar conta` com o fluxo (passos 1–6 do algoritmo, em frases de quem está de fora), o prazo de 15 min, o Cancelar, o fato de não gravar `adicionar.json` (decisão 2) e de `estado.json` receber `ativa: ""` durante a espera; subseção `### Dar nome` (até 40 letras, repetido sem diferenciar maiúscula, `salvoEm` mantido); tabela de mensagens com os novos erros e a mensagem nova de `semLogin`.
- [x] **Passo 2: commit** — `docs: contrato do adicionar conta e dar nome (INA-F8)`

## Ondas

- Onda 1: Tarefa 1
- Onda 2: Tarefa 2
- Onda 3: Tarefas 3, 5
- Onda 4: Tarefa 4

## Andamento

- Tarefa 1: feita (feita pela sessão, commit 3416a35, `swift test --filter LojaDeContasTests` → 17/17)
- Tarefa 5: feita (sessão, commit ffcc29d)
- Tarefa 2: feita (executora, commit 83b14e5, `swift test --filter "TrocaDeContaTests|AdicionarContaTests"` → 48/48)
- Tarefa 3: feita (sessão, commit eceb299, 105 testes das suítes de contas verdes)
- Tarefa 4: feita (sessão, commit 9d1cb02, `swift build` ok; tela não vista rodando — o Inari do operador estava aberto e dois Inari quebram o canal)
- Decisão: as 3 chaves do login voltam no fim do `config.json` depois do adicionar (conteúdo igual, ordem muda) — é o que o JS faz (delete + reatribuição) — custo se errado: nenhum conhecido, o app lê JSON.
- Decisão: entrou alguém mas no 2º fechamento não há conta ativa → `naoGuardou` (o JS dizia "cancelado") — mais fiel ao que houve — custo: nenhum.
- Decisão: `limparLogin` apaga os cookies antes de gravar o config e só ignora cookie ausente (a executora ignorava qualquer erro) — sem isso o app poderia ficar sem token mas com os cookies da conta de antes.
- Decisão: Tarefas 3 e 4 feitas pela sessão, não pela executora — texto e tela pequenos, com o contexto todo aqui.
- Decisão: revisão por agente uma vez, na branch inteira, em vez de por tarefa — só a Tarefa 2 tem risco.
- Revisão por agente (orquestracao:revisor, branch até eceb299 + leitura do modelo): sem Crítico; 1 Importante corrigido (dar nome agora recusa com `troca.lock` de pid vivo, como a página). Promovidos a Importante e corrigidos, por tocarem a recuperação do login: mensagem quando a conta de antes não volta diz que o login está guardado; desfecho sem conta nova com o Claude que não reabriu pede para abri-lo à mão. Cada um com teste visto falhar.
- Menor (adiado): conta já guardada que entra na espera é tratada como nova ("Conta adicionada…", abre a caixa de nome).
- Menor (adiado): o laço da espera não olha `Task.isCancelled` (latente: a tela cancela por bandeira, não cancela a tarefa).
- Menor (adiado): sem teste para 2º `fechar` que falha e 2º backup que falha.
- Menor (adiado): `configEhADeAntes` compara chaves ordenadas, não a ordem exata esperada.
- Menor (adiado): nome aceita caractere de controle no meio (a página recusa).
- Menor (adiado): sem `config.json` do Claude, dar nome diz "Essa conta não está mais na lista".
- Menor (adiado): no caso "mesma conta", o texto do fim omite as conversas retomadas; `ControleFalso.aberturas` sem uso.
