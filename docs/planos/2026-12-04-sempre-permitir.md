# "Sempre permitir" no cartão de aprovação (INA-F48) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief do INA-F48 decide o quê (botão, regra mais estreita, sem botão em destrutivo, Codex conforme a medição); o como saiu da medição abaixo, e as escolhas finas estão em "Decisões assumidas".

**Objetivo:** um terceiro botão "Sempre permitir" no cartão de permissão do Claude responde Permitir e devolve ao Claude Code a regra mais estreita que serve, que ele grava nas regras locais do projeto.
**Arquitetura:** o núcleo calcula a regra a partir do evento (`regraParaSempre`); o cartão mostra a regra e oferece o botão só quando ela existe; a decisão `.permitirSempre(regras:)` vai pelo socket ao `inari-hook`, que confere de novo e escreve `updatedPermissions` no stdout. Quem grava o arquivo é o Claude Code, não o Inari.
**Stack:** Swift 6, SwiftPM, SwiftUI, a biblioteca de teste que a suíte já usa.
**Branch:** `f48-sempre-permitir` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medição (Claude Code 2.1.335 do app, 04/12/2026, pasta isolada com `--setting-sources project,local`)

- A entrada do `PermissionRequest` traz `permission_suggestions`. Medido:
  - `swift test --help | head -1` → `[{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"swift test *"}],"behavior":"allow","destination":"localSettings"}]`
  - `swift --version` → mesma forma, `ruleContent: "swift --version"` (sem curinga).
  - `Write` em arquivo do projeto, modo default → `[{"type":"setMode","mode":"acceptEdits","destination":"session"}]` (nenhuma regra).
  - `ls ~/Desktop | head -1 && echo ok` → `addRules` de `Read` `//Users/<u>/Desktop/**` com `destination: "session"`.
  - `git status --short` e `uname` não pedem permissão.
- Saída `{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow","updatedPermissions":[{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"swift --version:*"}],"behavior":"allow","destination":"localSettings"}]}}}` → o Claude Code grava `{"permissions":{"allow":["Bash(swift --version:*)"]}}` em `.claude/settings.local.json`, e a 2ª execução do comando **não** dispara o hook.
- Num **worktree**, `localSettings` cai no `.claude/settings.local.json` do **checkout principal**; outro worktree do mesmo repositório roda o comando sem pedir (0 hooks). A regra sobrevive ao arquivamento do worktree.
- Binário: `destination` ∈ `userSettings, projectSettings, localSettings, session, cliArg`; `addRules` exige `behavior` e `rules[{toolName, ruleContent?}]`.
- Doc (code.claude.com/docs/en/hooks e /permissions): `Bash(x *)` e `Bash(x:*)` equivalem; o diálogo grava a forma com espaço. Regra de arquivo: `/caminho` é relativo à pasta de trabalho da sessão; `//` é absoluto.
- Codex (learn.chatgpt.com/docs/hooks): `updatedPermissions` é "reserved for future behavior and fail closed today" → sem botão no Codex.

## Restrições globais

- Textos da interface em PT-BR; identificadores em português sem acento.
- Destino sempre `localSettings`; nunca `userSettings`/`projectSettings`/`session`.
- Comando destrutivo ou de rede **não** tira o botão: o cartão mostra a regra com destaque de aviso, sem confirmação extra (decisão do operador, 04/12 22:4x, repassada pela orquestradora: "pode aparecer, decisão da pessoa se aceita o sempre permitir ou não").
- O que continua tirando o botão: Codex, sem sugestão `addRules` no Bash, regra que não é `Bash` na sugestão, regra sem conteúdo, arquivo fora do projeto ou em `.claude`/`.git`/`.env*`, outras ferramentas.
- Nada de rede ou arquivo no núcleo: funções puras sobre `EventoDeHook`.

## Foco de revisão

- `swift build && rm -rf .build` → botão com aviso (`arriscada`).
- `git push origin x` com sugestão `git push *` → botão com aviso. `git status *` → botão sem aviso.
- `Write` em `<projeto>/.claude/settings.local.json` ou `.git/config` → sem botão (o agente não pode se dar permissão).
- Decisão `.permitirSempre` com regra diferente da que o hook recalcula → hook responde só `allow`, sem `updatedPermissions`.
- Codex → nunca botão, nunca `updatedPermissions`.

## Decisões assumidas

