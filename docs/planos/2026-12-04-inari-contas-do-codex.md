# Contas e cotas do Codex (INA-F40) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief da INA-F40 decide o que construir (adicionar, ler 5 h e semana, nome, troca, troca sugerida, produto marcado); as escolhas de forma estão em "Decisões assumidas".

**Objetivo:** a aba Contas passa a ter contas do Codex (`codex-cli`/ChatGPT): adicionar, ler 5 h e semana, dar nome, trocar e entrar na troca sugerida, cada conta marcada com o produto.
**Arquitetura:** núcleo novo e separado do Claude (`AutenticacaoDoCodex`, `LojaDoCodex`, `LeitorDoCodex`, `EntradaNoCodex`) que devolve os mesmos `ContaGuardada`/`Cota` já usados; `LinhaDeConta` e a troca sugerida ganham `produto`. O `ModeloDeContas` junta as duas listas; a tela mostra um bloco por produto.
**Stack:** Swift 6, SwiftPM, macOS 15, o framework de teste dos testes vizinhos.
**Branch:** `f40-contas-codex` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medido em 04/12 (base do desenho)

- `~/.codex/auth.json` (0600): `auth_mode:"chatgpt"`, `OPENAI_API_KEY:null`, `tokens{id_token, access_token, refresh_token, account_id}`, `last_refresh` (ISO). `account_id` é uuid de 36 letras. O `access_token` é JWT com `exp` e `client_id:"app_EMoamEEZ73f0CkXaXp7hrann"`, vale 10 dias (`exp - iat`). O `id_token` traz `email`.
- `GET https://chatgpt.com/backend-api/wham/usage` com `Authorization: Bearer <access_token>` e `ChatGPT-Account-Id: <account_id>` → 200 com `rate_limit.primary_window{used_percent, limit_window_seconds:18000, reset_at}` e `secondary_window{…, limit_window_seconds:604800, …}` (epoch em segundos). Vale para conta parada: a janela de 5 h volta `used_percent:0`. É o endereço do `/status` do Codex (achado no binário 0.167.0).
- Renovação no binário: `POST https://auth.openai.com/oauth/token`, `application/x-www-form-urlencoded`, `grant_type=refresh_token&client_id=…&refresh_token=…`. **Não medida** (renovar o login ativo queimaria o refresh_token que o Codex aberto guarda na memória).
- Quem usa `~/.codex/auth.json` agora: o app ChatGPT (`…/codex-cli/CodexCLI.app/Contents/MacOS/codex`) e o `codex` do terminal. Ninguém segura `auth.json.lock`.
- `codex login` respeita `CODEX_HOME`: entrar numa pasta temporária não mexe no login em uso.

## Restrições globais

- Segredo (tokens, `auth.json` inteiro) nunca em log, mensagem, `print`, argumento de processo nem cache de cotas. Cache só com `Cota` (sem token).
- Arquivo de login sempre 0600, pasta 0700, gravação temporário + `rename`.
- Não tocar em hooks, avisos de sessão nem `InstaladorDeHooks`/`EventoDeHook` (INA-F41).
- Textos da interface em PT-BR; identificadores em português sem acento.
- Endereços fixos (sem redirecionamento: o token não segue para outro host), prazo de 15 s por pedido.
- Ritmo da rede igual ao do Claude: conta em uso a cada 60 s, as outras a cada 300 s.

## Foco de revisão

1. Conta em uso com `access_token` vencido: o Inari **não** renova (o Codex aberto tem o refresh_token na memória e o perderia); mostra "login vencido". Teste na Tarefa 4.
2. Renovação de conta parada que volta 200 sem `refresh_token` ou com JSON torto: o login guardado fica como estava. Teste nas Tarefas 2 e 4.
3. Troca com o `auth.json` atual de uma conta que não está na loja: ele é guardado antes de ser sobrescrito (nunca se perde um login). Teste na Tarefa 3.
4. `auth.json` ausente ou Codex em modo chaveiro (`cli_auth_credentials_store = "keyring"` no `config.toml`): troca recusa com mensagem; a lista mostra as guardadas sem nenhuma em uso. Teste na Tarefa 3.
5. `account_id` com `/` ou `..` vindo do arquivo: recusado (`LojaDeContas.idSeguro`). Teste na Tarefa 2.

## Decisões assumidas

