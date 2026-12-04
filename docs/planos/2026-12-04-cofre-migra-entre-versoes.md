# Cofre migra a chave entre versões do ajudante e avisa quando precisa de permissão (INA-F39) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief da orquestradora já decide o comportamento (migração sem aviso entre versões do ajudante; aviso proativo quando a permissão for inevitável; nunca tocar "Claude Safe Storage").

**Objetivo:** a troca de versão do `inari-cofre` nunca pede permissão de novo, e quando a permissão é inevitável o Inari avisa sozinho.
**Arquitetura:** um `CofreComMigracao` (InariNucleo) embrulha o cofre da versão atual e os ajudantes de outras versões ainda instalados: lê do atual; se não há chave, lê de um outro, grava no atual, apaga o item velho e só então apaga os binários velhos. O `LeitorDeCotas` não muda. Na tela, uma regra pura (`PedidoDePermissao`) decide quando mostrar "Permitir leitura" e abrir a aba Contas.
**Stack:** Swift 6, SwiftPM, Swift Testing, Security.framework (só no ajudante).
**Branch:** `f39-cofre-migracao` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Causa medida (depurar, 04/12)

Detalhe em `side-session-notes/…/INA-F39-medicao.md`. Desde 14:47 o item do cofre nunca foi apagado e as 30 aberturas com cofre retomaram a chave sem gesto. As cotas pararam só (1) na primeira guarda da F31 (14:47, inevitável) e (2) quando uma sessão abriu um build de branch anterior à F31 (14:53–14:58), que não tem cofre. Lacunas reais que este plano fecha: subir `AjudanteDoCofre.versao` perde a chave; `instalar` apaga os binários de outras versões antes de qualquer migração (inclusive versões mais novas, num build mais velho); e sem chave o Inari fica em silêncio.

## Restrições globais

- Nunca tocar o item "Claude Safe Storage" (é do app do Claude).
- Chave só pela entrada/saída do ajudante, nunca por argumento; nada de chave em log, mensagem ou arquivo.
- O código do `inari-cofre` (`Sources/inari-cofre/main.swift`) não muda neste item; `AjudanteDoCofre.versao` fica 1 no merge.
- Textos da interface em PT-BR; identificadores em português sem acento.
- Nenhum teste toca o Keychain real (scripts de shell e `CofreFalso`, como já é).

## Foco de revisão

- Ajudante velho apaga o item do novo ao rodar `apagar` (o v1 tenta apagar "as outras" contas): depois de apagar os velhos, o atual é relido e regravado se sumiu. Teste na Tarefa 2.
- Gravar no atual falha: os itens e binários velhos ficam intactos (a próxima abertura tenta de novo). Teste na Tarefa 2.
- Build mais velho com cofre novo instalado (downgrade): a migração também lê de versões maiores. Teste na Tarefa 1 (`outras`) e 2.
- Binário de outra versão que não confere com o requisito do cofre nunca é executado. Wiring na Tarefa 2 (filtro por `confere`).
- Aviso de permissão não reabre a ilha a cada volta do laço: só na transição para "precisa". Tarefa 3.

## Decisões assumidas

- *Assumida, a confirmar:* a migração lê também de versões **maiores** que a atual (downgrade de build de prova ou de branch velha). Custo se errado: nenhum, só um processo a mais quando falta a chave.
- *Assumida, a confirmar:* sem chave, o Inari **não** abre sozinho o aviso do macOS: mostra "Permitir leitura" na aba Contas e abre a ilha nela uma vez. O aviso do macOS só sai com o clique. Custo se errado: o operador queria o aviso direto; muda numa linha (`lerCotas()` na transição).
- *Assumida, a confirmar:* `versao` fica 1 no merge; a prova sobe para 2 só no build de prova e depois volta (prova os dois sentidos).

### Tarefa 1: guardar devolve se gravou; instalar deixa as outras versões

