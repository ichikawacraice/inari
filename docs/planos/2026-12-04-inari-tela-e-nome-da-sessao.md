# Ilha na tela escolhida e nome da sessão no cartão (INA-F9) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — conserto de dois defeitos com o comportamento esperado já dito pelo operador; a única escolha nova (instância única) vai em Decisões assumidas.

**Objetivo:** com "tela principal" escolhida o aviso abre na tela principal; o cartão mostra o título da sessão como na barra lateral do app; um segundo Inari não fica aberto pela metade.
**Arquitetura:** leitura do título no núcleo (`TituloDaSessao.swift`, só leitura, validada na borda) e uma cache curta no app; instância única resolvida no `AppDelegate` antes de abrir o canal.
**Stack:** Swift 6, SwiftPM, Swift Testing, AppKit.
**Branch:** `f9-tela-e-nome` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Causas medidas (orquestracao:depurar)

1. **Tela errada.** Medido em 04/12 ~09:20 (SP): ajuste gravado `"tela":"principal"` (`defaults` de `dev.ichikawa.inari`); `NSScreen.screens[0]` = LG ULTRAWIDE (a da barra de menus), notebook no índice 1 com notch. A ilha da instância única de agora está em x=1540…1900 (LG). A escolha (`escolherTela`) está certa. Às 09:05 havia **dois Inari** (orquestradora): o antigo (PID 12242, de `worktrees/inari/ilha-70aa82`, aberto 02:37, sem a pasta de recursos → "sem raposinha") segurava o `inari.sock` e mostrava os cartões; o novo (45099) ficou sem canal (`ErroDeSocket.emUso`). Cada processo lê os ajustes só ao abrir (`ModeloDoApp.carregarAjustes`) e não relê: o antigo seguia com o ajuste de antes ("MacBook (com notch)", o padrão) → notebook. Causa: duas instâncias, com a que recebe os avisos usando ajuste velho.
2. **Nome da sessão.** O cabeçalho é `projeto · 6 caracteres do id` por construção (`ModeloDeCartao.swift`, `cartao(de:)`); nada lê o título. O título da barra lateral está em `~/Library/Application Support/Claude/claude-code-sessions/<conta>/<org>/<CLAUDE_CODE_HOST_SESSION_ID>.json`, chave `title` (com `titleSetAtMs`); a mesma sessão pode ter cópia em mais de uma conta (troca de conta copia a entrada).

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Arquivos do app do Claude: só leitura; formato desconhecido → `nil`, nunca erro na tela.
- `ModeloDeCartao.swift`/`CartaoView.swift` são área do INA-F5: mudança mínima.

## Foco de revisão
- Id da sessão com `/` ou `..` não pode virar caminho fora da pasta (teste).
- Título vazio, só espaço, não-texto ou JSON quebrado → reserva `projeto · id` (teste).
- Duas cópias da mesma sessão em contas diferentes → a de `titleSetAtMs` maior (teste).
- Ler arquivo no `body` do SwiftUI a cada quadro: cache com validade.
- Fechar o Inari antigo no meio de uma troca de conta: não forçar; esperar com prazo.

## Decisões assumidas
- *Assumida, a confirmar:* o cabeçalho mostra **só o título** (como a barra lateral); pasta e id completo seguem na dica do cabeçalho. Custo se errado: trocar uma linha.
- *Assumida, a confirmar:* **o Inari novo fecha o antigo** (pede `terminate`, espera até 10 s; se o antigo não sair — troca de conta em curso — o novo sai). Motivo: o fluxo de desenvolvimento é montar e abrir o build novo; quem abre quer o novo. Custo se errado: inverter a regra numa função.
- Sem reler ajustes entre processos: com uma instância só, não há o que reler.

### Tarefa 1: título da sessão no núcleo e no cartão

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/TituloDaSessao.swift`
- Mudar: `Sources/InariNucleo/ModeloDeCartao.swift` (`cartao(de:)` ganha `tituloDaSessao: String? = nil`)
- Teste: `Tests/InariNucleoTests/TituloDaSessaoTests.swift`, `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`

**Interfaces:**
- Produz: `public func tituloDaSessao(_ sessaoDoApp: String?, em raiz: URL) -> String?` e `cartao(de: Pendencia, tituloDaSessao: String? = nil)`.

- [ ] Testes: acha o título em `<conta>/<org>/<id>.json`; duas cópias → maior `titleSetAtMs`; id inseguro (`local_../x`, vazio, `nil`) → `nil`; título vazio/espaço/não-texto/JSON quebrado → `nil`; cartão com título → `cabecalho == título`; sem título → reserva de hoje.
- [ ] Ver falhar; implementar; ver passar (`swift test --filter "TituloDaSessaoTests|ModeloDeCartaoTests"` + `swift build`).
- [ ] Commit `fix: cartão mostra o título da sessão`.

### Tarefa 2: cache do título no app

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/Inari/Telas/TitulosDeSessao.swift` (`@MainActor final class TitulosDeSessao`, `static let compartilhado`, `func titulo(de: String?) -> String?`, validade de 30 s por id, raiz `PastaDoApp.padrao/claude-code-sessions`)
- Mudar: `Sources/Inari/Telas/CartaoView.swift:15`

- [ ] `swift build`; commit junto da Tarefa 1.

### Tarefa 3: uma instância só

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/InstanciaUnica.swift` (`public func outrasInstancias(_ pids: [Int32], atual: Int32) -> [Int32]`)
- Mudar: `Sources/Inari/AppInari.swift` (antes de `modelo.iniciar()`, fecha as outras instâncias do mesmo `bundleIdentifier`)
- Teste: `Tests/InariNucleoTests/InstanciaUnicaTests.swift`

- [ ] Teste: exclui o próprio pid, mantém os outros, lista vazia → vazia.
- [ ] Implementar; `swift test --filter InstanciaUnicaTests` + `swift build`; commit `fix: Inari novo fecha o antigo`.

## Ondas
Onda 1: Tarefas 1, 3 · Onda 2: Tarefa 2
