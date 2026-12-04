# Conector GitHub (INA-F4) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [x]`).

Desenho: dispensado — o brief do INA-F4 e a resposta INA-Q23 ("Sim, só GitHub") decidem o que construir; os recortes em aberto estão em "Decisões assumidas".

**Objetivo:** menção e pedido de revisão do GitHub viram cartão na ilha, lidos com o login do `gh` que já está no Mac.
**Arquitetura:** o Inari roda `gh api -i notifications` como subprocesso a cada `X-Poll-Interval` (mínimo 60 s), com `If-None-Match`/`If-Modified-Since`; o token fica dentro do `gh` e nunca passa pelo processo do Inari. O núcleo (`InariNucleo/GitHub.swift`, `LeitorDoGitHub.swift`) interpreta a resposta e filtra; o app (`ModeloDoGitHub`) agenda a leitura e guarda os dispensados; a ilha desenha um cartão próprio, fora da caixa de pendências (que é do INA-F5).
**Stack:** Swift 6, SwiftPM, SwiftUI, Swift Testing; `gh` ≥ 2.x em `/opt/homebrew/bin`, `/usr/local/bin` ou no `PATH`.
**Branch:** `f4-conector-github` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter GitHub` + `swift build`

## Restrições globais
- Token nunca em arquivo, log, `UserDefaults` nem texto de erro: o Inari não lê o token; o stderr do `gh` vai para `/dev/null` e o erro mostrado é texto fixo.
- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada exige Xcode; sem dependência nova.
- Não tocar em `Pendencia.swift`, `Coordenador.swift`, `CaixaDeCartoes.swift` (área do INA-F5). Em `ModeloDoApp.swift`, só as linhas listadas na Tarefa 3.
- Link aberto pelo clique só `https://github.com/<dono>/<repo>/…` montado pelo Inari a partir de campos validados — nunca a URL crua da resposta.

## Foco de revisão
- `gh` sem login (exit 4) → estado `.deslogado`, sem cartão, ajuste diz `gh auth login`; teste na Tarefa 2.
- `gh` ausente → `.semGh`, nada quebra; teste na Tarefa 2 (executável inexistente).
- Resposta 304 sai com exit 1 do `gh` mas é sucesso sem mudança; teste na Tarefa 2.
- `full_name` ou número malformado (`../`, espaços, barra a mais) → cai no link do repositório ou é descartado; teste na Tarefa 1.
- Dispensado que ganha atividade nova (`updated_at` maior) volta; teste na Tarefa 1 (`chaveDeVisto`).

## Decisões assumidas
- *Assumida, a confirmar:* recorte = motivos `mention`, `team_mention`, `review_requested`, `author` (comentário/estado em PR ou issue que a pessoa abriu), só não lidas. Custo se errado: trocar o conjunto `motivosQueChamam`.
- *Assumida, a confirmar:* dispensar só marca como vista no Inari (guardado em `UserDefaults` por `id` + `updated_at`); não marca como lida no GitHub, porque a API não tem "desmarcar lida" (não é reversível).
- *Assumida, a confirmar:* ajuste "Avisos do GitHub" ligado por padrão — sem `gh` logado não faz nada além de uma tentativa por minuto.
- *Assumida, a confirmar:* só github.com (sem Enterprise).

## Tarefa 1: núcleo — interpretar a resposta do `gh`

**Risco:** sim — segredo (fronteira com o token do GitHub)
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/GitHub.swift`
- Teste: `Tests/InariNucleoTests/GitHubTests.swift`

**Interfaces — Produz:**
```swift
public struct AvisoDoGitHub: Sendable, Equatable, Identifiable, Codable {
    public var id: String            // thread id
    public var motivo: MotivoDoGitHub
    public var titulo: String
    public var repositorio: String   // "dono/repo"
    public var link: URL             // https://github.com/...
    public var atualizadoEm: Date
    public var chaveDeVisto: String { "\(id)@\(Int(atualizadoEm.timeIntervalSince1970))" }
}
public enum MotivoDoGitHub: String, Sendable, Codable { case mencao, mencaoDoTime, pedidoDeRevisao, autor
    public var rotulo: String }      // "Menção", "Menção ao time", "Pedido de revisão", "Atividade no que você abriu"