1. *assumida, a confirmar* — Logins do Codex em `~/Library/Application Support/Inari/codex/` (`estado.json` + `contas/<account_id>/auth.json`), em texto 0600 como o próprio Codex guarda. ADR `docs/adr/2026-12-04-logins-do-codex-na-pasta-do-inari.md`. Custo se errado: mover para o Keychain depois (ninguém mais lê a pasta).
2. *assumida, a confirmar* — A pílula continua mostrando a conta do Claude; a dica (passar o mouse) ganha uma linha com a conta do Codex em uso.
3. *assumida, a confirmar* — Troca sugerida por produto: a conta do Codex em uso só é comparada com outras do Codex. Um só cartão na tela (o mais novo vence), com "Codex ·" no texto.
4. *assumida, a confirmar* — Trocar a conta do Codex não fecha nada: grava o `auth.json` e avisa quantos processos `codex` estão abertos ("podem seguir na conta antiga até serem reabertos").
5. *assumida, a confirmar* — O aviso de 90% (`VigiaDeCotas`) segue só do Claude neste item.
6. Identificador da conta = `tokens.account_id` (a mesma pessoa em dois workspaces vira duas contas, como no Codex).

## Mapa de arquivos

- Criar `Sources/InariNucleo/AutenticacaoDoCodex.swift` — ler `auth.json`, ler o corpo de uso, aplicar a renovação. Puro, sem disco nem rede.
- Criar `Sources/InariNucleo/LojaDoCodex.swift` — a pasta de logins do Codex: lista, nome, guardar, importar, trocar.
- Criar `Sources/InariNucleo/LeitorDoCodex.swift` — cotas das contas do Codex pela rede, com cache.
- Criar `Sources/InariNucleo/EntradaNoCodex.swift` — achar o `codex`, rodar `codex login` numa pasta temporária, contar processos `codex`.
- Mudar `LojaDeContas.swift` (`ContaGuardada.produto`), `ApresentacaoDeContas.swift`, `TrocaSugerida.swift`. (Sem tocar em `Caminhos.swift` nem `LeitorDeCotas.swift`: são da INA-F38 e da INA-F39.)
- Mudar `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/Telas/ContasView.swift`.
- Docs: ADR acima.

---

### Tarefa 1: produto na conta, na linha e na troca sugerida

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/LojaDeContas.swift` (struct `ContaGuardada`), `Sources/InariNucleo/ApresentacaoDeContas.swift`, `Sources/InariNucleo/TrocaSugerida.swift`
- Teste: `Tests/InariNucleoTests/ApresentacaoDeContasTests.swift`, `Tests/InariNucleoTests/TrocaSugeridaTests.swift`

**Interfaces:**
- Produz:
  - `public enum Produto: String, Sendable, Codable, CaseIterable { case claude, codex; public var nome: String }` (`"Claude"`, `"Codex"`) em `LojaDeContas.swift`.
  - `ContaGuardada.produto: Produto` (init com `produto: Produto = .claude` por último).
  - `LinhaDeConta.produto: Produto = .claude`; `linhasDeConta` copia o produto e ordena primeiro por produto (`claude` antes de `codex`), depois a ordem de hoje dentro de cada produto.
  - `cotaDaBarra(_:agora:fuso:)` usa só as linhas `.claude`; se houver linha `.codex` ativa com `maiorCota`, a `dica` ganha no fim `"\nCodex · \(nome) · \(maior.rotulo) \(Int(uso.rounded()))%"`. Sem linha Claude: devolve `nil` como hoje com lista vazia (a pílula é do Claude).
  - `SugestaoDeTroca.produto: Produto` (init com `produto: Produto = .claude` por último); `texto` começa com `"Codex · "` quando `.codex`, igual a hoje para `.claude`.
  - `VigiaDeTroca.avaliar(_:limite:produto: Produto = .claude)`: considera só as linhas do produto (ativa e destino). `contaComMaisFolga` não muda.

- [ ] **Passo 1: testes que falham** — `linhasDeConta` com uma conta Claude e uma Codex: Claude vem antes mesmo com a Codex ativa, e `produto` é copiado; `cotaDaBarra` com Claude ativa a 40% e Codex ativa a 95% (5 h) → `uso == 40` e a dica termina em `"Codex · <nome> · 5 h 95%"`; `VigiaDeTroca().avaliar(linhas, limite: 85, produto: .codex)` com Codex ativa a 90%, outra Codex a 10% e Claude parada a 0% → destino é a Codex de 10%, `produto == .codex`, `texto.hasPrefix("Codex · Conta ")`; `avaliar(…, produto: .claude)` com a Claude ativa a 10% → `nil`.
- [ ] **Passo 2: ver falhar** — `swift test --filter "ApresentacaoDeContasTests|TrocaSugeridaTests"` → FAIL de compilação.
- [ ] **Passo 3: implementar** conforme Interfaces.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros (os testes antigos sem mudança).

### Tarefa 2: ler o login, o uso e a renovação do Codex

**Risco:** sim — segredo (tokens)
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/AutenticacaoDoCodex.swift`
- Teste: `Tests/InariNucleoTests/AutenticacaoDoCodexTests.swift`