- *Assumida, a confirmar:* destino `localSettings` (regras locais do projeto; no worktree, as do checkout principal — medido). Custo se errado: trocar uma constante.
- *Assumida, a confirmar:* Bash usa a sugestão do próprio Claude Code (é o que o "não perguntar de novo" dele gravaria), filtrada. Sem sugestão `addRules`, sem botão. Custo: comando que o Claude Code não sabe resumir fica sem "Sempre".
- *Assumida, a confirmar:* ferramenta de arquivo (`Edit`, `Write`, `MultiEdit`, `NotebookEdit` → regra `Edit`; `Read` → regra `Read`) usa regra que o Inari monta: a pasta do arquivo relativa à pasta da sessão (`Edit(/notas/**)`); arquivo na raiz → o próprio arquivo (`Edit(/a.txt)`). Fora da pasta, ou tocando `.claude`, `.git` ou `.env*` → sem botão.
- *Assumida, a confirmar (operador via orquestradora, 04/12):* ferramenta MCP ganha botão com aviso, regra por ferramenta sem conteúdo (`mcp__servidor__ferramenta`); `WebFetch` ganha botão com aviso, regra `domain:<host>`. `WebSearch`, `Skill`, `Task` e o resto seguem sem botão (não há regra estreita).
- *Assumida, a confirmar:* `RegraDePermissao.conteudo` é opcional (MCP sem `ruleContent`, como manda a doc).
- *Assumida, a confirmar:* no modo compacto o botão não aparece (a linha não tem onde mostrar a regra).
- *Assumida, a confirmar:* em comando arriscado vale a sugestão do Claude Code tal como vem (ex.: `git push *`), não o comando exato: estreitar exigiria separar comando composto no Inari. O aviso mostra a regra inteira.
- *Assumida, a confirmar:* `.claude`, `.git` e `.env*` continuam sem botão: não são "comando destrutivo", e sim o agente ganhando permissão sobre as próprias regras ou segredos.

Decisão: `regraParaSempre` devolve `RegraDeSempre { regras, arriscada }` em vez de `[RegraDePermissao]?`; os filtros de comando viram o cálculo de `arriscada` — operador decidiu que destrutivo é aviso, não bloqueio — custo se errado: voltar o `nil`.

## Tarefas

### Tarefa 1: regra do "Sempre" no núcleo

**Risco:** sim — permissão
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/RegraDeSempre.swift`
- Mudar: `Sources/InariNucleo/EventoDeHook.swift` (campo novo)
- Teste: `Tests/InariNucleoTests/RegraDeSempreTests.swift`

**Interfaces:**
- Produz:
  - `EventoDeHook.sugestoes: ValorJSON?` (chave `permission_suggestions`, parâmetro `sugestoes: ValorJSON? = nil` no fim do `init`).
  - `public struct RegraDePermissao: Codable, Sendable, Equatable { public var ferramenta: String; public var conteudo: String }` com `public var texto: String` → `"Bash(swift test *)"`.
  - `public func regraParaSempre(de evento: EventoDeHook, produto: Produto) -> [RegraDePermissao]?` — `nil` = sem botão.
  - `public let arquivoDaRegraSempre = ".claude/settings.local.json"`.

Regras de `regraParaSempre`:
1. `nil` se `produto != .claude`, `evento.nome != "PermissionRequest"` ou `ferramenta == "AskUserQuestion"`.
2. **Bash:** pega todas as entradas de `sugestoes` com `type == "addRules"` e `behavior == "allow"`; junta os `rules`. `nil` se nenhuma, se alguma regra não tem `toolName == "Bash"` ou tem `ruleContent` vazio/ausente, se alguma regra falha em `prefixoSeguro`, ou se `tool_input.command` falha em `comandoSeguro`. Ignora entradas `setMode`/`addDirectories`.
3. **Arquivo:** `Edit`/`Write`/`MultiEdit`/`NotebookEdit` (regra `Edit`) e `Read` (regra `Read`), caminho em `tool_input.file_path` (ou `notebook_path`). Padroniza (`URL(fileURLWithPath:).standardized`), exige estar dentro de `evento.pasta` + `/`; componentes relativos não podem ser `.claude`, `.git` nem começar com `.env`. Conteúdo: `"/" + pastaRelativa + "/**"`, ou `"/" + nome` na raiz.
4. Qualquer outra ferramenta → `nil`.

`prefixoSeguro(_ conteudo: String) -> Bool` (interno): tira um ` *` ou `:*` final; o resto não pode ser vazio nem ter `*`, `?`, `;`, `&`, `|`, `<`, `>`, `$`, `` ` ``, `(`, `)`, `{`, `}` ou quebra de linha; aplica `segmentoSeguro` às palavras.

