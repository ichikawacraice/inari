# Guia de primeira abertura (INA-F95) — plano

## Desenho

**Intenção.** Quem abre o Inari pela primeira vez não sabe que precisa instalar os hooks do Claude Code, nem que duas permissões do macOS destravam partes do app. Sem hooks, o Inari não recebe nada e parece quebrado. O guia leva a pessoa do zero ao app funcionando em poucos cliques e ensina o básico da ilha.

**Objetivos.**
- App limpo abre o guia sozinho; app já configurado não; Ajustes › Geral reabre.
- Hooks instalados pelo guia são exatamente os dos Ajustes (a mesma `HooksView`, o mesmo `InstaladorDeHooks`).
- Cada permissão mostra o estado ao vivo e um botão que pede (ou abre o painel do Sistema).
- Capturas de cada passo em `docs/imagens/guia/` (a INA-F96 usa no README).

**Não-objetivos.** Mexer no `README.md` (INA-F96). Pedir permissões que o app não usa. Tutorial interativo dentro da ilha.

**Anti-objetivos.** Guia que reaparece para quem já usa o app (o operador); guia que trava o app até ser concluído; gravar no `settings.json` sem o clique da pessoa.

**Abordagens.**
1. **Janela própria do macOS, passo a passo (escolhida).** Janela comum (como a de Configurações), cinco passos com Voltar/Continuar e um indicador de passos. Cabe texto, botões e o retorno do Ajustes do Sistema; a ilha segue funcionando por trás.
2. Guia dentro da ilha, como aba. A ilha é pequena e recolhe ao perder o foco — e pedir permissão leva a pessoa ao Ajustes do Sistema, o que a recolheria no meio do passo.
3. Só um alerta (`NSAlert`) com links para os Ajustes. Barato, mas não ensina o básico nem mostra estado.

**Passos.**
1. *Boas-vindas* — a raposinha parada, "O Inari mostra no notch o que o Claude Code precisa de você" e o que vem a seguir.
2. *Hooks* — `HooksView(produto: .claude)` num `Form`; abaixo, recolhido, "Também usa o Codex?" com `HooksView(produto: .codex)`.
3. *Permissões* — Notificações (avisos das donas; botão "Permitir" pede, ou "Abrir Ajustes do Sistema" se já negado) e Acessibilidade (botões do app do Claude; botão "Permitir na Acessibilidade" chama `ApertadorDoClaude.pedirPermissao()`). Estado relido a cada 1 s enquanto o passo está à vista. Ambas opcionais.
4. *O básico* — quatro blocos: a pílula e o atalho (`ajustes.atalho.rotulo`); cartões de permissão (Permitir/Negar, Enter/Esc); abas Perguntas e Sessões; a raposinha.
5. *Pronto* — resumo do que está feito/pendente e "Começar a usar" (fecha). "Configurações › Geral reabre este guia."
Passo já satisfeito ganha ✓ no indicador. "Pular guia" em todo passo.

**Quando abre.** `deveAbrirGuia(guiaVisto:temHooks:)` = `!guiaVisto && !temHooks`. `temHooks` = algum hook do Inari no `~/.claude/settings.json` (qualquer caminho de `inari-hook`, não só o deste build). Ao abrir pela primeira vez, ou ao detectar hooks, grava `guiaVisto = true`: fechar no meio não faz voltar; os Ajustes reabrem.

**Capturas.** `Inari --capturar-guia <pasta>` desenha cada passo fora da tela (`cacheDisplay`) e grava `1-boas-vindas.png` … `5-pronto.png`, sem precisar de permissão de gravação de tela. Reproduzível por quem atualizar o README.

**Assumidas, a confirmar** (pergunta ao operador registrada; o trabalho segue):
- Janela própria, não aba da ilha.
- Codex no mesmo passo, recolhido.
- Só Notificações e Acessibilidade. A Automação (o `osascript` que fecha o Claude na troca de conta) o macOS pede sozinho no primeiro uso; o guia não a cita.
- Quem já tem hooks do Inari nunca vê o guia sozinho.

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** guia de primeira abertura em janela própria: hooks, permissões, o básico.
**Arquitetura:** a regra (quando abrir, ordem dos passos, hooks presentes) é pura e mora no `InariNucleo`; a janela e as telas moram em `Sources/Inari/Guia/`, reaproveitando `HooksView` e `ApertadorDoClaude`. O `AppDelegate` decide abrir na partida; Ajustes › Geral chama `modelo.abrirGuia()`.
**Stack:** Swift 6, SwiftPM, SwiftUI + AppKit, swift-testing, UserNotifications, ApplicationServices.
**Branch:** `f95-guia-primeira-abertura` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Restrições globais
- Textos por `tr(pt, en)`; identificadores em português sem acento.
- Nada de Xcode: `swift build`, `swift test`, `scripts/montar-app.sh`.
- O guia nunca grava no `settings.json` sem clique (só a `HooksView` grava).
- Acessível: botões com rótulo, passo anunciado ao VoiceOver (`accessibilityLabel` do indicador "Passo 2 de 5: Hooks"), Return = Continuar, Esc = Pular.

