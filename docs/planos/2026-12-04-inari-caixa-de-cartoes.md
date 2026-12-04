# INA-F5 · Caixa de cartões por arquivo — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** um JSON gravado em `~/Library/Application Support/Inari/caixa/entrada/` vira cartão na ilha (título, caso, se não decidir, recomendação); responder grava `saida/<id>.json`; apagar a entrada tira o cartão.
**Arquitetura:** caminho separado do hook. O núcleo ganha o tipo `CartaoDaCaixa` (validado na borda), a leitura da pasta e a gravação da saída, e um vigia de pasta (`DispatchSource` de vnode). O app guarda a lista lida, mostra um `CartaoDaCaixaView` na aba "Precisa de você" e chama o núcleo para gravar a resposta. A `Caixa` dos cartões de hook não muda.
**Stack:** Swift 6, SwiftUI, Swift Testing.
**Branch:** `f5-caixa-de-cartoes` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter CaixaDeCartoesTests` + `swift build`

## Desenho (aprovado: INA-Q1, opção B do plano v1)

O Inari expõe uma caixa por arquivo e não conhece o kit. Entrada `caixa/entrada/<id>.json`, saída `caixa/saida/<id>.json`. `resposta.tipo`: `texto` (com `padrao`), `opcoes`, `aviso`. Nunca executa comando vindo de cartão. Cartão some quando a entrada é apagada.

## Restrições globais

- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada exige Xcode.
- Entrada externa validada na borda; inválida é ignorada (sem cartão, sem travar o app).
- O Inari só grava em `saida/`; nunca apaga `entrada/` nem `saida/` (quem produz limpa).

## Foco de revisão

- `id` com `/`, `..` ou começo em `.` → cartão recusado (a saída nunca escapa da pasta). Teste na Tarefa 1.
- Arquivo meio escrito (JSON torto) → ignorado agora, aparece na próxima leitura quando ficar inteiro. Teste na Tarefa 1.
- Entrada respondida (já existe `saida/<id>.json`) → não volta como cartão depois de reiniciar o app. Teste na Tarefa 1.
- `expiraEm` no passado → sem cartão. Teste na Tarefa 1.
- Nome do arquivo diferente do `id` → recusado (dois arquivos não disputam a mesma saída). Teste na Tarefa 1.

## Decisões assumidas (*assumida, a confirmar*)

1. **Nome do arquivo = `id`** (`entrada/<id>.json`). Custo se errado: o produtor teria de seguir a regra; já é o que o contrato diz.
2. **`id` seguro:** `[A-Za-z0-9._-]`, 1 a 128 caracteres, sem começar por `.`. Custo: id fora disso não vira cartão.
3. **Entrada até 64 KiB**; maior é ignorada.
4. **Resposta da recomendação** (o que o Enter do INA-F6 vai chamar): `texto` → `padrao`, ou "Sim, siga a recomendação." sem `padrao`; `opcoes` → `padrao` só se for uma das opções; `aviso` → "Ciente".
5. **`respondidoEm`** em ISO 8601 com o fuso de São Paulo (`2026-12-04T09:15:00-03:00`), como o exemplo do contrato.
6. **Saída só com os quatro campos do contrato** (`versao`, `id`, `resposta`, `respondidoEm`).
7. **Respondido some sozinho:** depois de gravar a saída o cartão fica 1 s com "Respondido" e sai, mesmo que o produtor demore a apagar a entrada.

## Tarefas

### Tarefa 1: núcleo — tipo, leitura e saída

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/CaixaDeCartoes.swift`
- Mudar: `Sources/InariNucleo/Caminhos.swift` (acrescentar `caixa`)
- Teste: `Tests/InariNucleoTests/CaixaDeCartoesTests.swift`

**Interfaces — produz:**
- `Caminhos.caixa: URL` → `pastaDeDados/caixa/`
- `public struct CartaoDaCaixa: Sendable, Equatable, Identifiable` com `id, origem, titulo, corpo: String`, `seNaoDecidir, recomendacao, projeto: String?`, `resposta: FormaDaResposta`, `criadoEm: Date?`, `expiraEm: Date?`
- `public enum FormaDaResposta: Sendable, Equatable { case texto(padrao: String?), opcoes([String], padrao: String?), aviso }`
- `public struct CaixaDeCartoes: Sendable { init(raiz: URL); var entrada: URL; var saida: URL; func ler(agora: Date) -> [CartaoDaCaixa]; func responder(_ c: CartaoDaCaixa, com resposta: String, agora: Date) throws }`
- `public func respostaDaRecomendacao(_ c: CartaoDaCaixa) -> String?`
- `public func idSeguroDaCaixa(_ id: String) -> Bool`

