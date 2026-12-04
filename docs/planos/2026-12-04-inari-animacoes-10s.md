# Raposinha com as animações de 10 s (INA-F12) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o pedido decide o quê (trocar os arquivos, mesmos nomes, alongar animado); o como (leitor que compõe em sequência) é consequência da medição abaixo e não muda nada visível.

**Objetivo:** trocar os WebP da raposinha pelos de 10 s a 20 qps (com o alongar animado) sem pesar CPU nem memória.
**Arquitetura:** os WebP novos têm 200 quadros, vários deles retalhos (ex.: 194×71) desenhados sobre o anterior. O ImageIO recompõe desde o quadro 0 a cada `CGImageSourceCreateImageAtIndex` (quadro 199 = 120 ms; média 60–100 ms contra 50 ms de orçamento). Um leitor próprio separa os quadros do contêiner RIFF e compõe em sequência numa única tela 360×360: cada quadro decodificado sozinho custa ~1,5 ms.
**Stack:** Swift 6, ImageIO, CoreGraphics, Swift Testing.
**Branch:** `f12-animacoes-10s` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medição de partida (rascunho, 04/12)

| | hoje | novos |
|---|---|---|
| WebP no bundle | 8 arquivos, ~9 MB | 9 arquivos, ~31 MB |
| quadros / duração | 15–166 / 1,1–3,6 s | 200 / 10 s |
| decodificação média por quadro (leitor atual) | 4–54 ms | 61–99 ms |

Os PNG novos são idênticos byte a byte aos atuais (`cmp`): só os WebP mudam.

## Restrições globais
- Não reencodar nem reempacotar os arquivos do operador (copiar como vieram).
- Não mudar qual animação toca em cada estado.
- Memória: uma tela de quadro por animação tocando, nunca a animação inteira decodificada.

## Foco de revisão
- Quadro composto pelo leitor novo tem de ser igual ao do ImageIO (retalho, mistura, descarte) → teste-oráculo na Tarefa 2.
- PNG continua aparecendo parado → teste na Tarefa 2.
- Alongar deixa de ser pose de 3 s e vira animação de 10 s; o lembrete continua voltando à base no fim → Tarefa 3.

## Decisões assumidas
- *Assumida, a confirmar:* a piscada de 10 s continua disparada pelo relógio de 6 s (só no repouso); na prática vira animação de repouso quase contínua (10 s piscando, ~2 s parada). Custo se errado: trocar o intervalo, uma linha.
- *Assumida, a confirmar:* o tocador desconta o tempo de decodificação da espera, para 10 s durarem 10 s.

### Tarefa 1: recursos novos

**Risco:** não
**Arquivos:** Mudar: `Sources/Inari/Recursos/raposinha/*.webp` (9, incluindo o novo `10-levantar-e-alongar.webp`)

- [ ] Copiar `~/Downloads/enso-10s-20fps-revisado/WebP/*.webp` (não os GIF; PNG já iguais).
- [ ] `swift build` → 0 erros. Commit `feat: animações da raposinha de 10 s (INA-F12)`.

### Tarefa 2: leitor de WebP que compõe em sequência

**Risco:** não
**Depende de:** Tarefa 1
**Arquivos:**
- Criar: `Sources/InariNucleo/AnimacaoWebP.swift`
- Teste: `Tests/InariNucleoTests/AnimacaoWebPTests.swift`
- Apagar: `Sources/Inari/Raposinha/QuadrosWebP.swift`

**Interfaces:**
- Produz: `public final class AnimacaoWebP` com `init?(url: URL)`, `quantidade: Int` e `func proximo() -> (imagem: CGImage, duracao: TimeInterval)?` (nil no fim). Arquivo sem `ANMF` (WebP parado ou PNG): um quadro só, decodificado pelo ImageIO.
- Algoritmo: ler chunks RIFF; `VP8X` dá a tela (24 bits +1); cada `ANMF`: x,y = 24 bits ×2, largura/altura = 24 bits +1, duração 24 bits ms, bit 0 = descartar para o fundo, bit 1 = **não** misturar. O resto do `ANMF` (ALPH? + VP8/VP8L) vira um WebP solto (`RIFF…WEBP` + `VP8X` com alfa quando há `ALPH`), decodificado pelo ImageIO. Compor numa `CGContext` RGBA premultiplicada: misturar = desenho normal; não misturar = limpar o retângulo e desenhar. Descarte limpa o retângulo antes do próximo quadro. y do WebP é de cima para baixo.