## Foco de revisão
- Operador com hooks instalados por outro build (caminho diferente) → guia não abre (teste de `temHooksDoInari` com outro caminho).
- `settings.json` inválido ou ausente → `temHooksDoInari` é `false`, sem lançar (teste).
- Ajustes antigos sem a chave `guiaVisto` → `false` (teste).
- Fechar a janela no passo 2 → não reabre na próxima abertura (`guiaVisto` gravado ao abrir).
- Notificação já negada → botão vira "Abrir Ajustes do Sistema", não pede de novo em silêncio.

## Decisões assumidas
- As quatro do Desenho. Custo se errado: mover a tela para outro lugar, a regra pura fica.
- Releitura das permissões a cada 1 s só com o passo 3 à vista (custo desprezível; o macOS não avisa a mudança de Acessibilidade).

### Tarefa 1: regra pura no núcleo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/GuiaDePrimeiraAbertura.swift`
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift` (campo `guiaVisto`, CodingKeys, decode/encode)
- Mudar: `Sources/InariNucleo/InstaladorDeHooks.swift` (estático `temHooksDoInari`)
- Teste: `Tests/InariNucleoTests/GuiaDePrimeiraAberturaTests.swift`, `Tests/InariNucleoTests/AjustesDoInariTests.swift`, `Tests/InariNucleoTests/InstaladorDeHooksTests.swift`

**Interfaces:**
- Produz:
  - `public var guiaVisto: Bool` em `AjustesDoInari` (padrão `false`; chave ausente → `false`).
  - `public static func temHooksDoInari(_ dados: Data?) -> Bool` em `InstaladorDeHooks` — `true` se algum item de qualquer evento em `hooks` é do Inari (mesma regra de `itemEhDoInari`); `nil`/JSON inválido → `false`.
  - `public enum PassoDoGuia: Int, CaseIterable, Sendable { case boasVindas, hooks, permissoes, basico, pronto }` com `var proximo: PassoDoGuia?`, `var anterior: PassoDoGuia?`, `var numero: Int` (1…5).
  - `public func deveAbrirGuia(guiaVisto: Bool, temHooks: Bool) -> Bool`.

- [x] **Passo 1: testes que falham**
  - `GuiaDePrimeiraAberturaTests.abreSoNoAppLimpo`: `deveAbrirGuia(false,false) == true`; `(true,false)`, `(false,true)`, `(true,true)` → `false`.
  - `GuiaDePrimeiraAberturaTests.ordemDosPassos`: `.boasVindas.proximo == .hooks`, `.pronto.proximo == nil`, `.boasVindas.anterior == nil`, `.pronto.numero == 5`.
  - `AjustesDoInariTests.guiaVistoAusenteEhFalsoEVolta`: `decodificar("{}").guiaVisto == false`; codificar com `true` e decodificar → `true`.
  - `InstaladorDeHooksTests.temHooksDoInari`: dados de `InstaladorDeHooks(caminhoDoHook: "/a/Inari.app/Contents/Helpers/inari-hook").comHooks(nil)` → `true`; o mesmo JSON avaliado sem saber o caminho (outro build) → `true`; `{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"outro"}]}]}}` → `false`; `nil` → `false`; `Data("x".utf8)` → `false`.
- [x] **Passo 2: ver falhar** — `swift test --filter "GuiaDePrimeiraAberturaTests|AjustesDoInariTests|InstaladorDeHooksTests"` → erro de compilação (símbolos ausentes).
- [x] **Passo 3: implementar** as interfaces acima.
- [x] **Passo 4: ver passar** — mesmo comando + `swift build` → PASS, 0 erros.
- [x] **Passo 5: commit** — `feat: regra do guia de primeira abertura (INA-F95)`

### Tarefa 2: janela e telas do guia

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/Inari/Guia/JanelaDoGuia.swift` — `@MainActor final class JanelaDoGuia { init(modelo: ModeloDoApp); func abrir(); func fechar() }`, janela 620×520 não redimensionável, `isReleasedWhenClosed = false`, título "Bem-vindo ao Inari", `ComIdioma` como as Configurações, ativa o app ao abrir.
- Criar: `Sources/Inari/Guia/GuiaView.swift` — `struct GuiaView: View { let modelo: ModeloDoApp; let aoFechar: () -> Void; @State var passo: PassoDoGuia }` (o `init` aceita `passo` inicial, para as capturas); indicador de passos com ✓, conteúdo do passo, rodapé Pular / Voltar / Continuar (no `.pronto`: "Começar a usar").
- Criar: `Sources/Inari/Guia/PermissoesDoSistema.swift` — `@MainActor @Observable final class PermissoesDoSistema { var notificacoes: EstadoDaPermissao; var acessibilidade: Bool; func reler() async; func pedirNotificacoes() async; func abrirAjustesDeNotificacoes() }`, `enum EstadoDaPermissao { case naoPedida, permitida, negada }` (de `UNUserNotificationCenter.notificationSettings().authorizationStatus`; sem bundle → `.naoPedida` e botão desabilitado). Painel: `x-apple.systempreferences:com.apple.Notifications-Settings.extension`.
- Mudar: `Sources/Inari/ModeloDoApp.swift` — `@ObservationIgnored var abrirGuia: () -> Void = {}`.
- Mudar: `Sources/Inari/AppInari.swift` — em `iniciar()`: cria `JanelaDoGuia`, liga `modelo.abrirGuia`, lê `Caminhos.ajustesDoClaude`; se `deveAbrirGuia(...)` abre; se `deveAbrirGuia` ou `temHooks`, grava `modelo.ajustes.guiaVisto = true`.
- Mudar: `Sources/Inari/Configuracoes/SecaoGeral.swift` — seção com botão "Abrir o guia de primeira abertura" → `modelo.abrirGuia()`.
- Mudar: `Sources/Inari/Configuracoes/Hooks.swift` — só se preciso expor algo (a `HooksView` é reaproveitada como está).