**Risco:** sim — segredo (cofre do Keychain)
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Cofre.swift` (protocolo `CofreDaChave`)
- Mudar: `Sources/InariNucleo/CofreNoAjudante.swift`
- Mudar: `Sources/InariNucleo/LeitorDeCotas.swift` (só se o compilador pedir `_ =` no `guardar`)
- Teste: `Tests/InariNucleoTests/CofreNoAjudanteTests.swift`, `Tests/InariNucleoTests/LeitorDeCotasTests.swift` (o `CofreFalso` passa a devolver `Bool`)

**Interfaces:**
- Produz: `@discardableResult func guardar(_ chave: ChaveDoApp) async -> Bool` no protocolo (verdadeiro só se o ajudante saiu com 0).
- Produz: `AjudanteDoCofre.instalar(origem:pasta:versao:confere:) -> URL?` **sem** apagar as outras versões.
- Produz: `public static func outras(em pasta: URL, menos versao: Int = versao) -> [URL]` — arquivos `inari-cofre-v<N>` com N inteiro ≠ `versao`, ordenados do N maior para o menor; nome que não termina em inteiro fica fora.
- Produz: `public static func apagarOutras(em pasta: URL, menos versao: Int = versao)` (hoje privado, passa a público e a receber a versão).

- [x] **Passo 1: testes que falham** — `guardarDevolveVerdadeiroSoComSaidaZero` (script `cat >/dev/null; exit 0` → `true`; `exit 1` → `false`; executável inexistente → `false`); `instalarMantemAsOutrasVersoes` (substitui `apagaAsOutrasVersoes`: `v2` continua "ANTIGO" depois de instalar a `v3`); `outrasListaDaMaiorParaAMenor` (pasta com `v1`, `v4`, `v3` instalada, `inari-cofre-vX`, `outro` → `outras(em:, menos: 3)` = `[v4, v1]`); `apagarOutrasDeixaSoAAtual`.
- [x] **Passo 2: ver falhar** — `swift test --filter "CofreNoAjudanteTests|InstalacaoDoAjudanteTests"` → FAIL (não compila: `outras` não existe).
- [x] **Passo 3: implementar** nos arquivos acima; `CofreFalso.guardar` devolve `true`.
- [x] **Passo 4: ver passar** — `swift test --filter "CofreNoAjudanteTests|InstalacaoDoAjudanteTests|LeitorDeCotasTests"` + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `refactor: guardar do cofre diz se gravou e a instalação mantém as outras versões (INA-F39)`

### Tarefa 2: CofreComMigracao e ligação no app

**Risco:** sim — segredo (move a chave entre itens do Keychain)
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/CofreComMigracao.swift`
- Mudar: `Sources/Inari/ModeloDeContas.swift` (`prepararCofre`)
- Teste: `Tests/InariNucleoTests/CofreComMigracaoTests.swift`

**Interfaces:**
- Consome: `CofreDaChave` (Tarefa 1), `AjudanteDoCofre.outras/apagarOutras`.
- Produz:
  ```swift
  public struct CofreComMigracao: CofreDaChave {
      public init(atual: any CofreDaChave, outros: [any CofreDaChave], limparOutros: @escaping @Sendable () -> Void)
  }
  ```
  - `ler()`: chave do `atual` → se houver `outros`, `migrar(chave)` (regrava no atual, apaga os itens velhos, confere e limpa os binários) e devolve. Sem chave no atual: para cada `outro` em ordem, o primeiro que devolve chave → `migrar(chave)` e devolve a chave (mesmo se a migração falhar: ela já está na memória). Nenhum → `nil`.
  - `guardar(c)`: `migrar(c)`.
  - `migrar(c) -> Bool` (privado): `atual.guardar(c)` falhou → `false`, **sem** tocar nos outros. Senão `apagar()` em cada outro; `atual.ler()` vazio → `atual.guardar(c)` de novo (falhou → `false`, sem limpar arquivos); por fim `limparOutros()` e `true`. Toda chave lida só para conferir é descartada (`descartar()`).
  - `apagar()`: `atual.apagar()`, `apagar()` em cada outro, `limparOutros()`.
  - Sem `outros`, se comporta exatamente como o `atual` (não chama `limparOutros`).
