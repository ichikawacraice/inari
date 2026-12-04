# Inari v1, plano 2 de 4: Contas — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

## Desenho

Vem do desenho aprovado da v1 (INA-Q1), em `docs/planos/2026-12-03-inari-v1.md` (`### Objetivos` item 2, `### A janela` linha "Contas", `### Abordagens consideradas` → "Onde fica a lógica de contas", abordagem C). Este plano só fixa o que aquele desenho deixou aberto:

- **Entrega:** (a) cota de 5 h e semanal de todas as contas, com hora da leitura, "Sem leitura" com a idade quando falha, 0% como número; (b) trocar de conta em um clique, avisando que o app do Claude fecha e reabre e listando as conversas no meio de um turno; (c) aviso antes de a cota acabar.
- **Fora deste plano** (ficam na página de contas do plugin até o plano 4): adicionar conta, dar nome, sincronizar lista sem trocar, enxugar listas, importar do kit. Sem eles não há paridade; o `contas` não se aposenta ao fim deste plano.
- **Referência** (só leitura, nada se altera lá): `~/Developer/Projects/claude-plugins/ichikawa-plugins/plugins/contas/src/` — `painel/uso.mjs` (cotas), `troca/app-do-claude.mjs`, `troca/perfis.mjs`, `troca/troca.mjs`, `troca/conversas.mjs` e os testes ao lado. A lógica é reescrita em Swift no `InariNucleo`; o Inari não chama Node nem o plugin.
- **Onde ficam os logins guardados:** a mesma pasta e o mesmo formato que a página usa hoje, `~/.claude-account-switcher/` (formato do Claude Account Switcher, de onde o plugin veio). Ver Decisões assumidas 1 e o ADR da Tarefa 9.

---

**Objetivo:** a aba Contas mostra a cota de todas as contas, troca de conta em um clique com confirmação e avisa antes de a cota da conta ativa acabar.
**Arquitetura:** toda a lógica no `InariNucleo`, testada com pastas temporárias e falsos injetados (rede, Keychain, controle do app). O app ganha um `ModeloDeContas` (`@Observable`) e a `ContasView`. A troca roda no processo do Inari (ele não descende do app do Claude), com trava compartilhada com a página.
**Stack:** Swift 6.1, SwiftPM, Swift Testing, macOS 15+, `CommonCrypto` e `Foundation` do sistema; sem dependência externa.
**Branch:** `feat/contas` a partir de `origin/develop` (`ichikawacraice/inari`); PR para `develop`, squash pela dona com o gate verde local (sem CI).
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`.

## Restrições globais

- Herda as restrições globais do plano 1 (macOS 15, Swift 6 estrito, sem Xcode, sem dependência externa, PT-BR na interface, identificadores em português sem acento, sem `print` de depuração, commit `tipo: descrição`).
- **Nenhum teste toca o real:** `~/Library/Application Support/Claude/`, `~/.claude-account-switcher/`, `~/.claude/projects` e o Keychain só entram por caminho/objeto injetado; os testes usam `FileManager.default.temporaryDirectory` + UUID e apagam ao fim. Nenhum teste instancia `ControleRealDoApp` nem `SenhaPorSecurity` executando de verdade (eles fecham o Claude e abrem o aviso do Keychain).
- **Segredo só em memória:** senha do Keychain, chave derivada e token nunca vão a arquivo, log, `Error`/mensagem, `description` ou cache. A senha sai de escopo logo depois de virar chave; a chave é `[UInt8]` zerada ao descartar. Erros carregam só código (`enum`), nunca o valor.
- Rede: só `GET https://api.anthropic.com/api/oauth/usage` e `GET https://api.anthropic.com/api/oauth/profile`, cabeçalhos `Authorization: Bearer <token>` e `anthropic-beta: oauth-2025-04-20`, prazo 15 s, sem seguir redirecionamento. Nada de prompt ao Claude para medir cota.
- O Inari não lê nem grava em `~/.claude/ichikawa` e não lê `uso.json`/`ultima-acao.json` da pasta de logins (o cache de cotas é dele).
- Arquivos gravados nas pastas de logins: temporário + `rename`, `0600`; pastas `0700`.
- Pasta de dados do app do Claude: `~/Library/Application Support/Claude/`. Cookies: `Network/Cookies` e `Network/Cookies-journal` se `Network/` existe, senão `Cookies` e `Cookies-journal` na raiz (hoje: na raiz). Chaves do login no `config.json`: `oauth:tokenCache`, `oauth:tokenCacheV2`, `lastKnownAccountUuid`.
- `config.json` do app e o `config.json` de cada login: JSON com tabulação, sem `\n` final. Se reler e re-serializar não der o texto idêntico, **recusa sem gravar nada** (o app mudou o formato).

## Foco de revisão

1. O app do Claude não fecha (ou não reabre) no meio da troca → não fecha: nada é gravado e o erro diz "o Claude não fechou"; não reabre depois de gravar: erro "a mudança foi feita, mas não consegui abrir o Claude; abra-o à mão" e o backup **não** é restaurado (teste na Tarefa 8).
2. Falha no meio da gravação (restaurar o login de destino lança) → o backup volta `config.json` e cookies exatamente como estavam e o app reabre na conta de antes (teste na Tarefa 8).
3. Página de contas trocando ao mesmo tempo (trava `troca.lock` com pid vivo de outro processo) → o Inari recusa com "outra troca está em andamento" sem fechar o app; trava de pid morto é retomada (teste na Tarefa 8).
4. A chave do Keychain não abre o login de nenhuma conta (senha errada ou trocada) → chave descartada, cache intacto, botão "Ler cotas" volta; uma conta com login torto não derruba as outras (teste na Tarefa 4).
5. Clique em Trocar por engano → nada acontece sem um segundo clique num botão vermelho, distinto e afastado do Cancelar, que só aceita clique 500 ms depois de aparecer (teste da regra na Tarefa 5, tela na Tarefa 9).

## Decisões assumidas

1. **Logins na pasta da página (`~/.claude-account-switcher/`), não numa cópia do Inari.** *Assumida, a confirmar.* Motivo: com duas pastas, cada troca feita por uma deixa o login guardado da outra velho (o token gira) e a página deixa de servir de reserva. A pasta é o formato do Claude Account Switcher, não do ichikawa-plugins; o caminho é injetável. Custo se errado: no plano 4, mover a pasta para `~/Library/Application Support/Inari/` com uma cópia única.
2. **Aviso de cota a 90%** da janela de 5 h ou da semanal, **só da conta ativa**, uma vez por janela (identificada pelo `resets_at`). *Assumida.* Custo: uma constante.
3. **A senha do Keychain é pedida por gesto** ("Ler cotas"), uma vez por execução do Inari, pelo `/usr/bin/security` (o aviso do macOS é do `security`; o operador clica **Permitir**, não Permitir Sempre). Com a chave na memória, relê sozinho a cada 5 min e depois de cada troca. Sem chave, a tela mostra o último cache com a idade. *Assumida.* Custo: um clique por abertura do Inari.
4. **Troca no processo do Inari**, sem processo solto. *Assumida.* O Inari é aberto pelo `launchd`, não pelo app do Claude, então fechar o Claude não o mata.
5. A troca **copia a lista de conversas** e **marca a retomada** das cortadas, como a página. *Assumida*: sem isso a conta nova abriria sem as conversas das outras.

---

### Tarefa 1: JSON com ordem preservada