- [x] **Passo 1: implementar** as peças acima (tela: sem teste de unidade; a regra já está testada na Tarefa 1).
- [x] **Passo 2: ver compilar** — `swift build` → 0 erros; `swift test --filter "GuiaDePrimeiraAberturaTests"` → PASS.
- [x] **Passo 3: commit** — `feat: janela do guia de primeira abertura (INA-F95)`

### Tarefa 3: capturas de cada passo

**Risco:** não
**Depende de:** Tarefa 2
**Arquivos:**
- Mudar: `Sources/Inari/AppInari.swift` — `--capturar-guia <pasta>` antes de fechar outros Inaris (como `--conferir-acessibilidade`): para cada `PassoDoGuia`, `NSHostingView(GuiaView(..., passo:))` 620×520 em janela fora da tela, `layoutSubtreeIfNeeded`, `bitmapImageRepForCachingDisplay` + `cacheDisplay`, PNG `<numero>-<nome>.png` (nomes: `boas-vindas`, `hooks`, `permissoes`, `basico`, `pronto`); sai com 0.
- Criar: `docs/imagens/guia/*.png` (geradas).

- [x] **Passo 1: implementar** a opção.
- [x] **Passo 2: gerar** — `scripts/montar-app.sh && build/Inari.app/Contents/MacOS/Inari --capturar-guia docs/imagens/guia` → 5 PNGs não vazios; conferir cada um a olho.
- [x] **Passo 3: commit** — `docs: capturas do guia de primeira abertura (INA-F95)`

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2 · Onda 3: Tarefa 3

## Andamento
- Pré-voo: Tarefa 2 consome `PassoDoGuia`, `deveAbrirGuia`, `temHooksDoInari`, `guiaVisto` da Tarefa 1 — batem.
- Tarefa 1: feita (onda 1, commit c5521e3, `swift test --filter "GuiaDePrimeiraAberturaTests|AjustesDoInariTests|InstaladorDeHooksTests"` → 47 passaram).
- Decisão: Tarefas 2 e 3 escritas pela coordenadora, não pelo executor — tela nova com escolhas de texto e layout que o plano não fixava — custo: nenhum além de contexto.
- Decisão: `GuiaView` recebe `atalho` e `PermissoesDoSistema` em vez do `ModeloDoApp` inteiro — as capturas montam a tela sem subir o modelo — custo: nenhum.
- Decisão: `HooksView` ganhou `arquivo:` (só leitura do estado, o nome mostrado segue o real) e `eventosRecolhidos:` (a lista de 11 eventos escondia o botão Instalar) — Ajustes seguem iguais — custo: nenhum.
- Tarefa 2: feita (onda 2, commit e741ad1, `swift build` → 0 avisos).
- Tarefa 3: feita (onda 3, commit fd9fedd, `--capturar-guia docs/imagens/guia` → 5 PNGs 1280×1080 conferidos a olho).
- Prova real: build com `CFFIXED_USER_HOME` numa casa vazia (sem `~/.claude/settings.json`) → janela 640×568 do guia na tela; segunda abertura → só a pílula. `guiaVisto=true` gravado.
- Gate: `swift test` → 1250 passaram; `swift build` ok; `scripts/montar-app.sh` ok.