**Interfaces:**
- Produz:
  - `public struct LoginDoCodex: Sendable, Equatable, CustomStringConvertible, CustomDebugStringConvertible { public var conta: String; public var accessToken: String; public var refreshToken: String?; public var expiraEm: Date?; public var email: String? }` — `description` e `debugDescription` = `"LoginDoCodex(conta: <conta>)"` (nunca o token).
  - `public func lerLoginDoCodex(_ dados: Data) -> LoginDoCodex?` — `nil` se: não é objeto JSON; `tokens` ausente; `account_id` não passa `LojaDeContas.idSeguro` ou tem mais de 64 letras; `access_token` vazio. `expiraEm` = `exp` do payload do JWT do access_token (base64url, sem conferir assinatura; ausente → `nil`); `email` = `emailValido(claim "email" do id_token)`.
  - `public func cotaDoCodex(_ corpo: Data) -> (cincoHoras: Janela?, semana: Janela)?` — lê `rate_limit.primary_window` e `rate_limit.secondary_window`; a janela com `limit_window_seconds == 604800` é a semana, a com `18000` é a de 5 h (independe de qual é primary/secondary); `used_percent` número finito; `reset_at` epoch em segundos → `renovaEm`. Sem semana → `nil`. Janela de 5 h ausente/nula → `cincoHoras = nil`. `used_percent` não numérico → `nil`.
  - `public func aplicarRenovacao(_ auth: Data, resposta: Data, agora: Date) -> Data?` — resposta JSON com `access_token` e `refresh_token` (textos não vazios); `id_token` opcional. Devolve o `auth.json` com esses campos trocados dentro de `tokens`, `last_refresh` = ISO 8601 com frações de `agora`, todos os outros campos preservados (`JSONOrdenado`, recuo 2 espaços). Qualquer falta → `nil`.
  - `public enum EnderecosDoCodex { public static let uso: URL /* https://chatgpt.com/backend-api/wham/usage */; public static let token: URL /* https://auth.openai.com/oauth/token */; public static let clientId = "app_EMoamEEZ73f0CkXaXp7hrann" }`

- [ ] **Passo 1: testes que falham** (tokens falsos montados no teste; JWT = `x.<base64url(payload)>.y`):
  - `lê o login` → `conta`, `expiraEm == Date(timeIntervalSince1970: 1797194213)`, `email == "a@b.co"`.
  - `recusa account_id inseguro` (`"../x"`, `"a/b"`) → `nil`; `recusa sem access_token` → `nil`.
  - `description não mostra o token` → `!String(describing: login).contains(token)` e o mesmo para `String(reflecting:)`.
  - `cota pelo tamanho da janela` com o corpo medido (primary 18000 a 0%, secondary 604800 a 16%, `reset_at` 1796934859) → `semana.uso == 16`, `semana.renovaEm == Date(timeIntervalSince1970: 1796934859)`, `cincoHoras?.uso == 0`; com as janelas invertidas → mesmo resultado; só a de 18000 → `nil`; `used_percent: "x"` → `nil`.
  - `renovação troca só os tokens` → tokens novos, `account_id` e um campo extra `"foo": 1` preservados, `last_refresh` novo; resposta sem `refresh_token` → `nil`; resposta não-JSON → `nil`.
- [ ] **Passo 2: ver falhar** — `swift test --filter AutenticacaoDoCodexTests` → FAIL.
- [ ] **Passo 3: implementar**.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 3: a loja de logins do Codex

**Risco:** sim — segredo e dado que não volta (login sobrescrito)
**Depende de:** Tarefa 1, Tarefa 2
**Arquivos:**
- Criar: `Sources/InariNucleo/LojaDoCodex.swift`
- (Sem mudar `Caminhos.swift`, área da INA-F38: os caminhos ficam em `LojaDoCodex.raizPadrao` = `Caminhos.pastaDeDados/codex/` e `LojaDoCodex.cachePadrao` = `Caminhos.pastaDeDados/cotas-codex.json`.)
- Teste: `Tests/InariNucleoTests/LojaDoCodexTests.swift`