**Risco:** sim — é por ele que se grava o `config.json` do app (dado que não volta).
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/JSONOrdenado.swift`
- Teste: `Tests/InariNucleoTests/JSONOrdenadoTests.swift`

**Interfaces:**
- Produz:
  - `public indirect enum JSONOrdenado: Sendable, Equatable { case nulo, booleano(Bool), numero(String) /* texto original */, texto(String), lista([JSONOrdenado]), objeto([(String, JSONOrdenado)]) }` (implementar `Equatable` à mão por causa da tupla).
  - `public static func ler(_ texto: String) throws(ErroDeJSON) -> JSONOrdenado` — parser próprio (não `JSONSerialization`, que perde a ordem e reescreve números).
  - `public enum Recuo: Sendable { case tabulacao, espacos(Int), compacto }`; `public func texto(recuo: Recuo) -> String` — igual ao `JSON.stringify(v, null, recuo)` do JavaScript: `": "` com recuo e `":"` compacto, objeto/lista vazios como `{}`/`[]`, escapes `\"` `\\` `\b` `\f` `\n` `\r` `\t` e `\u00XX` minúsculo para os outros controles, `/` e não-ASCII sem escape, número com o texto original.
  - `public static func lerConferido(_ texto: String, recuo: Recuo) throws(ErroDeJSON) -> [(String, JSONOrdenado)]` — exige objeto e que `texto(recuo:)` reproduza o original byte a byte; senão `.formatoDesconhecido`.
  - Acesso de objeto: `subscript(chave: String) -> JSONOrdenado?`; `mutating func definir(_ chave: String, _ valor: JSONOrdenado)` (substitui no lugar; se não existe, acrescenta ao fim); `mutating func remover(_ chave: String)`; `var comoTexto: String?`, `var comoNumero: Double?`.
  - `public enum ErroDeJSON: Error, Equatable { case invalido, naoEObjeto, formatoDesconhecido }` (sem trecho do texto: pode ser segredo).
  - `public static func detectarRecuo(_ texto: String) -> Recuo` — o primeiro dos três que reproduz o texto; sem nenhum, `.tabulacao`.

- [x] **Passo 1: testes que falham** — `ida e volta idêntica` com um objeto de 6 chaves fora de ordem alfabética, aninhado, com `"a\tb"`, `"ç✓"`, `"\u0001"`, `1.5`, `-0`, `1e+21`, `true`, `null`, `[]`, `{}` → `texto(recuo: .tabulacao) == original`; `definir troca no lugar e acrescenta ao fim` (ordem das chaves conferida); `remover`; `lerConferido recusa 2 espaços quando se pede tabulação` → `.formatoDesconhecido`; `lerConferido recusa \n final`; `ler recusa JSON inválido` (`{"a":}`, `{"a":1,}`, texto com lixo depois) → `.invalido`; `lerConferido recusa lista` → `.naoEObjeto`; `detectarRecuo` para os três formatos; `escape \/ na entrada não é reproduzido` → `lerConferido` recusa (o JS não gera `\/`).
- [x] **Passo 2: ver falhar** — `swift test --filter JSONOrdenadoTests` → FAIL, `JSONOrdenado` não existe.
- [x] **Passo 3: implementar** em `JSONOrdenado.swift` — parser recursivo sobre `String.UTF8View` (inteiro com `\uXXXX` e pares substitutos), número guardado como o texto do token validado pela gramática JSON.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: JSON com ordem preservada para o config do app`

### Tarefa 2: chave do Keychain, decifrar e token

**Risco:** sim — segredo (senha do Keychain, chave e token).
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/Cofre.swift`
- Teste: `Tests/InariNucleoTests/CofreTests.swift`

**Interfaces:**
- Produz:
  - `public struct ChaveDoApp: Sendable { public init(senha: String); public mutating func descartar(); public var vazia: Bool }` — PBKDF2-HMAC-SHA1(senha, `"saltysalt"`, 1003 voltas, 16 bytes) por `CCKeyDerivationPBKDF`. Sem `CustomStringConvertible` que mostre bytes (`description` = `"ChaveDoApp(…)"`).
  - `public func decifrar(_ base64: String, com chave: ChaveDoApp) throws(ErroDoCofre) -> String` — base64 → exige prefixo `v10` e mais de 3 bytes → AES-128-CBC, IV de 16 espaços (`0x20`), PKCS7, por `CCCrypt` → UTF-8.
  - `public func tokenDaConta(_ cache: JSONOrdenado, conta: String, agora: Date) -> String?` — entre as chaves que começam por `"acct:<conta>|"` com valor objeto, `token` texto não vazio, `expiresAt` número (ms) maior que `agora`, e escopo `user:profile` (na própria chave, ou em `scopes` lista, ou em `scope` texto separado por espaço/vírgula), devolve o de maior `expiresAt`.
  - `public protocol FonteDaSenha: Sendable { func lerSenha() async throws(ErroDoCofre) -> String }`
  - `public struct SenhaPorSecurity: FonteDaSenha` — `Process` com `/usr/bin/security find-generic-password -w -s "Claude Safe Storage"`, sem shell, prazo 60 s (passou: `terminate()` e `.semResposta`), saída ≠ 0 → `.negou`, executável ausente → `.semSecurity`; tira um `\n` final; stderr descartado.
  - `public enum ErroDoCofre: Error, Equatable { case naoDecifrou, negou, semResposta, semSecurity }`

- [x] **Passo 1: testes que falham** — `chave conhecida`: `ChaveDoApp(senha: "peanuts")` cifra/decifra um vetor gerado no teste com `CCCrypt` (o teste cifra `"{\"x\":1}"`, prefixa `v10`, base64) → `decifrar` devolve o texto; `prefixo errado` (`v11…`) → `.naoDecifrou`; `base64 inválido` → `.naoDecifrou`; `chave errada` → `.naoDecifrou`; `tokenDaConta` com as cinco entradas do teste do plugin (`painel/test/uso.test.mjs:99-112`: curto, longo, vencido, sem escopo, de outra conta) → `"longo"`; token vazio → `nil`; escopo em `scopes: ["user:profile"]` vale; `chave descartada fica vazia`; `String(describing: chave)` não contém nenhum byte da chave em hexa nem a senha. **Não** há teste que rode o `security` de verdade.
- [x] **Passo 2: ver falhar** — `swift test --filter CofreTests` → FAIL.
- [x] **Passo 3: implementar** em `Cofre.swift` (`import CommonCrypto`).
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: chave do Keychain, decifrar login e token da conta`

### Tarefa 3: pasta do app e logins guardados (só leitura)

**Risco:** não — só lê; nada decifra.
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/PastaDoApp.swift`, `Sources/InariNucleo/LojaDeContas.swift`
- Teste: `Tests/InariNucleoTests/LojaDeContasTests.swift`

