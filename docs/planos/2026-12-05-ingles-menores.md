# Inari em inglês: menores adiados do PR #76 — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** fechar os menores que a revisão da INA-F64 apontou e o PR #76 adiou.
**Arquitetura:** só textos e formatos; nada de estrutura nova. Chaves internas ("semana", etapas do kit) continuam chaves até a hora de mostrar.
**Stack:** Swift 6, SwiftUI, Swift Testing.
**Branch:** `f64-menores` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter IdiomaTests` + `swift build`
**Item:** INA-F65

Desenho: dispensado — correções de texto e formato apontadas na revisão do PR #76, sem escolha de produto em aberto.

## Restrições globais
- Português idêntico ao de hoje; só o inglês e os formatos mudam.
- Nada que o app compara com o app do Claude muda de idioma.

## Foco de revisão
- Cartão de troca com o idioma trocado depois que ele chegou: não pode misturar línguas na janela da cota → teste `janelaDaCotaFicaChave`.
- Hora no inglês: 24 h, como no português → teste `localeDoInglesUsa24h`.

## Decisões assumidas
- Datas `dd/MM` nos dois idiomas, como o resto do app (*assumida, a confirmar*; custo se errado: americano lê 05/12 como 12 de maio — baixo, a hora vem junto).
- Inglês padronizado em "resets" (cota) e "alert" (aviso), que é o que o Claude usa.
- A nota "pressing X in the app" cita o rótulo em português, porque é o botão que o Inari aperta.

### Tarefa 1: núcleo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/Idioma.swift` (locale do inglês com `hourCycle` 0–23), `ApresentacaoDeContas.swift` (`maiorCota.rotulo` = `"5 h"`/`"semana"`; mostrar por `rotuloDaJanela`; "renews" → "resets"), `TrocaSugerida.swift` (`rotuloDaJanela` interno, não privado), `ModeloDeCartao.swift` (`rotuloNoApp` fixo em português), `PainelDeSessoes.swift` (`nomeDaEtapa(_ chave: String) -> String`), `Lembretes.swift`, `TrocaDeConta.swift`, `AdicionarConta.swift`, `Agenda.swift` (inglês)
- Teste: `Tests/InariNucleoTests/IdiomaTests.swift`

- [ ] Testes: `janelaDaCotaFicaChave` (`maiorCota?.rotulo == "semana"` com `.ingles` forçado); `localeDoInglesUsa24h` (`Idioma.ingles.locale.hourCycle == .zeroToTwentyThree`); `nomeDaEtapaTraduz` (`nomeDaEtapa("execucao")` → "execution" / "execução").
- [ ] Ver falhar, implementar, ver passar, `swift build`.

### Tarefa 2: telas

**Risco:** não
**Depende de:** Tarefa 1 (`nomeDaEtapa`)
**Arquivos:**
- Mudar: `Sources/Inari/Telas/SessoesView.swift` (etapas por `nomeDaEtapa`, `dd/MM` nos dois idiomas, "Away mode on/off"), `Sources/Inari/Telas/AjustesView.swift` e `Sources/Inari/Configuracoes/SecaoIlha.swift` (mesmo inglês para a mesma opção), `Sources/Inari/ModeloDeRetomada.swift` ("already running"), `Sources/Inari/Telas/AgendaView.swift` ("resets")

- [ ] `swift build` + `swift test`.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2

## Andamento
Tarefa 1: feita (onda 1, `swift test --filter IdiomaTests` → 14 ✔, vermelho visto antes: não compilava sem `rotuloDaJanela`/`nomeDaEtapa`)
Tarefa 2: feita (onda 2, `swift test` → 1066 ✔, `swift build`, `montar-app.sh` 0)
Decisão: "renews" → "resets" também em `SecaoContas.swift` e no teste `ApresentacaoDeContasEmInglesTests` que fixava o texto antigo — mudança de redação pedida — custo se errado: nenhum.
Decisão: os textos da INA-F58 já saíram com `tr`; nada a fazer.
Autorrevisão: limpa.