**Interfaces:**
- Consome: `ContaGuardada(…, produto: .codex)`, `lerLoginDoCodex`, `escreverAtomico`, `copiarArquivo`, `JSONOrdenado`, `LojaDeContas.idSeguro`, `LojaDeContas.tamanhoMaximoDoNome`, `ErroDeNome`.
- Produz:
  - `public struct LojaDoCodex: Sendable { public init(raiz: URL, casaDoCodex: URL); public static var casaPadrao: URL }` — `casaPadrao` = `$CODEX_HOME` se definido e absoluto, senão `~/.codex`.
  - `public enum ErroDoCodex: Error, Equatable { case semLogin, contaDesconhecida, modoChaveiro, formato, naoGravou, semCodex, prazo(minutos: Int), cancelado, naoEntrou; public var mensagem: String }` — mensagens exatas:
    - `semLogin`: "O Codex não tem login em ~/.codex/auth.json. Entre no Codex e tente de novo."
    - `contaDesconhecida`: "Essa conta do Codex não está mais na lista."
    - `modoChaveiro`: "O Codex guarda o login no Keychain (cli_auth_credentials_store); o Inari só troca contas guardadas em arquivo."
    - `formato`: "O auth.json do Codex está num formato que o Inari não conhece; nada foi gravado."
    - `naoGravou`: "Não consegui gravar o login do Codex; nada mudou."
    - `semCodex`: "Não achei o comando codex. Instale o Codex CLI e tente de novo."
    - `prazo(m)`: "A outra conta não entrou em \(m) min; nada mudou."
    - `cancelado`: "Cancelado; nada mudou."
    - `naoEntrou`: "O login do Codex não terminou; nada mudou."
  - `public func contas() -> [ContaGuardada]` — as de `raiz/estado.json` (`{"contas": {id: {nome, salvoEm}}}`, ids que não passam `idSeguro` ignorados) mais a em uso; `salva` = existe `raiz/contas/<id>/auth.json`; nome exibido: nome do estado, senão o e-mail do login, senão os 8 primeiros do id; todas `produto: .codex`.
  - `public func idEmUso() -> String?` — `account_id` do `casaDoCodex/auth.json`, `nil` se ausente/torto.
  - `public func login(_ id: String) -> LoginDoCodex?` — em uso: do `auth.json` atual; senão do guardado.
  - `public func dadosDoLogin(_ id: String) -> Data?` — os bytes do mesmo arquivo de `login(_:)` (para a renovação).
  - `public func emModoChaveiro() -> Bool` — alguma linha de `casaDoCodex/config.toml` que, sem espaços à esquerda, não começa com `#` e contém `cli_auth_credentials_store` e `keyring`.
  - `public func guardarEmUso(agora: Date) throws(ErroDoCodex) -> String` — sem `auth.json` → `semLogin`; ilegível → `formato`; copia para `raiz/contas/<id>/auth.json` (0600, pasta 0700) e registra no `estado.json` (nome mantido; `salvoEm` ISO; campos desconhecidos preservados). Devolve o id.
  - `public func importar(_ arquivo: URL, agora: Date) throws(ErroDoCodex) -> (id: String, jaExistia: Bool)` — confere com `lerLoginDoCodex` (ilegível → `formato`) e guarda como acima. `jaExistia` = o id já estava em `contas()`.
  - `public func atualizarGuardado(_ id: String, dados: Data) throws(ErroDoCodex)` — só conta **não** em uso (em uso → `contaDesconhecida`) e só se `lerLoginDoCodex(dados)?.conta == id` (senão `formato`).
  - `public func trocar(para id: String, agora: Date) throws(ErroDoCodex) -> Bool` — `true` = já estava em uso. Ordem: modo chaveiro → `modoChaveiro`; destino sem guardado → `contaDesconhecida`; guardado ilegível → `formato`; destino já em uso → `true`; o `auth.json` atual, se presente e legível, é guardado primeiro (`guardarEmUso`); presente e ilegível → `formato` (não sobrescreve o que não entende); copia o guardado para `casaDoCodex/auth.json` (0600, `copiarArquivo`). Tudo sob `flock(LOCK_EX|LOCK_NB)` em `casaDoCodex/auth.json.lock` (tenta por até 5 s; sem trava → `naoGravou`).
  - `public func nomear(_ id: String, nome: String) throws(ErroDeNome) -> String` — mesmas regras da `LojaDeContas.nomear` (vazio, longo, repetido contra as contas do Codex, `contaDesconhecida`, `estadoTorto`, `naoGravou`), sem `troca.lock`.