**Interfaces:**
- Consome: `JSONOrdenado.lerConferido`, `ler`.
- Produz:
  - `public struct PastaDoApp: Sendable { public static let padrao: URL /* ~/Library/Application Support/Claude */; public init(raiz: URL); public var config: URL; public var sessoes: URL /* claude-code-sessions */; public var cookies: [URL]; public func lerConfig() throws(ErroDaPasta) -> [(String, JSONOrdenado)]; public func contaAtiva() throws(ErroDaPasta) -> String? }` — `contaAtiva`: `nil` sem `oauth:tokenCacheV2` ou com `lastKnownAccountUuid` ausente/vazio; uuid fora de `^[A-Za-z0-9][A-Za-z0-9_-]*$` → `.idInseguro`.
  - `public static let chavesDoLogin = ["oauth:tokenCache", "oauth:tokenCacheV2", "lastKnownAccountUuid"]` (em `PastaDoApp`).
  - `public enum ErroDaPasta: Error, Equatable { case semConfig, formato, idInseguro }`
  - `public struct ContaGuardada: Sendable, Equatable, Identifiable { public var id: String /* uuid */; public var nome: String; public var salva: Bool; public var ativa: Bool }`
  - `public struct LojaDeContas: Sendable { public static let padrao: URL /* ~/.claude-account-switcher */; public init(raiz: URL, app: PastaDoApp); public func contas() throws(ErroDaPasta) -> [ContaGuardada]; public func perfil(_ id: String) -> URL /* contas/<id> */; public func configDoPerfil(_ id: String) throws(ErroDaPasta) -> [(String, JSONOrdenado)] }` — `contas()` lê `estado.json` (`{"contas": {uuid: {"nome", "salvoEm"}}, "ativa"}`; ausente ou torto = vazio; uuid inseguro descartado), `nome` = `nome` ou os 8 primeiros do uuid, `salva` = existe `contas/<id>/config.json`, `ativa` vem de `app.contaAtiva()`; ativa fora do `estado.json` entra com `salva: false`.
  - `public static func idSeguro(_ id: String) -> Bool` (em `LojaDeContas`).

- [x] **Passo 1: testes que falham** (pastas temporárias montadas pelo teste) — `config.json com tabulação lê a ativa`; `sem oauth:tokenCacheV2 não há ativa`; `config com 2 espaços` → `.formato`; `uuid ../x` → `.idInseguro`; `cookies na raiz sem Network/` e `cookies em Network/ quando existe`; `contas lista as do estado com nome e salva`; `ativa fora do estado entra sem login`; `estado.json torto → lista vazia sem erro`; `uuid inseguro no estado é descartado`.
- [x] **Passo 2: ver falhar** — `swift test --filter LojaDeContasTests` → FAIL.
- [x] **Passo 3: implementar** nos dois arquivos.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: leitura da pasta do app e dos logins guardados`

### Tarefa 4: leitor de cotas

**Risco:** sim — usa a chave e o token (segredo) e fala com a API.
**Depende de:** Tarefas 2, 3
**Arquivos:**
- Criar: `Sources/InariNucleo/Cotas.swift` (tipos e leitura do corpo), `Sources/InariNucleo/LeitorDeCotas.swift` (o ator)
- Teste: `Tests/InariNucleoTests/LeitorDeCotasTests.swift`

**Interfaces:**
- Consome: `ChaveDoApp`, `decifrar`, `tokenDaConta`, `FonteDaSenha`, `ErroDoCofre`, `LojaDeContas`, `PastaDoApp`, `ContaGuardada`.
- Produz:
  - `public struct Janela: Sendable, Equatable, Codable { public var uso: Double /* 0–100 */; public var renovaEm: Date? }`
  - `public enum ErroDeCota: String, Sendable, Codable { case venceu, limite, rede, formato }`
  - `public struct Cota: Sendable, Equatable, Codable { public var cincoHoras: Janela? /* nil = plano sem janela de 5 h */; public var semana: Janela?; public var lidaEm: Date?; public var erro: ErroDeCota?; public var email: String?; public var tentarDepois: Date? }` — o erro **não apaga** o último uso bom: `cincoHoras`, `semana` e `lidaEm` ficam da última leitura certa.
  - `public func cotaDoCorpo(_ corpo: Data, lidaEm: Date) -> (cincoHoras: Janela?, semana: Janela)?` — exige `seven_day.utilization` numérico; `five_hour` nulo, ausente ou com `utilization` nulo = sem janela; `five_hour` com `utilization` não numérico (inclusive texto `"51"`) = `nil` (formato). `resets_at` ISO-8601 com fração.
  - `public protocol ClienteHTTP: Sendable { func get(_ url: URL, token: String) async throws -> (status: Int, corpo: Data, retryAfter: String?) }`; `public struct ClienteURLSession: ClienteHTTP` (cabeçalhos e prazo das Restrições globais; redirecionamento recusado por delegate).
  - `public enum EstadoDaChave: Sendable, Equatable { case sem, lendo, pronta, negada(ErroDoCofre) }`
  - `public enum DesfechoDaLeitura: Sendable, Equatable { case lidas, ocupado, semChave, chaveNaoServe, negada(ErroDoCofre) }`
  - `public actor LeitorDeCotas { public init(loja: LojaDeContas, cache: URL, senha: any FonteDaSenha, http: any ClienteHTTP, relogio: @escaping @Sendable () -> Date = Date.init); public var estadoDaChave: EstadoDaChave; public func cotas() -> [String: Cota] /* do cache em disco + memória */; public func lerComGesto() async -> DesfechoDaLeitura /* pede a senha se falta */; public func reler() async -> DesfechoDaLeitura /* só com chave pronta; sem chave: .semChave */; public func esquecerChave() }`
- Regras (portadas de `uso.mjs`):
  - Contas lidas: `salva || ativa`. Login da ativa vem do `config.json` do app; das outras, de `contas/<id>/config.json`. Sem `oauth:tokenCacheV2` → `.venceu` sem culpar a chave; texto que não decifra ou não é JSON → `.venceu` e conta como "chave ruim".
  - Se **todas** as contas tentadas deram "chave ruim": chave descartada (`descartar()`), estado `.sem`, cache intacto, desfecho `.chaveNaoServe`.
  - HTTP 401 → `.venceu`; 429 → `.limite` e `tentarDepois` = agora + `Retry-After` (segundos ou data HTTP; sem cabeçalho 5 min; entre 1 s e 60 min), e a conta não é relida antes disso; outro não-2xx ou erro de rede → `.rede`; corpo sem JSON ou fora do formato → `.formato`.
  - E-mail: na mesma volta, só para conta ainda sem e-mail no cache, `GET /api/oauth/profile` → `account.email` se `account.uuid` ausente ou igual ao uuid da conta; e-mail válido = até 254 caracteres, um `@`, sem espaço nem controle; falha = sem e-mail, sem erro.
  - Uma leitura por vez: segunda chamada durante outra → `.ocupado`.
  - Cache em `cache` (`~/Library/Application Support/Inari/cotas.json` no app): `[uuid: Cota]` em JSON, `0600`, temporário + `rename`; só números, datas, código de erro e e-mail. Cache ausente ou torto = vazio.
  - Senha: `lerSenha()` lança → estado `.negada(motivo)`, desfecho `.negada(motivo)`; senha vazia = `.negou`.

- [x] **Passo 1: testes que falham** (falsos: `FonteDaSenha` que devolve `"peanuts"` e conta chamadas, ou lança; `ClienteHTTP` com respostas por token; logins montados cifrando com `ChaveDoApp(senha: "peanuts")`) — `lê 5 h e semana de duas contas e grava o cache`; `0% é número` (`utilization: 0` → `uso == 0`, `erro == nil`); `plano sem janela de 5 h` (`five_hour: null` → `cincoHoras == nil`, `semana` lida); `"51" em texto é formato`; `401 vira venceu e mantém o uso anterior e a lidaEm anterior`; `429 com Retry-After 120 marca tentarDepois e a releitura seguinte não chama a rede para essa conta`; `chave que não abre nenhuma conta é descartada e o cache fica igual` (`estadoDaChave == .sem`, desfecho `.chaveNaoServe`); `uma conta com login torto não derruba a outra`; `senha negada → .negada(.negou)` e nenhuma chamada de rede; `pede a senha uma vez só` (dois `lerComGesto` seguidos → 1 chamada à fonte); `reler sem chave → .semChave`; `duas leituras ao mesmo tempo → uma .ocupado`; `e-mail do perfil de outra conta não vale`; `cache não contém o token` (o texto do arquivo não contém o token nem `"oauth"`).
- [x] **Passo 2: ver falhar** — `swift test --filter LeitorDeCotasTests` → FAIL.
- [x] **Passo 3: implementar** `Cotas.swift` e `LeitorDeCotas.swift`.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: leitor de cotas das contas`