public struct RespostaDoGh: Sendable, Equatable { public var status: Int; public var cabecalhos: [String: String] /* chaves minúsculas */; public var corpo: Data }
public func interpretarSaidaDoGh(_ saida: Data) -> RespostaDoGh?          // parse de `gh api -i`
public func avisos(deJSON dados: Data) throws -> [AvisoDoGitHub]          // filtra motivos, monta link
public func linkNoGitHub(repositorio: String, tipo: String, urlDaApi: String?) -> URL?
public enum EstadoDoGitHub: Sendable, Equatable { case desligado, lendo, ok, semGh, deslogado, falhou }
```

- [x] **Passo 1: testes que falham** em `GitHubTests`:
  - `interpretaCabecalhosEStatus`: saída `"HTTP/2.0 200 OK\r\nX-Poll-Interval: 60\r\nETag: \"abc\"\r\n\r\n[]"` → status 200, `cabecalhos["x-poll-interval"] == "60"`, `cabecalhos["etag"] == "\"abc\""`, corpo `[]`.
  - `interpreta304SemCorpo`: `"HTTP/2.0 304 Not Modified\r\nETag: x\r\n\r\n"` → status 304, corpo vazio.
  - `saidaSemLinhaHTTPDaNil`: `"To get started with GitHub CLI…"` → `nil`.
  - `filtraMotivos`: JSON com 5 threads (`mention`, `team_mention`, `review_requested`, `author`, `subscribed`) → 4 avisos, sem o `subscribed`, motivos na ordem.
  - `montaLinkDePullEIssue`: `https://api.github.com/repos/o/r/pulls/12` tipo `PullRequest` → `https://github.com/o/r/pull/12`; `.../issues/7` tipo `Issue` → `https://github.com/o/r/issues/7`; tipo `Release` → `https://github.com/o/r`.
  - `recusaRepositorioMalformado`: `full_name` `"o/../x"`, `"o r/x"`, `"o/r/x"`, `".."` → `linkNoGitHub` nil e o aviso é descartado; número não numérico (`pulls/12abc`) → link do repositório.
  - `chaveDeVistoMudaComAtividade`: mesmo `id`, `updated_at` diferente → `chaveDeVisto` diferente.
  - `jsonQueNaoELista` → `avisos(deJSON:)` lança.
- [x] **Passo 2: ver falhar** — `swift test --filter GitHubTests` → FAIL, símbolos não definidos.
- [x] **Passo 3: implementar em `GitHub.swift`** — `Decodable` privado da thread (`id`, `reason`, `updated_at` ISO 8601, `subject.title/type/url`, `repository.full_name`); `full_name` válido = `^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$`, nenhum dos dois lados `.`/`..`; o número do PR/issue é o último componente de `subject.url`, só dígitos, e só vale se `subject.url` contém `/repos/<full_name>/`; o link é montado com `URLComponents` (`scheme https`, `host github.com`). Cabeçalhos: separar no primeiro `\r\n\r\n` (aceitar também `\n\n`). Thread com campo faltando é descartada, não derruba a lista.
- [x] **Passo 4: ver passar** — `swift test --filter GitHubTests` + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: núcleo dos avisos do GitHub`

## Tarefa 2: núcleo — leitor que roda o `gh` com prazo

**Risco:** sim — segredo (subprocesso com o login do gh)
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/LeitorDoGitHub.swift`
- Teste: `Tests/InariNucleoTests/LeitorDoGitHubTests.swift`

**Interfaces:**
- Consome: `interpretarSaidaDoGh`, `avisos(deJSON:)`, `EstadoDoGitHub`.
- Produz:
```swift
public struct SaidaDeProcesso: Sendable { public var status: Int32; public var stdout: Data }
public protocol RodadorDeGh: Sendable { func rodar(_ argumentos: [String]) async -> SaidaDeProcesso? } // nil = não rodou (sem gh / prazo)
public struct RodadorDeGhReal: RodadorDeGh { public init(executavel: URL, prazo: Duration = .seconds(20)) }
public func localizarGh(caminhos: [String] = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"], path: String? = ProcessInfo.processInfo.environment["PATH"]) -> URL?
public enum LeituraDoGitHub: Sendable, Equatable { case novidades([AvisoDoGitHub]), semMudanca, semGh, deslogado, falhou }
public actor LeitorDoGitHub {
    public init(rodador: (any RodadorDeGh)?)          // nil = gh não encontrado
    public func ler() async -> LeituraDoGitHub
    public var intervalo: Duration { get }            // max(X-Poll-Interval, 60 s); começa em 60 s
}
```
- [x] **Passo 1: testes que falham** com um `RodadorFalso` (devolve saídas fixas em fila e grava os argumentos):
  - `semRodadorESemGh`: `LeitorDoGitHub(rodador: nil).ler()` → `.semGh`.
  - `exit4EDeslogado`: saída `status 4`, stdout vazio → `.deslogado`.
  - `primeiraLeituraTrazAvisos`: 200 com 1 thread `mention` → `.novidades([1 aviso])`; argumentos = `["api", "-i", "notifications"]` (sem `-H`).
  - `segundaLeituraMandaCondicionais`: após 200 com `ETag: "e1"` e `Last-Modified: Fri, 04 Dec 2026 12:00:00 GMT`, a próxima chamada leva `"-H", "If-None-Match: \"e1\""` e `"-H", "If-Modified-Since: Fri, 04 Dec 2026 12:00:00 GMT"`.
  - `status304ComExit1ESemMudanca`: status 1 e stdout `HTTP/2.0 304 Not Modified\r\n\r\n` → `.semMudanca`.
  - `respeitaPollInterval`: `X-Poll-Interval: 120` → `intervalo == .seconds(120)`; `X-Poll-Interval: 5` → `.seconds(60)`.
  - `rodadorNilDaFalha`: rodador devolve `nil` → `.falhou`; status 0 com stdout lixo → `.falhou`; status 401 na linha HTTP → `.deslogado`.
  - `executavelInexistente`: `RodadorDeGhReal(executavel: URL(fileURLWithPath: "/nao/existe/gh")).rodar(["--version"])` → `nil` (não trava, não lança).
  - `localizaNoPath`: `localizarGh(caminhos: [], path: "/x:<pasta temporária com arquivo executável gh>")` → essa URL; `path: "/x"` → nil.