- [ ] **Passo 1: testes que falham** (pastas temporárias; `auth.json` falso montado no teste):
  - `lista a em uso e as guardadas` → 2 contas, `produto == .codex`, a em uso não guardada tem `salva == false`.
  - `guardar em uso cria 0600 e registra` → permissão `0o600`, pasta `0o700`, `estado.json` com o id.
  - `trocar guarda a de antes e põe a nova` → depois de `trocar(para: B)` o `auth.json` da casa é o de B e o guardado de A é igual byte a byte ao `auth.json` de antes.
  - `trocar para a em uso` → `true`, nada muda.
  - `trocar com auth.json torto` → `.formato`, `auth.json` intacto.
  - `trocar em modo chaveiro` → `.modoChaveiro`; com a linha comentada (`# cli_auth_credentials_store = "keyring"`) → segue.
  - `trocar sem auth.json na casa` → grava o de B.
  - `atualizarGuardado recusa a em uso e a de outra conta`.
  - `nomear repetido entre contas do Codex` → `.repetido`.
- [ ] **Passo 2: ver falhar** — `swift test --filter LojaDoCodexTests` → FAIL.
- [ ] **Passo 3: implementar**.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 4: leitor de cotas do Codex

**Risco:** sim — segredo e rede com token
**Depende de:** Tarefa 2, Tarefa 3
**Arquivos:**
- Criar: `Sources/InariNucleo/LeitorDoCodex.swift`
- (Sem mudar `LeitorDeCotas.swift`, área da INA-F39: o delegado que recusa redirecionamento é um `private final class` próprio em `LeitorDoCodex.swift`.)
- Teste: `Tests/InariNucleoTests/LeitorDoCodexTests.swift`

**Interfaces:**
- Consome: `LojaDoCodex.contas/login/dadosDoLogin/idEmUso/atualizarGuardado`, `cotaDoCodex`, `aplicarRenovacao`, `EnderecosDoCodex`, `Cota`, `ErroDeCota`.
- Produz:
  - `public protocol ClienteDoCodex: Sendable { func uso(token: String, conta: String) async throws -> (status: Int, corpo: Data, retryAfter: String?); func renovar(refreshToken: String) async throws -> (status: Int, corpo: Data) }`
  - `public struct ClienteURLSessionDoCodex: ClienteDoCodex` — sessão efêmera, 15 s, sem cache, `SemRedirecionamento`; `uso` = GET com `Authorization: Bearer`, `ChatGPT-Account-Id`, `User-Agent: Inari`; `renovar` = POST form-urlencoded `grant_type=refresh_token&client_id=<clientId>&refresh_token=<percent-encoded>`.
  - `public actor LeitorDoCodex { public init(loja: LojaDoCodex, cache: URL, http: any ClienteDoCodex, relogio: @escaping @Sendable () -> Date = Date.init); public func cotas() -> [String: Cota]; public func ler(outrasACada: TimeInterval? = nil) async }`
  - Regras de `ler` (as do `LeitorDeCotas.relerTodas`: intervalo das outras, `tentarDepois` em 429 com `Retry-After` 1 s…60 min e padrão 300 s, "o erro não apaga o último uso bom", cache 0600 temporário+rename, `email` vem de `LoginDoCodex.email`). Por conta:
    - sem login → `.venceu`.
    - **em uso**: nunca renova; `expiraEm <= agora` → `.venceu` sem ir à rede; 401 → `.venceu`.
    - **parada**: `expiraEm <= agora + 60 s` ou 401 → renova uma vez; status 200 e `aplicarRenovacao` não nulo → `atualizarGuardado` e repete o `uso` com o token novo; qualquer outra coisa → `.venceu`, guardado intacto.
    - corpo que `cotaDoCodex` não lê → `.formato`; erro de rede ou status fora de 2xx/401/429 → `.rede`.
- [ ] **Passo 1: testes que falham** (cliente falso que conta chamadas e devolve respostas roteirizadas):
  - `lê a em uso e a parada` → duas `Cota` com 5 h e semana; o cache em disco não contém nenhum token.
  - `em uso vencida não renova` → `renovar` 0×, `uso` 0×, `erro == .venceu`.
  - `parada vencida renova e lê` → `renovar` 1×, guardado com o token novo, `uso` chamado com o token novo.
  - `renovação sem refresh_token deixa o guardado` → `erro == .venceu`, arquivo guardado igual ao de antes.
  - `429 guarda tentarDepois` → segunda `ler()` imediata não chama `uso` para essa conta.
  - `outras a cada 300 s` → com `outrasACada: 300`, a parada lida há 10 s não vai à rede; a em uso vai.
