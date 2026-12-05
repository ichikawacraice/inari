# Raposinha · arte v1.5 ligada no app (INA-F38, parte 2) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

**Objetivo:** importar a arte v1.5 do Codex (P1–P4 de `docs/raposinha/pedidos-de-arte.md`) e ligá-la ao guarda-roupa, ao
catálogo de roteiros e à tela.
**Arquitetura:** os PNG entram em `Sources/Inari/Recursos/raposinha/kit/` pelos scripts de importação; o núcleo
(`InariNucleo`) ganha os acessórios, efeitos, poses e roteiros novos; a tela escolhe a arte do acessório pela vista atual
e só faz o *puf* quando o acessório muda (não quando só a vista muda).
**Stack:** Swift 6, SwiftPM, Swift Testing, CoreAnimation, bash + `sips` + `jq`.
**Branch:** `f38-arte-v15` a partir de `origin/develop`.
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`.

**Kit (fonte, só leitura):** `K=~/Documents/Codex/2026-12-04/referenced-chatgpt-conversation-this-is-an/work/kit/inari`
(lista em `$K/entrega-v1.5.md`). Não escreva nada dentro de `$K`.

## Restrições globais
- Textos em PT-BR; identificadores em português sem acento.
- Nada de Xcode: só `swift build`, `swift test`, scripts de shell.
- PNG do app a 320 px (`sips -Z 320`), como os existentes.
- Rawvalues de `Acessorio` são gravados em `raposinha.json`: os casos existentes (`fone`, `oculos`, `coroa`, `gorro`) não mudam de nome.

## Foco de revisão
- Vista de perfil/costas com acessório que tem arte: o acessório aparece parado sobre a vista (âncora neutra), sem *puf*. → teste em T2 (`arquivoPorVista`) + prova no app.
- Acessório novo sem arte de perfil/costas (ex.: boné): o diretor não sorteia a `voltinha`. → teste em T3.
- Look gravado com acessório novo e app antigo: `carregar` devolve nil e sorteia de novo (sem crash). → coberto pelo `try?` existente; sem teste novo.
- `fone-de-gatinho` conta como fone: `musica` (que veste o fone) não roda com ele. → teste em T3.

## Decisões assumidas
- *Assumida, a confirmar:* ligo tudo o que a entrega trouxe, inclusive os 7 itens com ressalva leve do Codex (conferidos em folha: usáveis). Custo se errado: um quadro com defeito visível até nova arte.
- *Assumida, a confirmar:* sazonais — gorro de Natal só em dezembro (peso 4), chapéu de bruxa só em outubro (3), cachecol só de junho a agosto (2). Custo: um acessório some fora da época.
- *Assumida, a confirmar:* durações dos quadros novos escolhidas por mim (tabela na T1), porque o manifesto do kit não traz as sequências novas.
- *Assumida, a confirmar:* a troca do dia passa a usar `trocando-de-acessorio` (patinhas ajeitam o acessório) no lugar do olhar para baixo.

### Tarefa 1: importar a arte para os recursos

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `scripts/importar-sequencias-do-kit.sh`
- Mudar (gerado): `Sources/Inari/Recursos/raposinha/kit/acessorios/*`, `Sources/Inari/Recursos/raposinha/kit/modelo/*`, `Sources/Inari/Recursos/raposinha/kit/sequencias.json`
- Criar (gerado): `Sources/Inari/Recursos/raposinha/kit/{trocando-de-acessorio,pulinho,abracando-coracao,admirando,dancinha,espreguicando}/NN.png`
- Teste: `Tests/InariNucleoTests/SequenciasDoKitTests.swift`

**Interfaces:**
- Produz: sequências `trocando-de-acessorio` (6 quadros), `pulinho` (6), `abracando-coracao` (6), `admirando` (5), `dancinha` (8), `espreguicando` (6) em `kit/sequencias.json`; 28 PNG novos em `kit/acessorios/`.

- [ ] **Passo 1: teste que falha** — em `SequenciasDoKitTests`, `catalogoRealV15`: carregando o catálogo real como em `catalogoRealV14`, as 6 sequências existem com os números de quadros acima e `laco == false`.
- [ ] **Passo 2: ver falhar** — `swift test --filter SequenciasDoKitTests` → FAIL (sequência ausente).
- [ ] **Passo 3: script** — em `importar-sequencias-do-kit.sh`, quando a sequência não está no manifesto mas existe `$kit/quadros/<nome>/*.png`: usa esses PNG em ordem de nome, `duracoesMs` = `${DURACAO_MS:-140}` repetido, `laco: false`, sem `acao`/`entrada`. Atualize o comentário de uso.
- [ ] **Passo 4: importar** — `scripts/importar-modelo-do-kit.sh "$K"` (espera "ok: 15 de modelo, 51 acessórios") e `scripts/importar-sequencias-do-kit.sh "$K" trocando-de-acessorio pulinho abracando-coracao admirando dancinha espreguicando`. Depois ajuste as durações no `sequencias.json` com `jq`:
  `trocando-de-acessorio` [120,120,140,400,140,160] · `pulinho` [100,100,100,120,100,160] · `abracando-coracao` [140,140,200,500,200,160] · `admirando` [140,160,500,160,140] · `dancinha` 8 × 160 · `espreguicando` [140,160,180,400,180,160].
  Confira com `git status --porcelain Sources/Inari/Recursos` que os 23 acessórios antigos e o `modelo/` não mudaram de conteúdo além do que o kit trouxe.
- [ ] **Passo 5: ver passar** — `swift test --filter SequenciasDoKitTests` + `swift build` → PASS.
- [ ] **Passo 6: commit** — `feat: importa a arte v1.5 da raposinha (INA-F38)`

### Tarefa 2: guarda-roupa com acessórios novos e arte por vista

**Risco:** não
**Depende de:** nenhuma
**Arquivos:**
- Mudar: `Sources/InariNucleo/GuardaRoupa.swift`
- Teste: `Tests/InariNucleoTests/GuardaRoupaTests.swift`

**Interfaces:**
- Consome: `Vista` (`Sources/InariNucleo/Roteiro.swift`, não mudar aqui).
- Produz:
  - `Acessorio` novos casos: `gorroDeNatal`, `oculosEscuros`, `laco`, `cachecol`, `flor`, `bone`, `tiara`, `chapeuDeBruxa`, `chapeuDeAniversario`, `foneDeGatinho` com `arquivo` = `gorro-de-natal.png`, `oculos-escuros.png`, `laco-na-orelha.png`, `cachecol.png`, `flor-na-orelha.png`, `bone.png`, `tiara-de-estrelas.png`, `chapeu-de-bruxa.png`, `chapeu-de-aniversario.png`, `fone-de-gatinho.png`.
  - `public func arquivo(em vista: Vista) -> String?` — frente e três-quartos: `arquivo`; perfil-esq, perfil-dir, costas: `"<arquivo sem .png>-<vista.rawValue>.png"` só para `fone`, `oculos`, `coroa`, `gorro`; nil para os outros.
  - `public var temTodasAsVistas: Bool` — true para `fone`, `oculos`, `coroa`, `gorro`.
  - `public var ehFone: Bool` — true para `fone` e `foneDeGatinho`.
  - `GuardaRoupa.sortear`: pesos nil 2, fone 3, oculos 3, coroa 1, oculosEscuros 2, bone 2, laco 2, flor 2, tiara 1, foneDeGatinho 2, chapeuDeAniversario 1; gorro 3 só se hora >= 22 ou < 6; gorroDeNatal 4 só no mês 12; chapeuDeBruxa 3 só no mês 10; cachecol 2 só nos meses 6, 7, 8 (mês pelo `calendario`).

- [ ] **Passo 1: testes que falham** — `arquivoPorVista`: `Acessorio.fone.arquivo(em: .perfilEsq) == "fone-de-ouvido-perfil-esq.png"`, `.coroa.arquivo(em: .costas) == "coroa-costas.png"`, `.bone.arquivo(em: .perfilDir) == nil`, `.bone.arquivo(em: .tresQuartosEsq) == "bone.png"`. `sazonais`: 2 000 sorteios com gerador semeado em 15/12 12 h incluem `gorroDeNatal` e nunca `chapeuDeBruxa`/`cachecol`; em 15/03 12 h nunca `gorroDeNatal`, `chapeuDeBruxa`, `cachecol`, `gorro`. `foneDeGatinhoEhFone`. Atualize `arquivosDosAcessorios` para os 14 casos.
- [ ] **Passo 2: ver falhar** — `swift test --filter GuardaRoupaTests` → FAIL (membros ausentes).
- [ ] **Passo 3: implementar** conforme Interfaces; atualize o doc-comentário de `sortear`.
- [ ] **Passo 4: ver passar** — `swift test --filter GuardaRoupaTests` + `swift build` → PASS.
- [ ] **Passo 5: commit** — `feat: dez acessórios novos e arte do acessório por vista (INA-F38)`

### Tarefa 3: efeitos, poses e roteiros novos

**Risco:** não
**Depende de:** Tarefa 1, Tarefa 2
**Arquivos:**
- Mudar: `Sources/InariNucleo/Roteiro.swift`, `Sources/InariNucleo/DiretorDaRaposinha.swift`, `Sources/InariNucleo/Reacao.swift`, `Sources/Inari/Raposinha/RaposinhaView.swift` (só a linha 199)
- Teste: `Tests/InariNucleoTests/DiretorDaRaposinhaTests.swift`, `Tests/InariNucleoTests/ReacaoTests.swift`

**Interfaces:**
- Consome: `Acessorio.ehFone`, `Acessorio.temTodasAsVistas`, casos novos de `Acessorio` (T2); sequências novas (T1).
- Produz:
  - `Efeito` novos: `notas = "notas-musicais"`, `cafe = "xicara-de-cafe"`, `neve = "flocos-de-neve"`, `borboleta`, `arcoIris = "arco-iris"`, `brilho = "brilho-de-ideia"`.
  - `Reacao` novos: `trocarAcessorio` → `trocando-de-acessorio`, `pulinho`, `abracarCoracao` → `abracando-coracao`, `admirar` → `admirando`, `dancinha`, `espreguicar` → `espreguicando`; entram no mesmo grupo de "pose nova sem arte antiga" em `nomeBase`, `sequenciaDoKit`, `fontes` e `paradas`.
  - `Condicao`: sai `semAcessorioNaCabeca`'s uso na `voltinha`, entra `.todasAsVistas` (acessório nil ou `temTodasAsVistas`); `.semFone`/`.deFone` passam a usar `ehFone`; nova `.manha` (6 <= hora < 11); nova `.deFrio` (acessório ∈ gorro, gorroDeNatal, cachecol). `semAcessorioNaCabeca` fica (a `rainha` usa).
  - Sai `Vista.mostraAcessorio` (a tela passa a usar `Acessorio.arquivo(em:)`).
  - Catálogo (`CatalogoDeRoteiros.todos`), mudanças:
    - `troca-do-dia`: `[.vestirDoDia, .pose(.trocarAcessorio), .efeito(.coracao), .pose(.piscada)]`
    - `musica`: `.efeito(.notas)` no lugar de `.efeito(.estrelinhas)`
    - `musica-de-fone`: `[.efeito(.notas), .pose(.dancinha)]`
    - `vaidosa`: `[.pose(.admirar), .efeito(.coracao), .pose(.piscada)]`
    - `voltinha`: `requer: [.todasAsVistas]`
  - Catálogo, roteiros novos (id, batidas, peso, raridade, cooldown, requer):
    - `espreguicar` · `[.pose(.espreguicar)]` · 1 · comum · 600
    - `cafezinho` · `[.efeito(.cafe), .olhar(.baixoDireita, segundos: 1.2), .pose(.piscada)]` · 2 · comum · 1800 · `[.manha]`
    - `alegria` · `[.pose(.pulinho)]` · 1 · rara · 900
    - `abraco` · `[.pose(.abracarCoracao)]` · 1 · rara · 1200
    - `dancinha` · `[.efeito(.notas), .pose(.dancinha)]` · 1 · rara · 1200 · `[.semFone]`
    - `borboleta` · `[.efeito(.borboleta), .olhar(.cimaEsquerda, segundos: 1.4), .pose(.surpresa)]` · 1 · rara · 1200
    - `neve` · `[.olhar(.cima, segundos: 1.2), .efeito(.neve), .pose(.piscada)]` · 2 · rara · 900 · `[.deFrio]`
    - `plim` · `[.olhar(.cima, segundos: 0.6), .efeito(.brilho), .pose(.pulinho)]` · 1 · rara · 1200
    - `arco-iris` · `[.olhar(.cima, segundos: 1.0), .efeito(.arcoIris), .pausa(1.2), .pose(.pulinho)]` · 1 · épica · 3600

- [ ] **Passo 1: testes que falham** — em `DiretorDaRaposinhaTests`: `voltinhaSoComArteEmTodasAsVistas` (com `.bone` nunca escolhe `voltinha` em 2 000 sorteios com fator alto; com `.coroa` escolhe alguma vez); `musicaNaoRodaComFoneDeGatinho` (com `.foneDeGatinho` nunca `musica`, alguma vez `musica-de-fone`); `cafezinhoSoDeManha` (hora 15 nunca `cafezinho`). Em `ReacaoTests`: `posesV15TemSequencia` — para as 6 reações novas, `fontes.first?.sequencia` é a pasta da interface e `paradas == ["v13-repouso.png", "00-repouso.png"]`. Se já houver teste de que toda `sequencia` de `Reacao` existe no catálogo real, ele cobre T1.
- [ ] **Passo 2: ver falhar** — `swift test --filter "DiretorDaRaposinhaTests|ReacaoTests"` → FAIL.
- [ ] **Passo 3: implementar** conforme Interfaces. `HumorDaRaposinha.acessorioVisivel` não muda (só `trocarChapeu` esconde).
- [ ] **Passo 4: ver passar** — `swift test --filter "DiretorDaRaposinhaTests|ReacaoTests|HumorComRoteiroTests|TocadorDeReacaoTests|SequenciasDoKitTests"` + `swift build` → PASS (o build quebra na tela pelo `mostraAcessorio`: troque a chamada em `RaposinhaView.swift:199` por `mostrar(imagem)` só para compilar; a T4 faz o certo).
- [ ] **Passo 5: commit** — `feat: efeitos, poses e roteiros da arte v1.5 (INA-F38)`

### Tarefa 4: tela veste a arte da vista e anima os efeitos novos

**Risco:** não
**Depende de:** Tarefa 3
**Arquivos:**
- Mudar: `Sources/Inari/Raposinha/RaposinhaView.swift`, `Sources/Inari/Raposinha/CorpoVivoView.swift`

**Interfaces:**
- Consome: `Acessorio.arquivo(em:)`, `Efeito` novos, `HumorDaRaposinha.cena`.
- Produz:
  - `RaposinhaView`: a vista atual é derivada de `humor.cena` (`case .vista(let v, _, _)` → `v`, senão `.frente`); `acessorioDaCena` usa `acessorioVisivel?.arquivo(em: vistaAtual)` e entrega também o `Acessorio`. Em `tocarCena`, `.vista`: frente/três-quartos medem a âncora como hoje; perfil/costas com arte → `ancora = .neutra`; sem arte → `ancora = nil` (some com fade, como hoje).
  - `CorpoVivoView`: o parâmetro `acessorio` passa a ser `(imagem: CGImage, tipo: Acessorio)?`; `vestir(_ nova: CGImage?, tipo: Acessorio?, ancora:)` faz o *puf*/saída só quando `tipo` muda; quando só a imagem muda (troca de vista), troca `contents` sem animação.
  - `pivos` novos: notas (0.86, 0.40), cafe (0.85, 0.40), neve (0.51, 0.35), borboleta (0.21, 0.19), arcoIris (0.49, 0.23), brilho (0.85, 0.33). `brilho` pisca como `estrelinhas`; `notas` sobe como `coracao`.