### Tarefa 5: o que a aba mostra, aviso de cota e confirmação

**Risco:** não — regras puras de apresentação.
**Depende de:** Tarefa 4
**Arquivos:**
- Criar: `Sources/InariNucleo/ApresentacaoDeContas.swift`
- Mudar: `Sources/InariNucleo/Reacao.swift` (tristeza na base do humor)
- Teste: `Tests/InariNucleoTests/ApresentacaoDeContasTests.swift`, `Tests/InariNucleoTests/ReacaoTests.swift`

**Interfaces:**
- Consome: `ContaGuardada`, `Cota`, `Janela`, `ErroDeCota`.
- Produz:
  - `public struct LinhaDeConta: Sendable, Equatable, Identifiable { public var id: String; public var nome: String; public var ativa: Bool; public var podeTrocar: Bool /* salva && !ativa */; public var cincoHoras: String; public var semana: String; public var leitura: String; public var semLeitura: Bool }`
  - `public func linhasDeConta(_ contas: [ContaGuardada], cotas: [String: Cota], agora: Date, fuso: TimeZone = .current) -> [LinhaDeConta]`
    - Ordem: ativa primeiro; depois pela `semana.renovaEm` mais cedo; semana já renovada (`renovaEm <= agora`), sem data ou sem cota vão ao fim; empate pelo nome (`localizedStandardCompare`).
    - `nome`: o `nome` da conta se não for o começo do uuid; senão o e-mail da cota; senão o começo do uuid.
    - Janela: `"5 h 11% · renova 15:30"` (renova hoje) ou `"Semana 60% · renova sáb 01:00"` (outro dia; dia da semana abreviado em PT-BR, sem ponto); uso arredondado ao inteiro; `0` sai `"0%"`; sem janela de 5 h: `"5 h —"`; sem cota nenhuma: `"5 h ?"` / `"Semana ?"`.
    - `leitura`: sem erro → `"lida às 17:22"` (hoje) ou `"lida em 02/12 17:22"`; com erro ou nunca lida → `semLeitura = true` e `"Sem leitura · última há 2 h"` (idade em `min`/`h`/`d`, arredondada para baixo; menos de 1 min = `"agora"`), `"Sem leitura · nunca lida"`; o motivo vem depois: `venceu` → `" (login vencido)"`, `limite` → `" (limite da API, tenta às 17:30)"`, `rede` → `" (sem rede)"`, `formato` → `" (resposta desconhecida)"`.
  - `public struct VigiaDeCotas: Sendable { public static let limiar = 90.0; public init(); public mutating func avaliar(conta: String, cota: Cota?) -> AvisoDeCota? }` e `public struct AvisoDeCota: Sendable, Equatable { public var conta: String; public var janela: String /* "5 h" ou "semana" */; public var uso: Double; public var renovaEm: Date? }` — avisa quando a janela da conta ativa chega a `>= limiar`, uma vez por (conta, janela, `renovaEm`); a 5 h tem prioridade quando as duas cruzam juntas; leitura com erro não avisa.
  - `public func textoDoAviso(_ a: AvisoDeCota, nome: String, agora: Date, fuso: TimeZone = .current) -> String` → `"Cota de 5 h da conta <nome> em 92% · renova 15:30"`.
  - `public struct ConfirmacaoDeTroca: Sendable, Equatable { public var destino: String /* nome */; public var conversasEmTurno: [String] /* títulos */; public var abertaEm: Date; public func aceitaConfirmar(agora: Date) -> Bool /* agora - abertaEm >= 0.5 */; public var texto: String }` — `texto`: `"O app do Claude vai fechar e abrir de novo na conta <destino>."` + com conversas: `" <n> conversa(s) no meio de um turno serão retomadas: <títulos separados por vírgula>."`; sem: `" Nenhuma conversa está no meio de um turno."`
  - Em `HumorDaRaposinha`: `public mutating func cotaMudou(perto: Bool)` — a base vira `.ouvindo` se há pendência, senão `.triste` se `perto`, senão `.repouso` (mesma regra de "só troca a atual se estava na base").

- [x] **Passo 1: testes que falham** — ordem com 4 contas (ativa, renova amanhã, renova em 3 dias, semana sem data) e empate por nome; `0% sai 0%`; `sem janela de 5 h sai "5 h —"`; `renova hoje vs outro dia` com `fuso = America/Sao_Paulo` e datas fixas; `nome cai para o e-mail quando o nome é o começo do uuid`; `erro rede com leitura de 2 h atrás → "Sem leitura · última há 2 h (sem rede)"`; `nunca lida`; `vigia avisa a 90 e não repete`; `vigia avisa de novo depois de a janela renovar` (outro `renovaEm`); `vigia não avisa conta com erro`; `aceitaConfirmar falso a 0,4 s e verdadeiro a 0,5 s`; `texto da confirmação com 2 conversas e com nenhuma`; em `ReacaoTests`: `cota perto põe triste na base sem pendência` e `pendência vence a tristeza`.
- [x] **Passo 2: ver falhar** — `swift test --filter "ApresentacaoDeContasTests|ReacaoTests"` → FAIL.
- [x] **Passo 3: implementar**.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: linhas da aba Contas, aviso de cota e confirmação de troca`

### Tarefa 6: aba Contas no app (leitura) e aviso no balão

**Risco:** não — casca de tela sobre o núcleo.
**Depende de:** Tarefa 5
**Arquivos:**
- Criar: `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/Telas/ContasView.swift`
- Mudar: `Sources/Inari/ModeloDoApp.swift` (guarda `contas: ModeloDeContas`, liga a tristeza), `Sources/Inari/Telas/PainelView.swift` (troca o "Em breve"), `Sources/Inari/JanelaBalao.swift` (aviso de cota), `Sources/InariNucleo/Caminhos.swift` (`cacheDeCotas`)

**Interfaces:**
- Consome: `LeitorDeCotas`, `LojaDeContas`, `PastaDoApp`, `linhasDeConta`, `VigiaDeCotas`, `textoDoAviso`, `HumorDaRaposinha.cotaMudou(perto:)`.
- Produz:
  - `Caminhos.cacheDeCotas` = `pastaDeDados/cotas.json`.
  - `@MainActor @Observable final class ModeloDeContas { var linhas: [LinhaDeConta]; var estadoDaChave: EstadoDaChave; var lendo: Bool; var mensagem: String?; var aviso: String?; func iniciar(); func lerCotas() /* gesto */; func atualizarLista() }` — `iniciar()` monta as linhas do cache sem pedir senha e liga um laço que, com a chave `.pronta`, chama `reler()` a cada 300 s; depois de cada leitura recalcula as linhas e passa a cota da ativa pela `VigiaDeCotas`; aviso novo → `aviso = textoDoAviso(...)`. `mensagem` para os desfechos: `.negada(.negou)` → `"O macOS não deu a senha do Keychain. Clique em Ler cotas e escolha Permitir."`; `.negada(.semResposta)` → `"O aviso do Keychain não foi respondido em 60 s."`; `.negada(.semSecurity)` → `"Este Mac não tem o comando security."`; `.chaveNaoServe` → `"A senha do Keychain não abriu nenhum login. Leia de novo."`.
  - `ContasView`: uma linha por `LinhaDeConta` — nome (ativa com `"● "` e negrito), `cincoHoras`, `semana`, `leitura` (laranja quando `semLeitura`); botão `"Ler cotas"` visível quando `estadoDaChave` não é `.pronta` (com `.lendo`: `"Esperando o Keychain…"` desabilitado), e `"Ler agora"` quando é; `mensagem` e `aviso` no topo. Botão Trocar ainda **não** existe (Tarefa 9). Lista com `ScrollView` (7 contas não cabem em 360 pt).
  - `JanelaBalao.mostrarAviso(_ texto: String)` — mostra um balão de uma linha só se não há pendência no balão e o painel está fechado; some em 8 s; clique abre o painel na aba Contas.
  - `ModeloDoApp`: `humor.cotaMudou(perto: contas.aviso != nil || <ativa com semLeitura>)`.

- [x] **Passo 1: implementar** (sem teste novo: a regra mora na Tarefa 5; aqui só a casca).
- [x] **Passo 2: verificar** — `swift build` → 0 erros; `swift test` → todos passam; `scripts/montar-app.sh` → `build/Inari.app`.
- [x] **Passo 3: commit** — `feat: aba Contas mostra as cotas e avisa no balão`
- [ ] **Passo 4 (sessão que coordena): conferir contra a página** — abrir o app, clicar "Ler cotas", Permitir no aviso do Keychain; comparar cada conta com a página de contas do plugin (`http://127.0.0.1:4791`, "Ler cota" lá também) lidas no mesmo minuto; anotar no Andamento conta a conta (5 h, semana, renova) e o que divergiu.