- [ ] **Teste que falha** `quadrosIguaisAoImageIO`: com `10-levantar-e-alongar.webp` e `02-comemoracao.webp` (por `#filePath` em `Sources/Inari/Recursos/raposinha/`), os quadros 0, 57, 120 e 199 de `proximo()` têm os mesmos bytes RGBA que `CGImageSourceCreateImageAtIndex` (diferença ≤ 2 por canal); `quantidade == 200`, duração 0,05.
- [ ] **Teste** `pngEhUmQuadroSo`: `00-repouso.png` → `quantidade == 1`, `proximo()` não nil, depois nil.
- [ ] Ver falhar, implementar, `swift test --filter AnimacaoWebPTests` + `swift build` → verde. Commit `perf: leitor de WebP que compõe em sequência (INA-F12)`.

### Tarefa 3: alongar animado e tocador no relógio

**Risco:** não
**Depende de:** Tarefa 2
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift` (tirar `soPose` e `duracaoDaPose`; alongar usa `.webp`)
- Mudar: `Tests/InariNucleoTests/ReacaoTests.swift` (`alongarEhSoPose` → `alongarEhAnimacao`: `arquivo == "10-levantar-e-alongar.webp"`, `imagemParada` continua `.png`)
- Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift` (usar `AnimacaoWebP.proximo()`; espera = duração − tempo gasto, mínimo 0)

- [ ] Teste falha, implementar, `swift test --filter ReacaoTests` + `swift build`. Commit `feat: alongar animado (INA-F12)`.

### Tarefa 4: medir e documentar

**Risco:** não
- [ ] App montado (`scripts/montar-app.sh`) antes e depois: tamanho do `.app`; CPU e memória do Inari tocando (amostra de `ps` a cada 0,5 s por 12 s). Registrar no PR.

## Ondas
Onda 1: Tarefa 1 · Onda 2: Tarefa 2 · Onda 3: Tarefa 3 · Onda 4: Tarefa 4

## Medição final (04/12)

Laço igual ao do `RaposinhaView`, fora do app (harness em Swift -O, um processo por arquivo), M-series:

| arquivo | leitor velho: duração real / CPU | leitor novo: duração real / CPU |
|---|---|---|
| comemoração antiga (3,5 s) | 9,4 s / 55% | — |
| comemoração nova (10 s) | 23,3 s / 54% | 10,0 s / 2,4% |
| alongar novo (10 s) | 24,8 s / 43% | 10,0 s / 1,9% |
| piscada nova (10 s) | 31,3 s / 38% | 10,0 s / 2,3% |

- Memória (footprint, o que o Monitor de Atividade mostra): ~10 MB com o leitor velho, 12–14 MB com o novo; estável tocando seis animações seguidas.
- App montado: 14,0 MB → 35,1 MB (recursos 9,1 → 30,1 MB).
- Leitor velho já tocava a comemoração antiga 2,7× mais devagar que o desenhado; o novo toca no tempo.
- Não medido: CPU dentro do app rodando (outro Inari de teste estava aberto noutro worktree; o laço medido é o mesmo da view).

## Compressão (04/12, autorizada pelo operador: "pode comprimir os arquivos ou algo assim pra ficarem mais leves")

- O maior tamanho em que a raposinha aparece é 80 pt (ilha aberta, `GeometriaDaIlha`), ou seja, 160 px em tela Retina. Os quadros compostos foram reduzidos para 160 px e reencodados **sem perda** com `img2webp -lossless -m 6 -exact -d 50`, que funde os quadros repetidos (200 → 48–146 por arquivo; duração total continua 10 s).
- Os originais de 360 px ficam no histórico do git (commit 3c8859f, PR #10) e na pasta entregue pelo operador.
- *Assumida, a confirmar:* sem perda em vez de com perda q85 (2,1 MB no total). A diferença de peso é pequena e a versão sem perda não tem nenhum defeito de compressão.

| arquivo | original 360 px | sem perda 160 px | com perda q85 160 px |
|---|---|---|---|
| 01-piscada | 2,62 MB | 506 KB | 150 KB |
| 02-comemoracao | 2,77 MB | 697 KB | 251 KB |
| 03-ouvindo | 4,65 MB | 490 KB | 154 KB |
| 04-triste | 2,54 MB | 648 KB | 206 KB |
| 05-falando | 2,61 MB | 1,56 MB | 499 KB |
| 06-carinho | 2,60 MB | 487 KB | 155 KB |
| 07-resmungo | 2,47 MB | 597 KB | 194 KB |
| 09-beber-agua | 2,78 MB | 783 KB | 263 KB |
| 10-levantar-e-alongar | 6,40 MB | 602 KB | 162 KB |
| **total** | **29,4 MB** | **6,25 MB** | **1,99 MB** |

- Tocando (mesmo laço da view): 10,0 s, CPU 0,3–0,7% de um núcleo, footprint 5–7 MB.
- App montado: 35,1 MB → 12,5 MB (antes do item: 14,0 MB).