- Produz (app): `prepararCofre()` monta `CofreComMigracao(atual: CofreNoAjudante(executavel: instalado), outros: AjudanteDoCofre.outras(em: pasta).filter(confere).map { CofreNoAjudante(executavel: $0) }, limparOutros: { AjudanteDoCofre.apagarOutras(em: pasta) })`; o retorno vira `(any CofreDaChave)?`. Binário de outra versão que não confere não entra em `outros` (é apagado pelo `limparOutros` quando a chave estiver segura no atual).

- [x] **Passo 1: testes que falham** (com um `CofreRegistrado` de teste: actor com chave opcional, `guardarFalha: Bool`, registro de chamadas, e opção "ao apagar, apaga também o atual" para simular o v1):
  - `lerDoAtualNaoLeOOutroMasLimpa` — atual tem chave; o outro não recebe `ler`, recebe `apagar`; `limparOutros` 1×.
  - `lerSemChaveNoAtualMigraDoOutro` — atual vazio, outro com chave K → devolve K; atual passa a ter K; outro recebeu `apagar`; `limparOutros` 1×.
  - `migraDoPrimeiroOutroComChave` — outros [vazio, K2, K3] → devolve K2, o terceiro não é lido.
  - `gravarNoAtualFalhouNaoApagaOsOutros` — atual com `guardarFalha` → devolve K, outro **não** recebeu `apagar`, `limparOutros` 0×.
  - `outroQueApagaOAtualFazRegravar` — outro que ao apagar zera o atual → no fim o atual tem K e `limparOutros` 1×.
  - `semChaveEmLugarNenhumEhNil` — `limparOutros` 0×.
  - `apagarApagaTodosELimpa`.
  - `guardarDaLeituraComGestoTambemLimpaOsOutros` — `guardar(K)` com outro existente → outro recebeu `apagar`, `limparOutros` 1×, devolve `true`.