### Tarefa 7: lista de conversas (cópia e retomada)

**Risco:** sim — grava nas listas de conversas do app (dado que não volta) e o port passa de ~400 linhas.
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/ListaDeConversas.swift`
- Teste: `Tests/InariNucleoTests/ListaDeConversasTests.swift`

**Interfaces:**
- Consome: `JSONOrdenado` (`ler`, `texto(recuo:)`, `detectarRecuo`, `definir`, `remover`).
- Produz (port de `troca/conversas.mjs`, mesmas regras e comentários; ler o arquivo e os testes antes):
  - `public struct ListaDeConversas: Sendable { public init(raiz: URL /* claude-code-sessions */, projetos: URL /* ~/.claude/projects */, dados: URL /* pasta de logins */) }`
  - `public static let chavesDeCorte = ["interruptedByQuitAt", "interruptedUnseenResume", "interruptedAwaitingPerson"]`; `public static let emAndamentoEm: TimeInterval = 30 * 60`.
  - `public func organizacoes(da conta: String) -> [String]` (subpastas ordenadas).
  - `public func sincronizar(conta: String, org: String, reserva: URL?) -> (gravadas: Int, removidas: Int)` — regras de `sincronizar` (`conversas.mjs:83-215`): identidade por `cliSessionId` (sem ele, pelo nome do arquivo); `deleted_<id>` com a maior hora entre as contas, também pelo `cliSessionId`; a mais nova por **mtime** vence; destino com outro nome para a mesma conversa recebe no próprio nome, com o `sessionId` dele; apagada em outra conta sai para `reserva/<conta>/<org>/` (nome repetido ganha `.1`, `.2`) e o destino ganha a marca; destino ilegível fica protegido; pasta de destino ilegível → `(0, 0)` sem gravar; cópia leva o mtime da origem.
  - `public func faltamPeloNome(conta: String) -> Int` e `public func gravarResiduo(conta: String, residuo: Int, agora: Date) throws` (`lista.json`, `{conta: {"residuo", "em"}}`, preservando as outras contas).
  - `public func copiar(para conta: String, orgsAlternativas: [String]) -> (copiadas: Int, removidas: Int)` — o `copiarLista` de `troca.mjs:169-186`, com `reserva = dados/lista-reserva`.
  - `public static func turnoAberto(_ cauda: String) -> Bool`; `public func emAndamento(agora: Date) -> Set<String>` (transcritos `.jsonl` mexidos há menos de 30 min, últimos 256 KiB).
  - `public struct ConversaCortada: Sendable, Equatable { public var caminho: URL; public var titulo: String; public var pasta: String }`
  - `public func marcarRetomada(conta: String, orgs: [String], desde: Date, andamento: Set<String>) -> [ConversaCortada]` — `tomarConversasCortadas` (`conversas.mjs:337-386`); `desde` em ms no JSON (`interruptedByQuitAt` número).
  - `public func titulos(conta: String, cli: Set<String>) -> [String]` — título (`title`, senão a última pasta de `originCwd`/`cwd`) das entradas da conta com esses `cliSessionId`, ordenados, sem repetir.
  - Gravação de entrada: no recuo em que veio (`detectarRecuo`), temporário + `rename`, `0600`.

- [x] **Passo 1: testes que falham** — portar de `troca/test/conversas.test.mjs` (usar `fabrica.mjs` como guia para montar as pastas) pelo menos: copia o que falta; não copia a apagada (pelo id e pelo `cliSessionId`); mais nova por mtime substitui e a volta não reescreve; mesma conversa com outro nome grava no nome do destino com o `sessionId` dele; apagada em outra conta vai para a reserva e o destino ganha `deleted_`; usada depois de apagada fica; entrada ilegível no destino é protegida; `faltamPeloNome` pela pasta mais incompleta; `turnoAberto` (assistente sem `stop_reason`, `tool_use`, `end_turn`, usuário interrompido); `emAndamento` ignora transcrito de 31 min; `marcarRetomada` copia a marca do app para a cópia de destino e limpa a da origem; sem marca do app, conversa em `andamento` ganha `interruptedByQuitAt = desde` e `interruptedAwaitingPerson = false`; entrada gravada mantém o recuo de 2 espaços.
- [x] **Passo 2: ver falhar** — `swift test --filter ListaDeConversasTests` → FAIL.
- [x] **Passo 3: implementar**.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: cópia da lista de conversas e retomada das cortadas`

### Tarefa 8: a troca de conta

**Risco:** sim — grava `config.json` e cookies do app e fecha o app (dado que não volta).
**Depende de:** Tarefas 3, 7
**Arquivos:**
- Criar: `Sources/InariNucleo/TrocaDeConta.swift`, `Sources/InariNucleo/ControleDoApp.swift`
- Mudar: `Sources/InariNucleo/PastaDoApp.swift` (`gravarConfig`), `Sources/InariNucleo/LojaDeContas.swift` (gravar estado)
- Teste: `Tests/InariNucleoTests/TrocaDeContaTests.swift`

