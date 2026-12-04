# Raposinha: kit v1.4 com mais quadros nas reações do app (INA-F24) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o operador pediu mais quadros (04/12), quem faz a arte entregou o kit v1.4 (`~/Documents/Codex/2026-12-04/…/outputs/inari-animacoes-v1.4.zip`), e o LEIA-ME do kit fixa como tocar (ida, sustentação alternada no trecho `acao`, volta; laços circulares com entrada opcional). O que ficou aberto está em "Decisões assumidas". Lote anterior: `docs/planos/2026-12-04-raposinha-lote2-reacoes-do-kit.md`.

**Objetivo:** as 7 reações do app (ouvindo, carinho, resmungo, comemoração, triste, beber água, alongar) passam a tocar os quadros da v1.4 (12 por ação, 8 no laço) do jeito que o kit pede, sem "pular" de pose.
**Arquitetura:** o catálogo ganha `entrada` (transição do repouso para o laço) e passa a guardar `acao` 0-based; o ritmo vira um roteiro (lista de índice + duração) que sustenta a ação indo e voltando no trecho; `QuadrosPNG` toca um roteiro; a imagem parada de Reduzir Movimento sai do catálogo. A pasta `v13/` vira `kit/` (guarda a versão que estiver importada).
**Branch:** `f24-kit-v14-mais-quadros` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter "ReacaoTests|TocadorDeReacaoTests|SequenciasDoKitTests|AnimacaoWebPTests"` + `swift build`

## Restrições globais

- Não abrir o app; `scripts/montar-app.sh` só no worktree.
- Repouso (PNG parado + corpo vivo F18), piscada v1.3 (350 ms) e fala v1.3 (600 ms) não mudam: o kit recomenda manter a fala v1.3 até a comparação, e o operador aprovou essa fala.
- Reserva: sem a sequência do kit, toca o WebP antigo.
- F17 e F18 sem mudança de comportamento.

## Foco de revisão

- `acao` do manifesto é 1-based (`[6,8]` = 6º ao 8º PNG); errar por um sustenta a pose errada. Teste: `SequenciasDoKitTests.roteiroSustentaATrechoDaAcao` + o script converte (Passo da Tarefa 1).
- Dissolve de 120 ms sobre quadros de 80 ms borra; só nas sequências curtas (< 6 quadros). Teste: `TocadorDeReacaoTests.semDissolveComMuitosQuadros`.
- Pendência chega: ouvindo toca a entrada uma vez e depois o laço; não repete a entrada a cada ciclo. Teste: `TocadorDeReacaoTests.entradaSoNoPrimeiroCiclo`.
- Reduzir Movimento mostra a pose da ação (quadro do meio do trecho), não o 1º quadro (que agora é o próprio repouso). Teste: `SequenciasDoKitTests.paradaEhOMeioDaAcao`.

## Decisões assumidas

- Sustentação: ida e volta no tempo do manifesto (80 ms); o trecho `acao` toca 6→7→8 e repete 7→6→7→8 até somar ao menos 1,4 s, terminando no último quadro do trecho, e então a volta. Ex.: 12 quadros, `acao` 6–8 → 5 de ida + 19 de ação (1,52 s) + 4 de volta = 28 quadros, 2,24 s. *assumida, a confirmar.*
- Laço com 6 quadros ou mais toca no tempo do manifesto (o ×2,5 era remendo para laços de 3 quadros e continua só para eles). *assumida, a confirmar.*
- Saída do laço (transição para o repouso) fica de fora: a troca é cancelada na hora, como hoje. *assumida, a confirmar.*
- Repouso em laço de 8 quadros da v1.4 fica de fora (competiria com a respiração da F18).
- Gestos e as outras 23 sequências seguem esperando a INA-Q46.

### Tarefa 1: script e ativos v1.4

**Risco:** não
**Arquivos:**
- Mudar: `scripts/importar-sequencias-do-kit.sh` (destino `kit/`; `acao` convertida para 0-based; `laco` = `.modo == "laco"` ou `.loopSugerido`; `entrada` de `.transicoesComRepouso.entrada` vira `entrada-01.png…` na mesma pasta e `"entrada": {"quadros": […], "duracoesMs": […]}` no JSON)
- Apagar: `Sources/Inari/Recursos/raposinha/v13/` (git rm)
- Criar (gerado): `Sources/Inari/Recursos/raposinha/kit/sequencias.json` e as 7 pastas
- [ ] Rodar com o kit v1.4 extraído em `/private/tmp/claude-501/s/978212355390/scratchpad/kit-v14/inari` para as 7 → `jq '.carinho.acao'` → `[5,7]`; `.carinho.quadros|length` → 12; `.ouvindo.laco` → true; `.ouvindo.entrada.quadros|length` → 4; `.ouvindo.duracoesMs` → oito 80.

### Tarefa 2: catálogo, roteiro e quadros PNG

**Risco:** não · **Depende de:** Tarefa 1
**Arquivos:** Mudar `Sources/InariNucleo/SequenciasDoKit.swift`; Teste `Tests/InariNucleoTests/SequenciasDoKitTests.swift`
**Interfaces (produz):**
```swift
public struct EntradaDoKit: Decodable, Equatable, Sendable { public let quadros: [String]; public let duracoesMs: [Int] }
// SequenciaDoKit ganha: public let entrada: EntradaDoKit?   (acao segue [Int]?, agora 0-based)
public enum RitmoDoApp {
    public static let sustentacao: TimeInterval = 1.4
    /// (índice em quadros, duração). Laço: um ciclo. Ação com `acao`: ida + sustentação alternada + volta.
    /// Sem `acao`: a regra antiga (0,25 / meio divide 1,4 / 0,9). Laço < 6 quadros: ×2,5.
    public static func roteiro(_ s: SequenciaDoKit) -> [(quadro: Int, duracao: TimeInterval)]
    /// Índice do quadro parado para Reduzir Movimento: meio do trecho `acao`; laço → 0; sem `acao` → n/2.
    public static func quadroParado(_ s: SequenciaDoKit) -> Int
}
public final class QuadrosPNG: FonteDeQuadros {
    /// Decodifica cada arquivo uma vez; nil se algum faltar.
    public init?(pasta: URL, roteiro: [(arquivo: String, duracao: TimeInterval)])
}
```
`duracoes(_:)` sai (o roteiro substitui); ajuste os testes antigos para `roteiro`.
- [ ] Testes que falham: `roteiroSustentaATrechoDaAcao` (12 × 80 ms, `acao` [5,7] → índices `0,1,2,3,4, 5,6,7, 6,5,6,7, 6,5,6,7, 6,5,6,7, 6,5,6,7, 8,9,10,11`, todas 0,08, soma 2,24); `roteiroDeLacoLongoNoTempoDoKit` (8 × 80 → 0…7 em 0,08); `roteiroDeLacoCurto` ([120,120,300] laço → 0,3/0,3/0,75); `roteiroSemAcao` (regra antiga); `paradaEhOMeioDaAcao` (carinho real → 6); `catalogoRealV14` (7 entradas, arquivos e entradas existem em `kit/`); `quadrosPNGRepeteSemRedecodificar` (roteiro com o mesmo arquivo 3× → 3 quadros).
- [ ] Ver falhar, implementar, ver passar.

### Tarefa 3: tocador, reações e vista

**Risco:** não · **Depende de:** Tarefa 2
**Arquivos:** Mudar `Sources/InariNucleo/TocadorDeReacao.swift`, `Sources/InariNucleo/Reacao.swift` (paradas: tira as `v13/…`, ficam repouso v13 e o PNG antigo), `Sources/Inari/Raposinha/RaposinhaView.swift` (catálogo em `kit/sequencias.json`; Reduzir Movimento usa `parada(reacao:url:catalogo:)`); Teste `TocadorDeReacaoTests.swift`, `ReacaoTests.swift`
**Interfaces (produz):**
- `abrir`: sequência → `QuadrosPNG(roteiro:)`; laço com `entrada` → o primeiro `QuadrosPNG` é entrada + ciclo, e `reabrir` devolve só o ciclo; `suave = quadros.count < 6`; pasta `url("kit/<nome>")`.
- `public static func parada(reacao: Reacao, url: (String) -> URL?, catalogo: CatalogoDoKit?) -> CGImage?` — primeiro a fonte de sequência da reação (quadro `RitmoDoApp.quadroParado` em `kit/<nome>/`), depois `reacao.paradas`.
- [ ] Testes que falham: `entradaSoNoPrimeiroCiclo` (ouvindo real: cancelar no 13º quadro mostrado → foram 4 de entrada + 8 do ciclo + 1, devolve false; durações dos 4 primeiros = 0,06/0,07/0,075/0,075); `semDissolveComMuitosQuadros` (carinho v1.4 → `suave == false`; uma sequência de 3 quadros do catálogo de teste → true); `paradaDoKitEhAPoseDaAcao` (`parada(reacao: .carinho…)` → imagem igual ao `kit/carinho/07.png`); ajuste do teste de laço existente (com a entrada).
- [ ] Ver falhar, implementar, ver passar + `swift build`.
- [ ] Commit (1–3): `feat: reações da raposinha tocam os quadros do kit v1.4 com sustentação da ação (INA-F24)`

### Tarefa 4: README, prévia, bancada, gate (sessão dona)

## Ondas

Onda 1: Tarefas 1–3 (um executor, em ordem) · Onda 2: Tarefa 4.

## Andamento

- [x] Tarefas 1–3
Tarefa 1–3: feitas (onda 1, commit e1743f4, filtro → 49 ok, swift build ok, suíte do executor → 530 ok)
Decisão: `Reacao.paradas` das reações com sequência fica só com o PNG antigo (a pose do kit vem do catálogo) — repouso v13 não é pose de reação — custo se errado: uma linha.
Decisão: com `acao` de um quadro só, o quadro estica até 1,4 s — o kit v1.4 não tem esse caso nas 7 — custo se errado: nenhum hoje.
- [x] Tarefa 4 / gate
Tarefa 4: feita (README, prévia em kit14/, bancada → carinho 28 quadros em 2,24 s, q1 = repouso; gate → 530 ok, build ok, montar-app ok)