- [ ] **Passo 1: implementar** conforme Interfaces (sem teste de unidade: view; a prova é no app).
- [ ] **Passo 2: verificar** — `swift build` → ok; `swift test` → todos passando.
- [ ] **Passo 3: commit** — `feat: acessório acompanha a raposinha de perfil e de costas (INA-F38)`

### Tarefa 5: docs

**Risco:** não
**Depende de:** Tarefa 3
**Arquivos:**
- Mudar: `docs/raposinha/biblia.md`, `docs/raposinha/pedidos-de-arte.md`

- [ ] **Passo 1:** bíblia — sorteio com os 14 acessórios, pesos e sazonais; vistas com acessório (todos os 4 originais em perfil/costas, novos só frente e ¾); efeitos novos; tabela de roteiros com os novos e os mudados. Pedidos de arte — marcar P1–P4 como entregues na v1.5 (data 04/12/2026), com as ressalvas do Codex resumidas, e acrescentar P5: arte de perfil e costas para os 10 acessórios novos (mesmo formato do P1).
- [ ] **Passo 2: commit** — `docs: bíblia e pedidos de arte com a arte v1.5 (INA-F38)`

## Ondas
- Onda 1: Tarefas 1, 2
- Onda 2: Tarefa 3
- Onda 3: Tarefas 4, 5

