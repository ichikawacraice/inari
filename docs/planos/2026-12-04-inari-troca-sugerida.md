# Aviso de cota com troca sugerida (INA-F7) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief do item (INA-F7, 04/12/2026) já fixa gatilho, regra da conta, botões e ajustes; o operador escolheu a sugestão em INA-Q19.

**Objetivo:** quando a janela de 5 h da conta em uso cruza o limite (padrão 85%), aparece um cartão em "Precisa de você" que indica a conta com mais folga e troca num clique pelo fluxo de troca que já existe.
**Arquitetura:** a regra (escolha da conta, histerese do gatilho, texto) mora no `InariNucleo`; o `ModeloDeContas` avalia a cada leitura nova e guarda a `SugestaoDeTroca`; o `ModeloDoApp` abre a ilha; o cartão "Trocar para Y" muda a ilha para a aba Contas e chama `pedirTroca(id)`, que abre a caixa de confirmação já existente.
**Stack:** Swift 6.1, SwiftPM, SwiftUI, swift-testing.
**Branch:** `f7-aviso-cota` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter TrocaSugeridaTests` + `swift build`

## Restrições globais
- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada de leitura de cota nova; nada de troca sem clique.
- Ajuste novo decodifica com `decodeIfPresent` (ajustes antigos não zeram).

## Foco de revisão
- Conta em uso a 87% e nenhuma outra salva com leitura → cartão só informa, sem botão.
- Cota oscila 86 → 84 → 86 → não repete o cartão (só rearma abaixo de limite − 5).
- Troca de conta com a nova também acima do limite → o cartão pode voltar (rearma por troca).
- "Agora não" some com o cartão e não volta até rearmar.
- Ajuste "Sugerir troca de conta" desligado → nenhum cartão; desligar com cartão na tela o tira.

## Decisões assumidas
*Assumidas, a confirmar:*
- Candidata precisa de leitura sem erro e `salva && !ativa`; conta sem janela de 5 h (plano sem ela) conta como 0% de 5 h. Custo se errado: sugerir conta de plano diferente.
- Desempate final pelo nome (ordem estável). Rearme a limite − 5 pontos (80 com o padrão 85).
- Limite configurável de 60 a 95, passo 5.
- O aviso antigo de 90% (texto na aba Contas) continua; quando os dois chegam juntos, a ilha abre em "Precisa de você", onde está o cartão.

### Tarefa 1: regra no núcleo

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Criar: `Sources/InariNucleo/TrocaSugerida.swift`
- Mudar: `Sources/InariNucleo/AjustesDoInari.swift`
- Teste: `Tests/InariNucleoTests/TrocaSugeridaTests.swift`

**Interfaces — produz:**
- `contaComMaisFolga(_ linhas: [LinhaDeConta]) -> LinhaDeConta?` — candidatas `podeTrocar && !semLeitura && usoSemana != nil && usoSemana < 95`; menor `usoCincoHoras ?? 0`, depois menor `usoSemana`, depois nome.
- `struct SugestaoDeTroca: Sendable, Equatable { contaEmUso: String; nomeEmUso: String; uso: Double; destino: String?; nomeDestino: String?; usoDestino: Double?; var texto: String }` — texto `"Conta X está em 87% (5 h). A conta Y tem 12%."`; sem destino `"Conta X está em 87% (5 h). Nenhuma outra conta tem folga agora."`.
- `struct VigiaDeTroca { mutating func avaliar(_ linhas: [LinhaDeConta], limite: Double) -> SugestaoDeTroca? }` — dispara na subida (armada e `uso >= limite`), desarma; rearma com `uso < limite - 5` ou com conta em uso diferente da última vista.
- `AjustesDoInari.sugerirTroca: Bool = true`, `limiteDeTroca: Int = 85`, `static let limitesDeTroca = 60...95`.

- [x] Testes: escolhe menor 5 h; empate → menor semana; semana ≥ 95 fica fora; sem candidata → `destino == nil`; dispara uma vez em 86, não repete em 84→86, repete depois de 79→86; repete ao trocar de conta; textos exatos; ajustes antigos sem as chaves decodificam com 85/true.
- [x] Ver falhar, implementar, ver passar; commit `feat: regra da troca sugerida no núcleo`.

### Tarefa 2: cartão na ilha e ajuste

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Mudar: `Sources/Inari/ModeloDeContas.swift`, `Sources/Inari/ModeloDoApp.swift`, `Sources/Inari/Ilha/IlhaView.swift`, `Sources/Inari/Configuracoes/SecaoContas.swift`
- Criar: `Sources/Inari/Telas/CartaoDeTrocaView.swift`

- [x] `ModeloDeContas`: `private(set) var sugestao: SugestaoDeTroca?`, `@ObservationIgnored var limiteDaSugestao: Double?` (nil = desligado), avaliação em `montarLinhas(avaliar: true)`; some quando a conta em uso muda; `dispensarSugestao()`, `aceitarSugestao()` → `pedirTroca(destino)`.
- [x] `ModeloDoApp`: repassa o ajuste ao `ModeloDeContas`; `avisosNaTela` conta o cartão; um observador para aviso e sugestão (sugestão nova abre em "Precisa de você").
- [x] `CartaoDeTrocaView` (laranja, como o de lembrete): "Trocar para Y" cheio + "Agora não"; trava de clique; sem destino só "Agora não". Na `IlhaView`, antes dos lembretes; "Trocar" muda a aba para Contas.
- [x] `SecaoContas`: chave "Sugerir troca de conta" e passo "Avisar a partir de N%".
- [x] `swift build`, `swift test`, `scripts/montar-app.sh`; commit `feat: cartão de troca sugerida na ilha`.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2