**Interfaces:**
- Consome: `PastaDoApp`, `LojaDeContas`, `ContaGuardada`, `JSONOrdenado`, `ListaDeConversas`, `ConversaCortada`.
- Produz:
  - `PastaDoApp.gravarConfig(_ objeto: [(String, JSONOrdenado)]) throws` (tabulação, temporário + `rename`, `0600`).
  - `LojaDeContas.registrar(_ id: String, agora: Date) throws` (mantém o nome; `salvoEm` ISO) e `LojaDeContas.marcarAtiva(_ id: String) throws` — reescrevem `estado.json` com 2 espaços preservando campos desconhecidos.
  - `public protocol ControleDoApp: Sendable { func rodando() async -> Bool; func fechar() async throws(ErroDeTroca); func abrir() async throws(ErroDeTroca) }`
  - `public struct ControleRealDoApp: ControleDoApp` — `rodando`: `/usr/bin/pgrep -a -x Claude` sai 0; `fechar`: se não roda, volta; `/usr/bin/osascript -e 'tell application "Claude" to quit'`; espera até 20 s olhando a cada 300 ms e, quando sai, mais 700 ms; senão `/usr/bin/pkill -9 -a -x Claude` e espera mais 10 s; senão `.naoFechou`. `abrir`: `/usr/bin/open -a Claude` ≠ 0 → `.naoAbriu`. **Sem teste que o execute.**
  - `public func copiarArquivo(de: URL, para: URL) throws` — origem ausente apaga o destino; senão cópia por `FileManager.copyItem` (clona no APFS) num temporário, `0600`, mesma data de modificação, `rename`.
  - `public enum ErroDeTroca: Error, Equatable { case contaDesconhecida, semLogin, formato, ocupado(pid: Int32), naoFechou, naoAbriu, abriuNao /* gravou e não reabriu */, falhou(String) /* mensagem para a pessoa, sem segredo */ }` com `public var mensagem: String` em PT-BR (`ocupado`: `"Outra troca está em andamento (processo <pid>); espere ela terminar."`; `abriuNao`: `"A troca foi feita, mas não consegui abrir o Claude. Abra-o à mão, sem voltar o backup."`; `semLogin`: `"Essa conta não tem login guardado. Adicione-a pela página de contas."`; `formato`: `"O config.json do Claude está num formato que o Inari não conhece; nada foi gravado."`; `naoFechou`: `"O Claude não fechou; nada foi gravado."`).
  - `public struct ResultadoDaTroca: Sendable, Equatable { public var conta: String; public var jaAtiva: Bool; public var copiadas: Int; public var removidas: Int; public var cortadas: [ConversaCortada] }`
  - `public struct TrocaDeConta: Sendable { public init(app: PastaDoApp, loja: LojaDeContas, lista: ListaDeConversas, controle: any ControleDoApp, relogio: @escaping @Sendable () -> Date = Date.init, pid: Int32 = getpid(), vivo: @escaping @Sendable (Int32) -> Bool = processoVivo); public func conversasEmTurno() -> [String] /* títulos, para a confirmação */; public func trocar(para id: String) async throws(ErroDeTroca) -> ResultadoDaTroca }`
- `trocar` (port de `troca.mjs:80-209` e `perfis.mjs`), nesta ordem:
  1. `id` fora das contas → `.contaDesconhecida`; `id == ativa` → `jaAtiva: true` sem fechar nada; sem `contas/<id>/config.json` → `.semLogin`.
  2. `app.lerConfig()` (formato errado → `.formato`, **antes** de fechar o app).
  3. Trava `<loja>/troca.lock` (`O_CREAT|O_EXCL`, `0600`, conteúdo = pid): existe com pid vivo (`kill(pid, 0) == 0` ou `EPERM`) → `.ocupado(pid)`; pid morto ou ilegível → apaga e tenta de novo uma vez. Solta no fim, aconteça o que acontecer.
  4. `andamento = lista.emAndamento(agora:)`; `saiuEm = relogio()`; `controle.fechar()` (falha → `.naoFechou`, nada gravado).
  5. Backup em `<loja>/backups/<yyyyMMdd-HHmmss-SSS>/` com `config.json` e os cookies (horário local); fica só os 10 mais novos.
  6. Mudança: `orgsSaida = lista.organizacoes(da: ativaAntes)`; salvar perfil da ativa (as 3 chaves do login presentes no config → `contas/<ativa>/config.json` em tabulação; cookies copiados) e `registrar`; restaurar o de destino (para cada chave do login: presente no salvo → `definir`, ausente → `remover`; cookies copiados do perfil; `gravarConfig` **por último**); `lista.copiar(para: id, orgsAlternativas: orgsSaida)` e `gravarResiduo(faltamPeloNome)`; `marcarAtiva(id)`. Qualquer falha aqui → volta o backup (`config.json` e cookies; arquivo ausente no backup apaga o atual) e `.falhou(<mensagem>)`.
  7. `cortadas = lista.marcarRetomada(conta: <ativa agora>, orgs: organizacoes, desde: saiuEm, andamento:)` (falha só não retoma).
  8. `controle.abrir()` sempre; falha depois de mudar → `.abriuNao`; falha sem ter mudado → `.naoAbriu`.

- [x] **Passo 1: testes que falham** (pastas temporárias com app, loja e sessões; `ControleFalso` que registra `fechar`/`abrir` e pode falhar em cada um; `relogio` fixo) — `troca A→B`: `config.json` do app fica com as 3 chaves do perfil B **na mesma posição** e o resto do config byte a byte igual; cookies de B no lugar; `contas/A/config.json` com o login de A em tabulação; `estado.json` com `ativa = B` e campos desconhecidos mantidos; ordem `fechar` antes de gravar e `abrir` no fim; `conta já ativa não fecha o app`; `sem login → .semLogin sem fechar`; `config com 2 espaços → .formato sem fechar`; `trava de pid vivo → .ocupado sem fechar`; `trava de pid morto é retomada`; `fechar falha → .naoFechou e config igual`; `restaurar falha no meio` (perfil de B com `config.json` torto) `→ config e cookies iguais ao backup e app reaberto`; `abrir falha depois de gravar → .abriuNao e config fica em B`; `B sem chave oauth:tokenCache no perfil remove a chave do config`; `backup guarda 10`; `cookie ausente no perfil apaga o do app` (origem ausente apaga destino); `lista de B recebe as conversas de A`; `mensagem de nenhum erro contém texto do token`.
- [x] **Passo 2: ver falhar** — `swift test --filter TrocaDeContaTests` → FAIL.
- [x] **Passo 3: implementar**.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [x] **Passo 5: commit** — `feat: troca de conta com backup, trava e lista de conversas`

### Tarefa 9: botão Trocar com confirmação, documentação e prova