## Prova (gate do item)
`swift test` + `swift build` + `scripts/montar-app.sh`; app com `INARI_RELOGIO_DA_RAPOSINHA=20` (combinar com a
orquestradora antes de abrir o build), gravação da ilha mostrando ao menos um acessório novo, uma pose nova e um efeito
novo; `scripts/voltar-para-develop.sh` ao fim.

## Andamento
- Pré-voo: interfaces T2→T3→T4 e T1→T3 conferidas; batem.
- Tarefa 1: feita (onda 1, commit c685b4c, `swift test --filter SequenciasDoKitTests` → 11/11; vermelho visto: `catalogo[nome] → nil`, rodado numa cópia porque a T2 estava pela metade)
- Tarefa 2: feita (onda 1, commit 6408ea8, `swift test --filter GuardaRoupaTests` → 10/10; vermelho visto: `no member 'gorroDeNatal'`)
- Decisão: `sazonais` também afirma a presença da bruxa em outubro e do cachecol em julho (executora) — pega peso errado nos dois.
- Tarefa 3: feita (onda 2, commit cc92ca2, `swift test` → 777/777; vermelho visto: `no member 'espreguicar'`)
- Decisão: `.deFrio` é lista literal no `vale` do diretor (gorro, gorroDeNatal, cachecol); `HumorComRoteiroTests.trocaPendenteSoMudaNaBatida` ajustado porque a nova troca começa por `vestirDoDia` (o look muda ao iniciar, a primeira cena é `.trocarAcessorio`) — custo se errado: nenhum além do teste.
- Tarefa 4: feita (onda 3, commit 98cbe00, `swift build` ok, `swift test` → 777/777; view, sem teste de unidade)
- Decisão: a vista da arte é um `@State vistaAtual` gravado a cada quadro mostrado (não derivado de `humor.cena`), porque na `pausa` o quadro ainda é a vista anterior — custo se errado: arte de frente por um quadro.
- Decisão: vista sem arte do acessório entrega a arte da frente com âncora nula (some com fade), para a troca de vista não disparar o *puf* — custo se errado: nenhum visível.
- Tarefa 5: feita (onda 3, commit 6e743c7, docs; P5 novo com perfil e costas dos 10 acessórios novos)
- Autorrevisão: limpa (sem risco; ~250 linhas de código fora dos PNG).
- Prova no app real (20:58–21:02, `INARI_RELOGIO_DA_RAPOSINHA=20`, look forçado a boné por 4 min e devolvido ao do operador depois): ~100 s úteis de gravação da ilha. O boné (acessório novo) acompanha a cabeça em todas as poses, inclusive com a cabeça abaixada (espiando); brilho do `plim`; pose `admirando` com coração (vaidosa); estrelinhas. Não visto: perfil/costas com acessório (o boné não tem arte dessas vistas, e a voltinha não sai com ele — correto) e a troca do dia (havia sessões trabalhando, então ela ficou em "digitando" e o diretor não rodou). Gravações em `side-session-notes/…/f38-prova-v15/`.