- [ ] **Passo 1: testes que falham** (pasta temporária por teste):
  - `cartaoValidoViraCartao`: JSON do contrato (`versao` 1, `resposta.tipo` `texto`, `padrao`) → um cartão com os campos.
  - `ordenaPorCriadoEm` (sem data vai por último).
  - `recusaVersaoDesconhecida` (`versao` 2), `recusaSemTitulo`, `recusaTipoDesconhecido`, `recusaOpcoesVazias`.
  - `recusaIdInseguro`: ids `../x`, `.oculto`, `a/b`, `""` → `idSeguroDaCaixa == false`; arquivo com id `..` não vira cartão.
  - `recusaNomeDiferenteDoId`.
  - `jsonTortoIgnoradoOutrosSeguem`.
  - `expiradoNaoAparece`.
  - `respondidoNaoAparece`: depois de `responder`, `ler` não traz o cartão.
  - `saidaNoContrato`: `responder` grava `saida/<id>.json` com exatamente `versao`=1, `id`, `resposta`, `respondidoEm` terminando em `-03:00`; arquivo 0600.
  - `recomendacao`: texto sem padrão → "Sim, siga a recomendação."; opções com padrão fora da lista → `nil`; aviso → "Ciente".
- [ ] **Passo 2: ver falhar** — `swift test --filter CaixaDeCartoesTests` → não compila (`CaixaDeCartoes` não existe).
- [ ] **Passo 3: implementar** — decodificar com um `Decodable` privado e converter para `CartaoDaCaixa`; datas com `ISO8601DateFormatter` (aceita com e sem fração); gravar com `escreverAtomico`. Ignora arquivo que começa por `.` ou não termina em `.json`.
- [ ] **Passo 4: ver passar** — mesmo comando + `swift build`.
- [ ] **Passo 5: commit** — `feat: caixa de cartões por arquivo no núcleo`

### Tarefa 2: vigia de pasta

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/VigiaDePasta.swift`
- Teste: `Tests/InariNucleoTests/VigiaDePastaTests.swift`

**Interfaces — produz:** `public final class VigiaDePasta: @unchecked Sendable { init(pasta: URL, fila: DispatchQueue, aoMudar: @escaping @Sendable () -> Void); func iniciar(); func parar() }` — cria a pasta (0700) se faltar, abre `O_EVTONLY`, `DispatchSource.makeFileSystemObjectSource(eventMask: [.write, .delete, .rename])`; em `.delete/.rename` reabre.

- [ ] **Passo 1: teste** `avisaQuandoArquivoChega`: grava um arquivo na pasta vigiada e espera o aviso por evento (`confirmation`/`AsyncStream`, prazo 2 s).
- [ ] **Passo 2–4:** falhar, implementar, passar (`swift test --filter VigiaDePastaTests` + `swift build`).
- [ ] **Passo 5: commit** — `feat: vigia de pasta por evento`

### Tarefa 3: app — modelo e cartão na ilha

**Risco:** não
**Depende de:** Tarefas 1 e 2
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Ilha/IlhaView.swift`
- Criar: `Sources/Inari/Telas/CartaoDaCaixaView.swift`

- `ModeloDoApp`: `cartoesDaCaixa: [CartaoDaCaixa]`, `respondidosDaCaixa: [String: String]` (id → "Respondido"/"Ciente"), `caixaMudouEm` na trava de clique, conta em `avisosNaTela`; chegada de id novo → `pedirParaAbrir()` e som. `responderCartao(_ id:, com:, mudouEm:) -> Bool` e `aceitarRecomendacao(_ id:, mudouEm:) -> Bool` (o INA-F6 chama este). Vigia em `entrada/`, releitura no main actor; também relê ao responder.
- `CartaoDaCaixaView`: cabeçalho `projeto · id` e título; caso; "Se não decidir" e "Recomendação" (realçada); botão cheio "Seguir a recomendação" quando `respostaDaRecomendacao` não é `nil`; `texto` → campo + "Enviar"; `opcoes` → um botão por opção; `aviso` → só "Ciente". Respondido: rótulo no lugar dos botões. Compacto: sempre cartão normal.
- [ ] Verificação: `swift build` + prova real (Tarefa 4).
- [ ] Commit — `feat: cartões da caixa na ilha`

### Tarefa 4: contrato e prova real

**Risco:** não
**Depende de:** Tarefa 3
**Arquivos:** Mudar `docs/contratos.md` (seção "Caixa de cartões"; tirar "Os cartões ficam só na memória" do que vale para a caixa; tabela "O que o Inari grava").
- [ ] `scripts/montar-app.sh`, abrir o app, gravar um JSON de exemplo em `entrada/`, conferir cartão, responder, conferir `saida/`, apagar a entrada e ver o cartão sumir.
- [ ] Commit — `docs: contrato da caixa de cartões`

## Ondas

Onda 1: Tarefas 1, 2 · Onda 2: Tarefa 3 · Onda 3: Tarefa 4