**Risco:** sim — liga a troca real à tela (fecha o app e grava o login).
**Depende de:** Tarefas 6, 8
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/Telas/ContasView.swift`, `docs/contratos.md` (seção "Contas"), `docs/planos/2026-12-03-inari-contas.md` (Andamento)
- Criar: `docs/adr/2026-12-03-logins-na-pasta-do-switcher.md`

**Interfaces:**
- Consome: `TrocaDeConta`, `ControleRealDoApp`, `ConfirmacaoDeTroca`, `ErroDeTroca.mensagem`, `aceitaClique` (trava de 500 ms do plano 1).
- Produz:
  - `ModeloDeContas`: `var confirmacao: (id: String, ConfirmacaoDeTroca)?; var trocando: Bool; func pedirTroca(_ id: String)` (monta a confirmação com `conversasEmTurno()`); `func confirmarTroca(agora: Date)` (ignora se `!aceitaConfirmar(agora:)`; roda `trocar` fora do `MainActor`; ao fim, `mensagem = "Agora na conta <nome>."` + `" <n> conversas retomadas."` quando houver, ou `erro.mensagem`; depois `atualizarLista()` e, com chave pronta, `reler()`); `func cancelarTroca()`.
  - `ContasView`: botão `"Trocar"` (estilo comum, discreto) nas linhas com `podeTrocar`, todos desabilitados com `trocando`. A confirmação aparece **dentro da linha**, em caixa própria: o `texto` da confirmação; à esquerda `"Cancelar"` (atalho Esc); à direita, com espaço entre os dois, `"Fechar o Claude e trocar"` em vermelho (`.tint(.red)`, `.borderedProminent`), **sem** atalho Return. Durante a troca: `"Trocando… o Claude fecha e abre de novo (até 30 s)."`.
  - `docs/contratos.md`: o que o Inari lê e grava na pasta de logins e na do app, o formato conferido, a trava compartilhada, o cache `cotas.json`, as mensagens de erro.
  - ADR (`orquestracao:adr`): logins na pasta `~/.claude-account-switcher/` durante o período em paralelo, alternativas (cópia própria + importação; espelhar nas duas) e consequência para o plano 4.

- [x] **Passo 1: implementar** as mudanças de app e documentação.
- [x] **Passo 2: verificar** — `swift test` + `swift build` + `scripts/montar-app.sh` → verdes.
- [x] **Passo 3: commit** — `feat: trocar de conta pela aba Contas com confirmação`
- [ ] **Passo 4 (sessão que coordena, só com o ok do operador): prova da troca** — perguntar ao operador (`perguntas nova --item INA-F2`) qual conta e quando; com o ok: anotar a ativa, trocar pelo Inari para a conta escolhida, conferir que o app reabriu nela sem pedir login, que a lista de conversas apareceu e que a página de contas mostra a mesma ativa; depois voltar pela página (prova de que a reserva continua valendo). Registrar no Andamento o medido e o backup usado.

## Ondas

- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3
- Onda 3: Tarefas 4, 7
- Onda 4: Tarefa 5
- Onda 5: Tarefa 6 (e o Passo 4 dela: conferência com a página)
- Onda 6: Tarefa 8
- Onda 7: Tarefa 9

## Andamento

- Pré-voo: o commit do INA-F1 (`99054fb feat: fim de turno não gera cartão`) entrou antes de começar.
- Decisão: `tokenDaConta` recebe o texto JSON decifrado (`String`) e o lê com `JSONSerialization` em vez de `JSONOrdenado` — a ordem não importa na leitura e assim a Tarefa 2 não depende da 1 — custo se errado: nenhum.
- Decisão: a sessão que abriu esta avisou do remoto (INA-Q13); o trabalho passou para `feat/contas` com PR para `develop` — custo se errado: nenhum.
- Decisão: executoras da mesma onda trabalham em worktrees separados, e a sessão traz os arquivos para a pasta — o SwiftPM compila o módulo inteiro, então o arquivo pela metade de uma quebra o teste da outra — custo se errado: só tempo de cópia.
- Tarefa 1: feita (onda 1, commit 629059d, `swift test --filter JSONOrdenadoTests` → 10 passaram, revisada). Revisão: 0 Crítico/Importante; M1 aplicado (conferência byte a byte por `utf8.elementsEqual`, o `==` de `String` compara por equivalência Unicode). O revisor comparou 1.200 serializações com o `JSON.stringify` do node: 0 diferenças; e confirmou (só verdadeiro/falso) que o `config.json` real é tabulação sem `\n` final.
- Decisão: `Recuo` ficou aninhado (`JSONOrdenado.Recuo`) e `Equatable` — evita conflito de nome — custo se errado: nenhum.
- Menor (adiado): `.espacos(0)`/negativo diverge do JS (ninguém usa); `definir`/`remover` em não-objeto não avisam; chave duplicada fica com a primeira (o JS fica com a última; só arquivo feito à mão); faltam testes de U+2028, chave `""` e `\u001F` maiúsculo; substituto solitário é recusado (o JS aceita).
- Tarefa 3: feita (onda 2, commit 9f07f96, `swift test --filter LojaDeContasTests` → 11 passaram, `swift build` → ok). Extra: `configDoPerfil` recusa id inseguro.
- Tarefa 2: feita (onda 1, commit 1a6f414, `swift test --filter CofreTests` → 22 passaram, `swift build` → ok, revisada). Revisão: 3 Importantes corrigidos com teste vermelho→verde — o `CCCrypt` com `kCCOptionPKCS7Padding` não confere o padding (agora decifra sem padding e confere à mão); tarefa cancelada saía `.negou` com o `security` vivo (agora `terminate()` e `.semResposta`; executável, argumentos e prazo injetáveis, testados com `/bin/sleep`, `/bin/echo`, `/usr/bin/false`); a zeragem da chave furava pela cópia da struct (agora caixa compartilhada com `memset_s` em `descartar()` e `deinit`). Menores corrigidos: `Mirror` vazio, empate de `expiresAt` pelo menor nome de chave, escopo em `scope`/`scopes` como lista ou texto, vetor fixo do node.
- Decisão: `tokenDaConta(_ cacheJSON: String, conta:, agora:) throws(ErroDoCofre) -> String?` — texto que não é JSON objeto lança `.naoDecifrou` ("a chave não abre"); objeto sem token válido devolve `nil` ("venceu"), como a referência separa — custo se errado: nenhum. `ChaveDoApp.descartar()` não é mais `mutating` e esvazia todas as cópias.
- Menor (adiado): o `security` que ignorasse SIGTERM não leva SIGKILL de reserva.
- Decisão: `loja.contas()` que lança (config do app ilegível) vira o novo `DesfechoDaLeitura.semContas`, e `lerComGesto` confere a lista antes de pedir a senha — não pede a senha à toa nem diz "lidas" sem ler — custo se errado: um caso a mais na tela.
- Tarefa 4: feita (onda 3, commit a356282, `swift test --filter LeitorDeCotasTests` → 23 passaram, `swift build` → ok, revisada). Revisão: 0 Crítico; I1 corrigido com teste vermelho→verde — gravação do cache que falhava deixava `cotas()` com o disco velho; agora a última leitura fica em memória (`ultimas`) e `guardouNoDisco` diz se foi ao disco.
- Menor (adiado, T4): `esquecerChave()` no meio de uma leitura zera a chave compartilhada e grava "login vencido" falso nas contas restantes, e durante o pedido de senha não impede guardar a chave (a T6 não deve chamar `esquecerChave` enquanto `lendo`); uma entrada torta no `cotas.json` descarta o cache inteiro; a `URLSession` efêmera guarda cookies entre contas; `uso` acima de 100 ou negativo passa; a `String` da senha vive até o fim de `lerComGesto`; lista de contas encolhida apaga o cache das ausentes; faltam testes de `reler()` com `.semContas`/`.chaveNaoServe`, todas as contas em 429, `Retry-After` com data futura, estado `.lendo` e `ClienteURLSession`.
- Tarefa 5: feita (onda 4, commit c0b88a0, `swift test --filter "ApresentacaoDeContasTests|ReacaoTests"` → 31 passaram, `swift build` → ok).
- Decisão (T5): 5 h e semana cruzando 90% juntas dão um aviso só (o da 5 h) e as duas ficam marcadas; "hoje" = mesmo dia de calendário no fuso; `erro == nil` sem `lidaEm` = "nunca lida"; ordem em três grupos (ativa · semana com `renovaEm` futuro · resto), empate pelo nome; confirmação no singular com 1 conversa ("será retomada"); sem `tentarDepois`, o motivo do 429 sai só " (limite da API)" — custo se errado: texto.
- Tarefa 6: feita, passos 1–3 (onda 5, commit a84f9b2, `swift test` → 218 passaram, `swift build` → ok, `scripts/montar-app.sh` → `build/Inari.app`). Passo 4 (conferência contra a página) pendente.
- Decisão (T6): o clique no balão de aviso abre o painel por um closure `abrirPainel` que o `ItemDaBarra` passa ao `JanelaBalao` (a executora tinha simulado o clique no ícone procurando a janela pelo frame; frágil) — `ItemDaBarra.swift` entrou na tarefa; o aviso some quando a ativa volta abaixo de 90% numa leitura boa; `.negada(.naoDecifrou)` usa o texto de `.negou`; `reler()` do laço confere `lendo` de novo depois do `await` — custo se errado: nenhum.
- Menor (adiado, T6): a raposinha fica triste ao abrir o app se a conta ativa nunca foi lida (regra "ativa com semLeitura" do plano).
- Tarefa 7: feita (onda 3, commit 3c5cd42, `swift test --filter ListaDeConversasTests` → 22 passaram, `swift build` → ok, revisada). Revisão: 0 Crítico; I1 (quatro regras sem teste que as protegesse: destino ilegível, mtime no sentido inverso, remoção pelo `cliSessionId`, mtime no caminho do alias) corrigido — cada teste visto falhar com a linha quebrada e passar com ela de volta. Diferenças da executora aceitas: `copiar` não grava o resíduo (a T8 chama `faltamPeloNome` + `gravarResiduo`), erro de gravação vira `continue`, ordem determinística.
- Decisão (T7): `titulos(conta:cli:)` junta por conversa (`cliSessionId` não vazio) e não por título — duas conversas sem título na mesma pasta contavam como uma na confirmação; `cli` vazio devolve `[]` sem ler — custo se errado: nenhum.
- Para a T8/T9 (da revisão da T7): `gravarResiduo` lança — chamar com `try?`, senão falha no `lista.json` desfaz a troca; uma varredura do acervo real (19.793 entradas, 4,2 GB) leva ~29 s e a troca faz 2–3, então "até 30 s" no texto da T9 está errado (dizer "pode levar 1 a 2 min"); `titulos` leva ~3 s e não pode rodar no `MainActor`.
- Menor (adiado, T7): `removidas` conta mesmo quando mover/gravar a marca falha; falhas de gravação não são devolvidas (sem `falhas: Int`); `escreverAtomico` cria o temporário em 0644 antes do 0600; `copiarArquivo` apaga o destino se a origem sumiu (herdado do JS); leitura do resumo com `JSONOrdenado` é 2× mais lenta que `JSONSerialization`; testes do JS não portados (marca vazia, duas orgs, ida e volta A→B→A→B, chaves de corte ilegíveis, `refusal`/`max_tokens`/`stop_sequence`).
- Tarefa 8: feita (onda 6, commit 281a3e3, `swift test --filter TrocaDeContaTests` → 36 passaram, `swift test` → 257 passaram, `swift build` → ok, revisada). Revisão: C1 (o teste da volta do backup falhava antes de mexer em qualquer arquivo — a volta podia ser apagada e tudo passava) e C2 (teste do `estado.json` torto passava por `.contaDesconhecida`) corrigidos; I1 (relógio que volta + 10 backups podava o backup recém-criado e a volta apagava `config.json` e cookies) corrigido nas duas pontas; I2 (backup falho, volta que falha, `marcarAtiva` que falha) e I3 (retomada) ganharam teste; M1 (relê a conta ativa depois de fechar e recusa se mudou), M5 e M6 (mensagens) corrigidos. Cada teste novo visto falhar com a mutação e passar sem ela. `copiarArquivo`/`escreverAtomico` foram para `ArquivosAtomicos.swift` (arquivo fora da lista da tarefa, sem mudar comportamento).
- Decisão (T8): `fechar()` que falha não chama `abrir()` (como o JS); `loja.contas()` que lança vira `.formato`, `config.json` ausente vira `.falhou("Não achei o config.json do Claude; nada foi gravado.")`; `registrar` preserva campos desconhecidos e recusa `estado.json` torto (o JS sobrescrevia); com relógio que volta podem sobrar 11 backups; `conversasEmTurno()` é síncrona e precisa rodar fora do `MainActor` — custo se errado: baixo.
- Menor (adiado, T8): cancelar a `Task` da troca pula a espera de 20 s e manda `pkill -9` (a T9 não oferece cancelar); `pgrep` que falha conta como "não roda"; `waitUntilExit` síncrono prende uma thread; causa da falha do backup perdida e backup parcial conta na poda; trava recém-criada sem pid é tratada como morta; temporário 0644 antes do 0600 e sem `fsync`; testes do JS não portados (A→B→A byte a byte, cookies em `Network/`, `estado.json` sem token); dois testes dependem da ordem das chamadas ao relógio (comentado no ajudante).
- Tarefa 9: feita, passos 1–3 (onda 7, commit e42d85e, `swift test` → 261 passaram, `swift build` → ok, `scripts/montar-app.sh` → `build/Inari.app`, revisada na revisão final da branch). ADR `docs/adr/2026-12-03-logins-na-pasta-do-switcher.md` (proposed). Passo 4 (prova com o operador) pendente: INA-Q15.
- Revisão final da branch: 0 Crítico; I1 (com a caixa de confirmação aberta, o laço de 5 min mudava a tela e o clique no "Trocar" de baixo caía no vermelho com a trava vencida; caixa velha sobrevivia ao painel fechado) corrigido — `reler()` não roda com pedido aberto, os outros "Trocar" ficam desabilitados, fechar o painel ou sair da aba cancela o pedido; I2 ("Sair do Inari" no meio da troca deixava o app com metade do login de cada conta) corrigido — `applicationShouldTerminate` devolve `.terminateLater` durante a troca e o botão Sair fica desabilitado; M1 (aviso da conta antiga), M2 ("Não abra o Claude até terminar."), M3 (vermelho desabilitado com `lendo`) e M6 (sete divergências de `docs/contratos.md`) corrigidos.
- Decisão (T9): `pedido: PedidoDeTroca?` no lugar da tupla `confirmacao` (a caixa existe antes de a conferência terminar; `abertaEm` = caixa pronta); `textoDoFimDaTroca` no núcleo com teste; texto "pode levar 1 a 2 min" no lugar de "até 30 s"; `ListaDeConversas(dados:)` = `~/.claude-account-switcher` (como o JS); `.terminateLater` em vez de `.terminateCancel` — custo se errado: baixo.
- Menor (adiado, revisão final): a caixa da última linha pode abrir fora da área visível do `ScrollView`; perfil de destino em formato desconhecido só é descoberto com o Claude já fechado (troca inútil, volta pelo backup, sem perda); uma troca feita pela página durante uma leitura do Inari pode marcar "login vencido" falso até a próxima leitura (o Inari não olha a `troca.lock` antes de ler).
- Tarefa 6, passo 4: o operador conferiu as cotas do Inari contra a página de contas (INA-Q14, "feito"). A comparação conta a conta não foi registrada nesta sessão.
- Tarefa 9, passo 4: a prova da troca fica para depois do merge (INA-Q15). O operador faz a troca quando a cota acabar, e a orquestradora valida. O merge foi autorizado pelo operador (INA-Q21, repassada pela orquestradora).