- [x] **Passo 2: ver falhar** — `swift test --filter CofreComMigracaoTests` → FAIL (`CofreComMigracao` não existe).
- [x] **Passo 3: implementar** `CofreComMigracao.swift` e trocar `prepararCofre()`.
- [x] **Passo 4: ver passar** — `swift test --filter "CofreComMigracaoTests|LeitorDeCotasTests"` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: cofre migra a chave do ajudante de outra versão sem pedir permissão (INA-F39)`

### Tarefa 3: aviso proativo quando a permissão é inevitável

**Risco:** não
**Depende de:** Tarefa 2 (mesmo `ModeloDeContas.swift`)
**Arquivos:**
- Criar: `Sources/InariNucleo/PedidoDePermissao.swift`
- Mudar: `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/Telas/ContasView.swift`, `Sources/Inari/Configuracoes/SecaoContas.swift`, `Sources/Inari/ModeloDoApp.swift` (`observarAvisoDeCota`)
- Teste: `Tests/InariNucleoTests/PedidoDePermissaoTests.swift`

**Interfaces:**
- Produz: `public enum PedidoDePermissao { public static func precisa(estado: EstadoDaChave, temContas: Bool, retomadaTentada: Bool) -> Bool }` — verdadeiro quando `retomadaTentada && temContas` e `estado` é `.sem` ou `.negada`; falso em `.pronta` e `.lendo`.
- Produz (app): `ModeloDeContas.precisaPermitir: Bool` (`private(set)`), recalculado no laço depois do primeiro `retomar`, em `concluir` e em `montarLinhas`; `retomadaTentada` vira verdadeiro depois do primeiro `retomar` do laço. `temContas` = `!linhas.isEmpty`.
- Texto exato (ContasView, acima das linhas, laranja; quando `precisaPermitir`, ele aparece no lugar da `mensagem`): `As cotas pararam de ser lidas. Clique em Permitir leitura e escolha Permitir no aviso do macOS.`
- Botão: quando `precisaPermitir` e não está lendo, o rótulo "Ler cotas" vira `Permitir leitura` (ContasView e SecaoContas), mesma ação `lerCotas()`.
- `ModeloDoApp.observarAvisoDeCota` passa a observar também `contas.precisaPermitir`; na transição `false → true` chama `pedirParaAbrir(aba: .contas)` (uma vez; não reabre enquanto continuar `true`).
- `cotaPerto` inclui `precisaPermitir` (a raposinha fica triste).

- [x] **Passo 1: teste que falha** — `PedidoDePermissaoTests`: tabela com os 4 estados × `temContas` × `retomadaTentada`; só `(.sem | .negada(.negou), true, true)` dão `true`.
- [x] **Passo 2: ver falhar** — `swift test --filter PedidoDePermissaoTests` → FAIL (não existe).
- [x] **Passo 3: implementar** a regra e a ligação nos arquivos acima.
- [x] **Passo 4: ver passar** — `swift test --filter PedidoDePermissaoTests` + `swift build` → PASS.
- [x] **Passo 5: commit** — `feat: Inari avisa e abre Contas quando precisa de permissão para ler as cotas (INA-F39)`

### Tarefa 4: ADR e prova no app (sessão que coordena)

**Risco:** sim — segredo (prova com o Keychain real)
**Depende de:** Tarefas 1–3
**Arquivos:**
- Mudar: `docs/adr/2026-12-04-chave-das-cotas-no-ajudante-fixo.md` (Decisão: migração entre versões; Consequências: subir a versão não pede mais permissão; builds de branch anterior à F39 ainda apagam o ajudante de outra versão; o aviso proativo)
- Mudar: comentário de `AjudanteDoCofre.versao`

- [x] Prova A: build com `versao = 2` (só local, não commitado) → abrir → conferir nos logs `inari-cofre`: v2 `ler` vazio, v1 `ler`, v2 `guardar`, v1 `apagar`; pasta só com `v2`; Inari foi à rede sem gesto; item `chave-<cdhash v2>` presente.
- [x] Prova B: build do commit final (`versao = 1`) → migra de volta v2→v1 sem gesto (mesma conferência).
- [x] Gate: `swift test` + `swift build` + `scripts/montar-app.sh`.
- [ ] Depois do merge: `scripts/voltar-para-develop.sh` (o v1 instalado pela Prova B confere e fica).

## Ondas

Onda 1: Tarefa 1
Onda 2: Tarefa 2
Onda 3: Tarefa 3
Onda 4: Tarefa 4

## Andamento

- Tarefas 1–3: commits 9c39d6f, 09ee97b, baa493d; ADR em fe5bbf1.
- Prova A (18:02–18:03 SP): logs `inari-cofre` com v2 `ler` vazio → v1 `ler` → v2 `guardar` → v1 `apagar` → v2 `ler`; Inari foi à rede no mesmo segundo. Um build de worktree anterior à F39 abriu no meio e apagou o v2; reposto e a migração v2→v1 (Prova B) passou às 18:03:40 sem gesto.
- Aviso proativo (build ad hoc, 18:04): a ilha não abriu porque havia 1 aviso pendente (regra antiga: não abre em Contas com aviso). Sem aviso, abriu sozinha em Contas com o texto e "Permitir leitura" (18:07).
- Gate: 615 testes, `swift build`, `montar-app.sh` assinado (Inari Dev Local); build assinado leu as cotas sem gesto às 18:08:37.
- Revisão (`orquestracao:revisor`): corrigir antes. Corrigidos: Importante 1 (com a chave já no atual, não regrava; ADR diz que o ajudante apaga os outros itens mesmo quando a gravação falha), Importante 2 (a `mensagem` da aba tem a vez sobre o aviso; `.semSecurity` não pede permissão), Menor 2 (`chaveNoCofre` = resultado do `guardar`), Menor 3 (sem cofre não avisa; texto "não estão sendo lidas"), Menor 4 (teste com valores fixos).
- Decisão: `apagarOutras()` do ajudante roda mesmo quando `SecItemAdd` falha — fica, porque mudar o ajudante muda o cdhash e exige subir para v2 com prova nova — custo se errado: falha rara de gravação perde a chave e pede um clique.
- Decisão: lista `outros` fica a da abertura (Menor 1) — o binário velho só recebe `apagar`, nunca a chave — custo se errado: processos inúteis depois da limpeza.
- Decisão: binário de outra versão que não confere fica na pasta quando não há outro válido (Menor 5) — nunca é executado — custo: alguns KB.