- [ ] **Passo 2: ver falhar** — `swift test --filter LeitorDoCodexTests` → FAIL.
- [ ] **Passo 3: implementar**.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift test --filter LeitorDeCotasTests` + `swift build` → PASS.

### Tarefa 5: entrar com outra conta no Codex e contar processos

**Risco:** sim — segredo (o `auth.json` novo passa por pasta temporária)
**Depende de:** Tarefa 3
**Arquivos:**
- Criar: `Sources/InariNucleo/EntradaNoCodex.swift`
- Teste: `Tests/InariNucleoTests/EntradaNoCodexTests.swift`

**Interfaces:**
- Consome: `LojaDoCodex.importar`, `ErroDoCodex`, `criarPastaPrivada`, `executarComPrazo`.
- Produz:
  - `public func acharCodex(casa: URL, path: String?) -> URL?` — primeiro executável entre: cada pasta do `path` + `/codex`; `casa/.nvm/versions/node/*/bin/codex` (versões em ordem `localizedStandardCompare` decrescente); `/opt/homebrew/bin/codex`; `/usr/local/bin/codex`; `casa/.local/bin/codex`; `casa/.bun/bin/codex`.
  - `public func contarProcessosDoCodex(_ saidaDoPs: String) -> Int` — linhas (aparadas) cujo último componente do caminho é exatamente `codex`.
  - `public func processosDoCodexAbertos() async -> Int` — `/bin/ps -axo comm=` por `executarComPrazo` (5 s); falha → 0.
  - `public enum FaseDaEntradaNoCodex: Sendable, Equatable { case abrindo; case esperando(prazo: Date, endereco: URL?) }`
  - `public struct EntradaNoCodex: Sendable { public init(loja: LojaDoCodex, codex: URL, pastaTemporaria: URL); public static let prazo: Duration = .seconds(600); public func entrar(prazo: Duration = Self.prazo, agora: Date = Date(), cancelado: @escaping @Sendable () -> Bool, fase: @escaping @Sendable (FaseDaEntradaNoCodex) -> Void) async throws(ErroDoCodex) -> (id: String, jaExistia: Bool) }`
    - cria `pastaTemporaria/login-<uuid>/` 0700; roda `codex login` (Process próprio) com ambiente só `HOME`, `PATH = <pasta do codex>:/usr/bin:/bin:/usr/sbin:/sbin`, `CODEX_HOME = <temporária>`; lê stdout e stderr em andamento e a primeira URL que começa com `https://auth.openai.com/` vai para `fase(.esperando(prazo:, endereco:))` (antes dela, `.esperando(prazo:, endereco: nil)` logo depois de iniciar); status 0 e `auth.json` na temporária → `loja.importar`. Prazo → `terminate`, `.prazo(minutos: Int(prazo/60))`; `cancelado()` conferido a cada 1 s → `terminate`, `.cancelado`; status ≠ 0 ou sem `auth.json` → `.naoEntrou`; não iniciou → `.semCodex`. **Sempre** apaga a pasta temporária (`defer`).
- [ ] **Passo 1: testes que falham**:
  - `acharCodex` com nvm falso (`v20.1.0/bin/codex` e `v24.3.0/bin/codex` executáveis) e `path` sem codex → o de `v24.3.0`; com `path` contendo um codex → o do `path`.
  - `contarProcessosDoCodex("/x/MacOS/codex\n/usr/bin/codexx\ncodex\n/a/Codex (Aperitif)\n")` → `2`.
  - `entrar` com um `codex` falso (script `#!/bin/sh` que escreve `https://auth.openai.com/oauth/authorize?x=1` em stderr, grava um `auth.json` falso em `$CODEX_HOME` e sai 0) → id importado, `fase` recebeu esse endereço, pasta temporária apagada.
  - script que sai 1 → `.naoEntrou`, pasta apagada; script que dorme 30 s com `prazo: .seconds(1)` → `.prazo`.
- [ ] **Passo 2: ver falhar** — `swift test --filter EntradaNoCodexTests` → FAIL.
- [ ] **Passo 3: implementar**.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS.

### Tarefa 6: a aba Contas com os dois produtos

**Risco:** não (tela; a parte de segredo está no núcleo)
**Depende de:** Tarefas 1–5
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/Telas/ContasView.swift`

**Interfaces:**
- Consome: tudo acima.
- No `ModeloDeContas`:
  - `lojaDoCodex = LojaDoCodex(raiz: LojaDoCodex.raizPadrao, casaDoCodex: LojaDoCodex.casaPadrao)`, `leitorDoCodex = LeitorDoCodex(loja:, cache: LojaDoCodex.cachePadrao, http: ClienteURLSessionDoCodex())`.
  - O laço lê o Codex a cada volta (`ler(outrasACada: 300)`; a primeira leitura com `nil`), **independente** da chave do Claude; o gesto "Ler agora/Ler cotas" também relê o Codex (`ler()`).
  - `montarLinhas`: `linhas = linhasDeConta(contasClaude + lojaDoCodex.contas(), cotas: cotasClaude.merging(cotasCodex) { a, _ in a })`. Sem as contas do Claude (`loja.contas()` falha), segue só com as do Codex. Tudo que hoje usa `linhas.first(where: \.ativa)`/`contas.first(where: \.ativa)` (aviso, `cotaPerto`, `pedirAdicionar`) passa a filtrar `produto == .claude`; a sugestão some quando a conta em uso **do produto da sugestão** muda; dois `VigiaDeTroca` (um por produto, `avaliar(…, produto:)`), o cartão novo substitui o antigo.
  - `PedidoDeTroca` ganha `produto: Produto`. `pedirTroca(id)` de linha `.codex`: confere `processosDoCodexAbertos()` fora do `MainActor` e monta a confirmação com o texto "O Codex passa a usar a conta \(nome). " + (`n == 0` ? "Nenhum processo do Codex está aberto." : "\(n) processo(s) do Codex aberto(s) podem seguir na conta antiga até serem reabertos."). Para isso `ConfirmacaoDeTroca` não serve (texto do Claude): use `confirmacaoDoCodex: String?` no `PedidoDeTroca` e a mesma trava de 0,5 s (`abertaEm`).
  - `confirmarTroca` com `.codex` → `lojaDoCodex.trocar(para:agora:)` fora do `MainActor`; mensagem "Codex agora na conta \(nome)." (já em uso: "Essa conta do Codex já está em uso.") ou `ErroDoCodex.mensagem`; depois `atualizarLista()` e `leitorDoCodex.ler()`.
  - Adicionar do Codex: `pedirAdicionarCodex()` abre a confirmação "O Inari abre o navegador para entrar na OpenAI. Entre com a outra conta (saia da atual no navegador, se preciso) em até 10 min. A conta em uso no Codex não muda."; `confirmarAdicionarCodex(agora:)` acha o `codex` (`acharCodex(casa:, path: ProcessInfo.processInfo.environment["PATH"])`; `nil` → `ErroDoCodex.semCodex.mensagem`) e roda `EntradaNoCodex(loja:, codex:, pastaTemporaria: LojaDoCodex.raizPadrao.appending(path: "tmp"))` fora do `MainActor`; `faseDoCodex: FaseDaEntradaNoCodex?`; `cancelarAdicionarCodex()` liga uma `Bandeira`. Fim: "Conta do Codex adicionada. Agora dê um nome a ela." (abre "Dar nome" nela) ou, com `jaExistia`, "Essa conta do Codex já estava na lista; o login dela foi atualizado."; erro → `ErroDoCodex.mensagem`. `ocupado` inclui `faseDoCodex != nil`.
  - `editarNome`/`salvarNome` roteiam pelo `produto` da linha (`lojaDoCodex.nomear` para `.codex`).
- Na `ContasView`: um bloco por produto com título pequeno ("Claude", "Codex", fonte 11, `Paleta.secundario`) acima do cartão de linhas; bloco do Codex vazio: "Nenhuma conta do Codex. Entre no Codex ou adicione uma."; botão "Adicionar conta do Codex" abaixo do bloco do Codex, com a caixa de confirmação dele (botão "Abrir o navegador"); durante `.esperando`: "Entre com a outra conta no navegador até HH:mm." + "Abrir de novo" (`NSWorkspace.shared.open(endereco)`, só com endereço) + "Cancelar". A caixa de troca de uma linha Codex mostra `confirmacaoDoCodex` e o botão "Trocar a conta do Codex" (`BotaoCheio` com fundo `Paleta.laranja`: nada fecha). "Trocando…" do Claude só aparece em troca do Claude.

- [ ] **Passo 1: `swift build`** → 0 erros.
- [ ] **Passo 2: `swift test --filter "ApresentacaoDeContasTests|TrocaSugeridaTests|PilulaFechadaTests"`** → PASS.
- [ ] **Passo 3: prova real (pela dona)** — `scripts/montar-app.sh`, abrir o build, a aba Contas mostra a conta do Codex em uso com 5 h e semana.

## Ondas

- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3
- Onda 3: Tarefas 4, 5
- Onda 4: Tarefa 6
- Depois: ADR (dona), revisão pelo `orquestracao:revisor` (Tarefas 2–5), gate.

## Andamento

- Tarefa 1: feita (onda 1, commit 4082594, `swift test --filter "ApresentacaoDeContasTests|TrocaSugeridaTests|ProdutoNasLinhasTests"` → 77 passando com a T2)
- Tarefa 2: feita (onda 1, commit ec95238, `swift test --filter AutenticacaoDoCodexTests` → 12 passando; `swift build` ok)
- Decisão: não tocar em `Caminhos.swift` (INA-F38) nem em `LeitorDeCotas.swift` (INA-F39), que entraram na área de outros itens — caminhos em `LojaDoCodex` e delegado sem redirecionamento próprio no `LeitorDoCodex` — custo: ~10 linhas repetidas.
- Tarefa 3: feita (onda 2, commit 743c1f6, `swift test --filter LojaDoCodexTests` → 12 passando; `swift build` ok)
- Decisão: a conta guardada só aparece em `contas()` se estiver no `estado.json`; `atualizarGuardado` exige guardado existente — consistente com a `LojaDeContas` — custo: nenhum aparente.
- Decisão: enum `Produto` movido para `Sources/InariNucleo/Produto.swift` (commit e9a8e9b), a pedido da orquestradora, para a INA-F41 usar o mesmo arquivo — custo: nenhum.
- Tarefa 4: feita (onda 3, commit 816905c, `swift test --filter LeitorDoCodexTests` → 12 passando; `LeitorDeCotasTests` → 33 passando)
- Tarefa 5: feita (onda 3, commit 332e5c8, `swift test --filter EntradaNoCodexTests` → 7 passando em 1 s; vermelho só de compilação)
- Decisão: conta parada que recebe 401 sem ter renovado renova uma vez e repete; espera do `codex login` confere a cada 0,2 s e usa `exec` nos scripts de teste — custo: nenhum.
- Conferência da onda 3: `swift build` ok; 8 suítes afetadas → 141 passando.
- Tarefa 6: feita (onda 4, commit 57db228, `swift build` ok; `swift test --filter "ApresentacaoDeContasTests|TrocaSugeridaTests|PilulaFechadaTests"` → 66 passando). A dica da pílula ganha a linha do Codex sem mexer em `ModeloDoApp.swift` (ele já passa todas as linhas à `cotaDaBarra`).
- Gate antes da revisão: `swift test` → 650 passando; `swift build` e `scripts/montar-app.sh` ok.
- Prova real: build aberto leu a conta atual do Codex — `cotas-codex.json` (0600, sem token) com 5 h 11% e semana 18%. A tela não foi vista por automação (o Inari não aparece para o controle de apps).
- Revisão (`orquestracao:revisor`, Tarefas 1–5): corrigir antes — Importante 1 (corrida renovação × troca podia queimar o refresh_token da conta que entra em uso) e Importante 2 (troca sem `auth.json` gravava; modo `auto` passava).
- Decisão: `cli_auth_credentials_store` medido no binário 0.167 (padrão `"file"`, existe `"auto"`); só `file`/ausente no nível de cima conta como modo arquivo; troca sem `auth.json` recusa com `semLogin` (o foco de revisão 4 vence a linha da Tarefa 3) — custo: quem deu `codex logout` entra uma vez pelo Codex antes de trocar.
- Decisão: junto da correção entram os Menores 1 (401 depois de renovar não renova de novo; espera 1 h) e 4 (guardado relido dentro da trava), por estarem nas mesmas linhas — custo: nenhum.
- Menor (adiado): `codex login` sem SIGKILL nem checagem de `Task.isCancelled`; `tmp/login-*` não limpo na abertura.
- Menor (adiado): `estado.json` gravado sem trava; temporário de nome fixo em `escreverAtomico`.
- Menor (adiado): sessão HTTP sem `httpCookieStorage = nil`; conjunto ASCII explícito no percent-encoding.
- Menor (adiado): `LoginDoCodex` sem `customMirror` (dump mostra tokens).
- Menor (adiado): `CODEX_HOME` do shell não chega ao app gráfico; `ler()` logo após a troca pode ser descartado pela trava `lendo` (acerta na volta seguinte, até 60 s).
- Correção da revisão: commit c31ba35; `swift test` → 655 passando, `swift build` ok. `atualizarGuardado` virou `renovarGuardado` (trava presa durante a rede, espera de 20 s).
- Decisão: no rebase sobre a INA-F39, o pedido de permissão da chave passa a contar só linhas do Claude (antes `!linhas.isEmpty`, que com contas do Codex pediria a chave do Claude sem precisar) — custo: nenhum. Depois do rebase: `swift test` → 697 passando; `swift build` ok.