- [x] **Passo 2: ver falhar** — `swift test --filter LeitorDoGitHubTests` → FAIL.
- [x] **Passo 3: implementar** — `RodadorDeGhReal` no molde de `Cofre.lerSenha` (`Sources/InariNucleo/Cofre.swift:184-232`: Process + prazo com `TaskGroup` + `terminate` no prazo + leitura do pipe fora do pool); `standardError = FileHandle.nullDevice`, `standardInput = nullDevice`; ambiente herdado + `GH_PROMPT_DISABLED=1`, `GH_NO_UPDATE_NOTIFIER=1`, `NO_COLOR=1`. Nada é impresso. ETag/Last-Modified só atualizam numa resposta 200. Status 401 → `.deslogado` (403 é limite ou SSO → `.falhou`); exit 4 sem linha HTTP → `.deslogado`.
- [x] **Passo 4: ver passar** — `swift test --filter GitHub` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: leitor do GitHub pelo gh`

## Tarefa 3: app — modelo, ajuste e ligação

**Risco:** não
**Depende de:** Tarefa 2
**Arquivos:**
- Criar: `Sources/Inari/ModeloDoGitHub.swift`
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift` (campo `github = true`, CodingKey, decode com padrão, encode)
- Mudar: `Sources/Inari/ModeloDoApp.swift` — só: `let github = ModeloDoGitHub()`; somar `github.avisos.count` em `avisosNaTela`; `github.mudouEm` no `max` de `ultimaMudancaNaLista`; em `ajustes.didSet` repassar `github.ligado = ajustes.github`; em `iniciar()` `github.aoChegar = { [weak self] in self?.pedirParaAbrir() }` e `github.iniciar(ligado: ajustes.github)`; em `parar()` `github.parar()`.
- Teste: `Tests/InariNucleoTests/GitHubTests.swift` — `ajustesAntigosLigamGitHub`: JSON sem a chave `github` decodifica com `github == true`.

**Interfaces — Produz (`@MainActor @Observable final class ModeloDoGitHub`):**
`private(set) var avisos: [AvisoDoGitHub]` (não vistos, mais novo primeiro) · `private(set) var estado: EstadoDoGitHub` · `private(set) var mudouEm: Date` · `var ligado: Bool` (desligar cancela o laço, limpa `avisos`, estado `.desligado`; ligar inicia) · `var aoChegar: () -> Void` (chamado quando entra id novo) · `func iniciar(ligado: Bool)` · `func parar()` · `func lerAgora()` · `func abrir(_ a: AvisoDoGitHub)` (NSWorkspace, só se `host == "github.com"` e `scheme == "https"`, depois dispensa) · `func dispensar(_ a: AvisoDoGitHub)`.
Vistos: `Set<String>` de `chaveDeVisto` em `UserDefaults` chave `inari.github.vistos`, podado às chaves das threads da última leitura 200 (não cresce sem fim). Laço: `Task` que chama `ler()`, aplica, dorme `leitor.intervalo`; `.semMudanca` mantém a lista; `.semGh`/`.deslogado`/`.falhou` mantêm a lista anterior e mudam só o estado. `localizarGh()` roda em cada `iniciar`/`lerAgora`, para quem instala o gh com o Inari aberto.

