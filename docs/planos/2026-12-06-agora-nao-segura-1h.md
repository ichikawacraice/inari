# INA-F97 · "Agora não" na troca de conta segura o cartão por 1 h ou até 98 % — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief fixa a regra (1 h, 98 %, os dois gatilhos e produtos, persiste ao reabrir, troca de conta zera).

**Objetivo:** depois de "Agora não", o cartão de troca sugerida não volta antes de 1 h, a não ser que a maior cota da conta em uso chegue a ≥ 98 %.
**Arquitetura:** uma `PausaDaTroca` pura no `InariNucleo` (por produto, `Codable`) filtra o que os gatilhos de limite e previsão propõem; o `ModeloDeContas` grava a pausa ao dispensar, a persiste em `UserDefaults` e reavalia o cartão quando a pausa acaba.
**Stack:** Swift 6, SwiftPM, Swift Testing.
**Branch:** `f97-agora-nao-1h` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter PausaDaTrocaTests` + `swift build`

## Por que o cartão volta cedo hoje (medido no código)

`dispensarSugestao()` só zera `sugestao`; nada lembra a recusa. Os dois gatilhos disparam por borda, com estado só na memória:

1. **Reabrir o app** (cada merge na `develop` roda `scripts/voltar-para-develop.sh`, que reabre o Inari): `VigiaDeTroca` nasce armada e `VigiaDePrevisao` vazia; a primeira leitura com a conta ≥ 85 % mostra o cartão de novo, minutos depois do "Agora não".
2. **Previsão:** `VigiaDePrevisao` avisa de novo quando o fim previsto adianta 15 min — com ritmo oscilante, em poucos minutos.
3. **Gatilhos independentes:** dispensar o cartão do limite não segura o da previsão (nem o contrário); o outro gatilho aparece logo depois.
4. **Limite:** rearma quando a maior cota cai abaixo de 80 % e sobe de novo.

## Restrições globais
- Constantes nomeadas: `duracaoDaPausaDaTroca = 3600`, `cotaQueQuebraAPausa = 98`.
- Relógio injetado (`agora: Date`) nos testes; nunca espera real.
- Textos da interface não mudam.

## Foco de revisão
- Pausa acabou com a conta ainda ≥ 85 % e nenhum gatilho novo (vigia desarmada): o cartão tem de voltar → `voltaDepoisDeUmaHora`.
- Troca de conta em uso durante a pausa: a pausa some → `trocaDeContaZeraAPausa`.
- Pausa do Claude não segura o Codex → `pausaEPorProduto`.
- Reabrir o app → `pausaSobreviveACodificacao`.

## Decisões assumidas (*assumida, a confirmar*)
- Vale para os dois gatilhos e os dois produtos, por produto e conta em uso. Custo se errado: trocar a chave do dicionário.
- Persiste ao reabrir (`UserDefaults`, chave `inari.pausasDaTroca`): barato.
- Ao acabar a pausa, o cartão volta se a conta ainda estiver ≥ limite (ou com previsão a ≤ 20 min do fim); se não, a pausa só some.

### Tarefa 1: `PausaDaTroca` no núcleo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/PausaDaTroca.swift`
- Teste: `Tests/InariNucleoTests/PausaDaTrocaTests.swift`

**Interfaces — Produz:**
- `public let duracaoDaPausaDaTroca: TimeInterval`, `public let cotaQueQuebraAPausa: Double`
- `public struct PausaDaTroca: Codable, Sendable, Equatable` com `mutating func dispensar(_ s: SugestaoDeTroca, agora: Date)` e `mutating func filtrar(_ candidata: SugestaoDeTroca?, produto: Produto, linhas: [LinhaDeConta], limite: Double, previsao: PrevisaoDeFim?, agora: Date) -> SugestaoDeTroca?`

- [ ] Testes: 59 min a 97 % → nil; 61 min a 90 % sem candidata → cartão do limite volta; 98 % aos 10 min → volta; troca de conta zera; por produto; codifica/decodifica.
- [ ] Ver falhar, implementar, ver passar, commit `feat:`.

### Tarefa 2: ligar no `ModeloDeContas`

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:** Mudar: `Sources/Inari/ModeloDeContas.swift` (`dispensarSugestao`, `montarLinhas`)

- [ ] `dispensarSugestao()` grava a pausa e persiste; `montarLinhas` junta limite + previsão por produto e passa por `pausa.filtrar`.
- [ ] `swift build` + `swift test`, commit.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2