`comandoSeguro(_ comando: String) -> Bool` (interno): `false` se contém `` ` `` ou `$(`; remove `2>&1`, `>&2`, `2>/dev/null`, `>/dev/null`; `false` se sobra `>`; divide em `&&`, `||`, `;`, `|`, `&`, quebra de linha; cada trecho não vazio passa em `segmentoSeguro`.

`segmentoSeguro(_ palavras: [String]) -> Bool` (interno), primeira palavra sem caminho (`/bin/rm` → `rm`):
- proibidas: `rm rmdir unlink shred truncate dd mkfs diskutil mv cp tee ln sudo su doas chmod chown chgrp kill pkill killall launchctl shutdown reboot halt curl wget ssh scp sftp rsync nc ncat telnet ftp open osascript defaults security xattr crontab eval exec source . sh bash zsh fish env xargs find python python2 python3 node deno ruby perl php npx pnpx bunx docker kubectl gcloud gsutil aws supabase vercel firebase terraform`
- `git`: 2ª palavra obrigatória e em `status diff log show add commit fetch blame grep ls-files rev-parse describe shortlog`.
- `gh`: 2ª em `pr run issue repo` e 3ª em `view list diff checks status watch`.
- `npm pnpm yarn bun`: 2ª em `test run lint build typecheck`; com `run`, 3ª obrigatória e diferente de `*`.
- demais: seguro.

- [ ] **Passo 1: testes que falham** (`RegraDeSempreTests`), um por comportamento:
  - `bashComSugestao`: comando `swift test --help | head -1`, sugestão medida acima → `[RegraDePermissao(ferramenta: "Bash", conteudo: "swift test *")]`; `.texto == "Bash(swift test *)"`.
  - `bashSemSugestao`: sem `permission_suggestions` → `nil`; só `setMode` → `nil`.
  - `destrutivosSemBotao`: tabela de (comando, ruleContent) → `nil`: (`rm -rf .build`, `rm -rf *`), (`git push origin x`, `git push *`), (`curl https://x`, `curl *`), (`swift build && rm -rf .build`, `swift build *`), (`git status > saida.txt`, `git status *`), (`echo $(whoami)`, `echo *`), (`npx foo`, `npx foo`), (`git log`, `git *`).
  - `segurosComBotao`: tabela → não-`nil`: (`git status --short`, `git status *`), (`swift test 2>&1 | tail -5`, `swift test *`), (`gh pr view 49`, `gh pr view *`), (`npm run lint`, `npm run lint *`).
  - `codexNuncaOferece`: mesmo evento do `bashComSugestao` com `produto: .codex` → `nil`.
  - `arquivoNoProjeto`: `Write` `/p/notas/a.txt` com `pasta: "/p"` → `Edit` `/notas/**`; `Edit` `/p/a.txt` → `Edit` `/a.txt`; `Read` `/p/src/x.swift` → `Read` `/src/**`.
  - `arquivoProibido`: `/p/.claude/settings.local.json`, `/p/.git/config`, `/p/.env.local`, `/outra/a.txt`, `/p/../q/a.txt` → `nil`.
  - `outrasFerramentas`: `WebFetch` e `mcp__x__y` com sugestão `addRules` → `nil`.
  - `decodificaSugestoes`: JSON cru com `permission_suggestions` decodifica em `EventoDeHook.sugestoes` não-`nil`.
- [ ] **Passo 2: ver falhar** — `swift test --filter RegraDeSempreTests` → falha de compilação (`regraParaSempre` não existe).
- [ ] **Passo 3: implementar** as interfaces acima em `RegraDeSempre.swift` e o campo em `EventoDeHook.swift`.
- [ ] **Passo 4: ver passar** — `swift test --filter "RegraDeSempreTests|EventoDeHookTests"` + `swift build` → verde, 0 erros.
- [ ] **Passo 5: commit** — `feat: regra mais estreita para o Sempre permitir (INA-F48)`

### Tarefa 2: decisão e saída do hook

**Risco:** sim — permissão
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/InariNucleo/Decisao.swift`, `Sources/inari-hook/main.swift`
- Teste: `Tests/InariNucleoTests/DecisaoTests.swift`

**Interfaces:**
- Consome: `regraParaSempre(de:produto:)`, `RegraDePermissao`.
- Produz: `Decisao.permitirSempre(regras: [RegraDePermissao])`; `saidaDoHook(para evento: EventoDeHook, decisao: Decisao, produto: Produto = .claude) -> Data?`.

- [ ] **Passo 1: testes que falham** (`DecisaoTests`):
  - `permitirSempreEscreveRegra`: evento do `bashComSugestao`, decisão `.permitirSempre(regras: [Bash "swift test *"])` → JSON exato `{"hookSpecificOutput":{"decision":{"behavior":"allow","updatedPermissions":[{"behavior":"allow","destination":"localSettings","rules":[{"ruleContent":"swift test *","toolName":"Bash"}],"type":"addRules"}]},"hookEventName":"PermissionRequest"}}` (chaves ordenadas, como as outras saídas).
  - `permitirSempreComRegraDivergente`: decisão com `"rm *"` → saída igual à do `.permitir` (só `behavior: allow`).
  - `permitirSempreNoCodex`: `produto: .codex` → saída igual à do `.permitir`.
  - `decisaoCodable`: `.permitirSempre` codifica e decodifica igual (vai pelo socket).
- [ ] **Passo 2: ver falhar** — `swift test --filter DecisaoTests` → falha de compilação.
- [ ] **Passo 3: implementar** o caso e a saída: confere `regraParaSempre(de: evento, produto: produto) == regras`; igual → `updatedPermissions` com destino `localSettings`; diferente → mesma saída do `.permitir`. Em `main.swift`, passar `produto: envelope.produtoEfetivo`.
- [ ] **Passo 4: ver passar** — `swift test --filter DecisaoTests` + `swift build` → verde.
- [ ] **Passo 5: commit** — `feat: hook devolve updatedPermissions no Sempre permitir (INA-F48)`

### Tarefa 3: cartão e interação

**Risco:** sim — permissão (decide quando o botão aparece)
**Depende de:** Tarefa 2
**Arquivos:**
- Mudar: `Sources/InariNucleo/ModeloDeCartao.swift`, `Sources/InariNucleo/Interacao.swift`, e o mínimo em `Sources/Inari/Telas/CartaoView.swift` e `Sources/Inari/ModeloDoApp.swift` se o `switch` exaustivo quebrar o build
- Teste: `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`, `Tests/InariNucleoTests/InteracaoTests.swift`

**Interfaces:**
- Consome: `regraParaSempre`, `RegraDePermissao.texto`, `arquivoDaRegraSempre`, `Decisao.permitirSempre`.
- Produz: `Acao.permitirSempre`; `ModeloDeCartao.regraSempre: String?` (texto exibido); `Desfecho(.permitirSempre).rotulo == "Sempre permitido"`.

- [ ] **Passo 1: testes que falham:**
  - `ModeloDeCartaoTests.permissaoComSempre`: pendência `.permissao` com o evento do `bashComSugestao` → `acoes == [.permitir, .permitirSempre, .negar, .abrirNoClaude]`; `regraSempre == "Sempre permitir grava Bash(swift test *) em .claude/settings.local.json — vale no projeto inteiro, em todos os worktrees"`.
  - `ModeloDeCartaoTests.permissaoSemSempre`: evento sem sugestão → `acoes == [.permitir, .negar, .abrirNoClaude]`, `regraSempre == nil`; com `soltoNoApp` → sem `.permitirSempre`.
  - `InteracaoTests.permitirSempreDecide`: `decisao(para: .permitirSempre, em: p)` → `.permitirSempre(regras: [Bash "swift test *"])`; pendência sem regra → `.permitir`.
- [ ] **Passo 2: ver falhar** — `swift test --filter "ModeloDeCartaoTests|InteracaoTests"`.
- [ ] **Passo 3: implementar**: `Acao.permitirSempre`; em `cartao(de:)`, caso `.permissao` não solto: calcula `regraParaSempre(de: p.evento, produto: p.produto)`; com regra, insere `.permitirSempre` depois de `.permitir` e preenche `regraSempre` (várias regras: textos juntos por `, `). `decisao(para:em:)` e `Desfecho` ganham o caso. No app, o mínimo para compilar: rótulo "Sempre permitir" e humor `.aprovou`.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build` → verde, 0 erros.
- [ ] **Passo 5: commit** — `feat: cartão oferece Sempre permitir com a regra visível (INA-F48)`

### Tarefa 4: tela

**Risco:** não
**Depende de:** Tarefa 3
**Arquivos:**
- Mudar: `Sources/Inari/Telas/CartaoView.swift`

- [ ] **Passo 1: implementar**: linha `regraSempre` entre o corpo e os botões, fonte 11, `Paleta.secundario`, `textSelection(.enabled)`, só no cartão normal sem desfecho; na linha compacta, filtrar `.permitirSempre` dos botões.
- [ ] **Passo 2: ver passar** — `swift build` + `scripts/montar-app.sh` → 0 erros.
- [ ] **Passo 3: commit** — `feat: linha da regra e botão Sempre permitir no cartão (INA-F48)`

### Tarefa 5: documentação

**Risco:** não
**Depende de:** Tarefa 2
**Arquivos:**
- Mudar: `docs/contratos.md` (tabela de cartões, entrada do hook, saída do hook, Codex)
- Criar: `docs/adr/2026-12-04-sempre-permitir-pelas-regras-locais.md`

- [ ] **Passo 1:** contratos: `permission_suggestions` na entrada; a saída `permitirSempre`; quando o botão aparece; Codex sem botão e o motivo. ADR: destino `localSettings` (medido no worktree), Claude Code grava o arquivo, filtros, alternativas (userSettings, session, Inari gravar o arquivo).
- [ ] **Passo 2: commit** — `docs: contrato e ADR do Sempre permitir (INA-F48)`

## Ondas

Onda 1: Tarefa 1 · Onda 2: Tarefa 2 · Onda 3: Tarefas 3, 5 · Onda 4: Tarefa 4

## Prova real (depois do gate, com a vez da orquestradora)

1. Copiar `build/Inari.app` desta branch para `~/Applications/Inari.app` (os hooks do Claude apontam para o `inari-hook` de lá) e abrir.
2. Num repositório descartável com worktree (scratchpad), rodar o Claude Code do app em modo `default` com os hooks do usuário e pedir `swift --version`.
3. Cartão mostra Permitir, Negar, Sempre permitir e a linha cinza da regra; clicar Sempre permitir.
4. Conferir `.claude/settings.local.json` do repositório principal descartável com a regra; repetir o comando no worktree → sem cartão.
5. Pedir `git push origin nada` → linha laranja; clicar Negar.
6. Rodar `scripts/voltar-para-develop.sh` e avisar a orquestradora.

## Andamento

Tarefa 1: feita (commit 0367899, `swift test --filter "RegraDeSempreTests|EventoDeHookTests|DecisaoTests"` → 37 passando)
Tarefa 2: feita (commit 1434f4b, mesmo comando)
Tarefa 5: feita (commit 622f5b2)
Tarefa 3: feita (commit e7599b1, `swift test --filter "ModeloDeCartaoTests|InteracaoTests|TecladoDaIlhaTests"` → 54 passando)
Tarefa 4: feita (commit 17a5aa7, `swift build` + `scripts/montar-app.sh` ok; `swift test` 798/798)
Revisão (orquestracao:revisor): 1 crítico (curinga no caminho alarga a regra), 4 importantes (maiúsculas no APFS, aviso que falha com invólucros/atribuições, premissa do hook no ADR, Sempre no lugar do Negar) — corrigidos na rodada seguinte.
Decisão: `start_session` sem botão — o cartão "Sessão sugerida" (INA-F20) depende desse pedido — custo se errado: um `if` a menos.
Decisão: arquivos que o Claude Code trata como perigosos (`.mcp.json`, `.husky`, `.vscode`, `.gitconfig`, `.gitmodules`) entram na lista sem botão — mesmo motivo de `.claude`/`.git` — custo se errado: operador aprova esses um a um.
Menor (adiado): sugestão do Claude Code com destino `session` vira `localSettings` (só Bash é lido; não medido quando ocorre).
Menor (adiado): regra divergente no hook responde só `allow` e o cartão diz "Sempre permitido".
Menor (adiado): medir se o `cwd` do hook acompanha um `cd` (âncora de `/caminho` nas regras de arquivo).
Decisão: os menores 1 (`Bash(*)` vazio), 5 (symlink) e 7 (arquivos perigosos do Claude Code) foram corrigidos na mesma rodada — fecham regra mais larga que a mostrada, que é o critério do item — custo se errado: nenhum além de menos botões.