- [x] **Passo 1: teste que falha** — `ajustesAntigosLigamGitHub`.
- [x] **Passo 2: ver falhar** — `swift test --filter GitHub` → FAIL.
- [x] **Passo 3: implementar** ajuste, `ModeloDoGitHub` e a ligação em `ModeloDoApp`.
- [x] **Passo 4: ver passar** — `swift test --filter GitHub` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: modelo dos avisos do GitHub`

## Tarefa 4: tela — cartão na ilha e seção nas Configurações

**Risco:** não
**Depende de:** Tarefa 3
**Arquivos:**
- Criar: `Sources/Inari/Telas/CartaoDoGitHubView.swift`
- Criar: `Sources/Inari/Configuracoes/SecaoGitHub.swift`
- Mudar: `Sources/Inari/Configuracoes/Catalogo.swift` (`.github` na lista)
- Mudar: `Sources/Inari/Ilha/IlhaView.swift` (bloco `avisos`: `ForEach(modelo.github.avisos)` depois dos lembretes e antes da caixa; "Tudo seguindo" também considera `github.avisos.isEmpty`; índices de `entrada` somam)
- Mudar: `docs/contratos.md` (seção nova "## GitHub": comando, recorte, intervalo, o que é gravado, que o token não passa pelo Inari)

**Cartão** (no padrão visual de `CartaoView`/`CartaoDeLembreteView`, normal e compacto): cabeçalho `GitHub · <dono/repo>`, título `motivo.rotulo`, corpo `titulo` (2 linhas, `…`), botões `Abrir` (cheio) e `Dispensar` (contorno); trava `aceitaClique(agora:ultimaMudanca:)` com `modelo.ultimaMudancaNaLista`. Acessibilidade: rótulo `"<rotulo>: <titulo>, <repo>"`.

**Seção** (`id "github"`, título "GitHub", ícone `bell.badge`, ordem 45): `Toggle("Avisos do GitHub", isOn: $modelo.ajustes.github)`; linha de estado:
- `.ok` → "Lendo as notificações a cada minuto." · `.lendo` → "Lendo…" · `.desligado` → "Desligado."
- `.semGh` → "GitHub CLI não encontrado. Instale com `brew install gh` e entre com `gh auth login`."
- `.deslogado` → "O gh não está logado. No Terminal: `gh auth login`."
- `.falhou` → "Não consegui ler as notificações agora; tento de novo no próximo minuto."
Botão "Ler agora" (`lerAgora()`), desligado com o ajuste desligado. Texto de apoio: "Menções, pedidos de revisão e atividade no que você abriu. Dispensar só esconde no Inari."

- [x] **Passo 1: implementar** as duas telas e a doc.
- [x] **Passo 2: verificar** — `swift build` + `swift test --filter GitHub` → 0 erros, PASS; `scripts/montar-app.sh` monta.
- [x] **Passo 3: commit** — `feat: cartão do GitHub na ilha e ajuste`

## Ondas
- Onda 1: Tarefa 1
- Onda 2: Tarefa 2
- Onda 3: Tarefa 3
- Onda 4: Tarefa 4

## Andamento
- Decisão: Tarefas 1 e 2 numa só executora (sequenciais, arquivos disjuntos) — economiza uma rodada — custo nenhum.
- Decisão: HTTP 403 vira `.falhou`, não `.deslogado` — 403 no GitHub é limite de uso ou SSO; mandar "gh auth login" enganaria — custo se errado: token revogado com 403 mostra "tento de novo".
- Tarefa 1: feita (onda 1, commit 23878b0, `swift test --filter GitHub` → 23 passando)
- Tarefa 2: feita (onda 1, commit dc7ee05, `swift test --filter GitHub` + `swift build` → 23 passando, build ok; revisão no fim da branch)
- Decisão: cartões do GitHub por último na lista (depois dos de hook e da caixa do INA-F5) — pedidos do Claude são mais urgentes — custo: rolar para ver.
- Decisão: humor da raposinha não conta aviso do GitHub — ela escuta pedidos do Claude — custo nenhum.
- Decisão: leitor recriado a cada volta sem `gh` — pega o `gh` instalado com o app aberto — custo nenhum.
- Tarefa 3: feita (onda 2, commit 1185bdc, `swift test --filter GitHub` → 24 passando)
- Tarefa 4: feita (onda 2, commit d593585, `swift build` 0 avisos, `scripts/montar-app.sh` montou)
- Decisão: Menores 2–4 corrigidos junto em vez de adiados — o 2 resolve uma contradição do próprio plano (Foco diz "sem cartão" sem login) e 3–4 são uma linha cada — custo nenhum.
