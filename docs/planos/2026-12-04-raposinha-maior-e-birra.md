# Raposinha maior, birra em 6 cliques no minuto e os 5 menores da INA-Q53 (INA-F35) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o pedido do operador (04/12) já decide tudo: "acho que a Inari (a raposinha) pode ser um pouco maior na janela aberta, e ela tem que ficar brava mais rápida com os cliques em cima dela, 6 cliques em 1m algo assim". Os 5 menores vêm da INA-Q53 ("Sim, siga a recomendação"). Plano anterior: `docs/planos/2026-12-04-raposinha-lote3-todas-as-poses.md`.

**Objetivo:** a raposinha fica maior na ilha aberta, fica brava com 6 cliques dentro de 1 minuto e os 5 detalhes adiados do lote 3 ficam corrigidos.

**Arquitetura:**
- O tamanho muda só nos valores de `MedidasDaIlha.de(_:)`.
- A birra passa a usar uma janela deslizante com os últimos 6 cliques, em `HumorDaRaposinha.clique`.
- Os 5 menores:
  - `recalcularBase` corta o gesto do repouso quando a base muda;
  - o `Coordenador` emite o sinal depois de atualizar a lista;
  - o `Coordenador` ignora o `source` compact e clear;
  - `ModeloDeContas` trata `.abriuNao` como troca de conta;
  - o relógio do sono termina quando não há mais `self`.

**Stack:** Swift 6, SwiftPM, swift-testing.
**Branch:** `f35-raposinha-maior-e-birra`, a partir de `origin/develop` (814292e).
**Verificação por tarefa:** `swift test --filter "ReacaoTests|GeometriaDaIlhaTests|CoordenadorTests"` + `swift build`.

## Restrições globais

- Textos da interface em PT-BR; identificadores em português sem acento.
- O humor fica no `InariNucleo`, onde é testável; a tela não decide humor.

## Foco de revisão

- Carinho de vez em quando, com um clique a cada 13 s ou mais, nunca deixa a raposinha brava. Teste: `cliqueSorteiaGestoDeCarinhoSemRepetir`, espaçado em 13 s.
- A janela de 1 minuto é deslizante: 5 cliques rápidos, uma pausa longa e mais 1 clique não dão birra. Teste: `cliquesForaDoMinutoNaoResmungam`.
- Se chega um pedido enquanto ela ouve música, ela passa a digitar na hora. Teste: `gestoDoRepousoCedeABaseNova`.
- O `/clear` e a compactação não fazem a raposinha acenar. Teste: `clearECompactNaoAcenam`.

## Decisões assumidas

- **Modo normal:** a raposinha vai de 80 para 100 pt e o `inicioDoConteudo` de 128 para 148. A coluna de conteúdo encolhe de 550 para 530 pt. O nome e o estado terminam em 184 pt, abaixo da altura mínima de 190 pt. *Assumida, a confirmar.* Custo se estiver errado: trocar dois números.
- **Modo compacto:** a raposinha vai de 56 para 68 pt, o `inicioDoConteudo` de 100 para 112 e a `alturaMinima` de 140 para 152, para o estado não passar da borda. *Assumida, a confirmar.*
- **Birra:** dispara com 6 cliques em que o 1º e o 6º ficam a no máximo 60 s um do outro. Os cliques 1 a 5 continuam fazendo carinho. *Assumida, a confirmar.*
- **Menor 1, `.respondeu` calado:**
  - Causa medida: o Stop remove a oferta de sessão em `removerOfertas`, que roda depois de `emitirSinal`. Com isso o humor ainda vê uma pendência e cala o `.respondeu`.
  - Correção: o sinal sai no fim de `aplicarSemEspera`, depois de a lista ser notificada.
  - Sem teste da ordem entre dois streams, porque essa ordem não é determinística. A prova é a leitura do código.
- **Menor 3, aceno:** o SessionStart só acena quando o `source` é startup ou resume, ou quando não vem `source`. O SessionEnd com `reason` "clear" não acena. A lista de avisos não muda.

### Tarefa 1: raposinha maior

**Risco:** não
**Arquivos:**
- Mudar: `Sources/InariNucleo/GeometriaDaIlha.swift`
- Teste: `Tests/InariNucleoTests/GeometriaDaIlhaTests.swift`

- [ ] Mudar os testes:
  - `medidasNormais`: raposinha 100 e inicioDoConteudo 148;
  - `medidasCompactas`: raposinha 68, inicioDoConteudo 112 e alturaMinima 152.
- [ ] Ver falhar, implementar e ver passar.

### Tarefa 2: birra com 6 cliques em 60 s

**Risco:** não
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift`
- Teste: `Tests/InariNucleoTests/ReacaoTests.swift`

- [ ] Testes:
  - `seisCliquesNoMinutoResmunga`: cliques em 0, 10, 20, 30, 40 e 50 s → `.resmungo`;
  - `cliquesForaDoMinutoNaoResmungam`: cliques em 0, 1, 2, 3, 4, 70 e 71 s → nenhum `.resmungo`;
  - `tresCliquesRapidosNaoResmungam`;
  - o helper `cliquesDemais` passa a dar 6 cliques entre 0 e 1,0 s;
  - `cliqueSorteia…` passa a clicar a cada 13 s.
- [ ] Implementar `cliquesParaBirra = 6` e `janelaDeCliques: TimeInterval = 60`.

### Tarefa 3: os 5 menores

**Risco:** não
**Arquivos:**
- Mudar: `Sources/InariNucleo/Reacao.swift` (`recalcularBase`)
- Mudar: `Sources/InariNucleo/Coordenador.swift` (`emitirSinal`)
- Mudar: `Sources/InariNucleo/EventoDeHook.swift` (campo `origem`, lido de `source`)
- Mudar: `Sources/Inari/ModeloDeContas.swift`
- Mudar: `Sources/Inari/ModeloDoApp.swift`
- Testes: `ReacaoTests`, `CoordenadorTests`

- [ ] `gestoDoRepousoCedeABaseNova`: `gesto(.ouvirMusica)` seguido de `sinal(.pedidoEnviado)` → `.digitando`. Quando a base muda e a reação atual é um gesto do repouso, a reação atual vira a base nova.
- [ ] `clearECompactNaoAcenam`:
  - SessionStart com `source` "compact" ou "clear" → nenhum sinal;
  - SessionEnd com `reason` "clear" → nenhum sinal;
  - SessionStart com `source` "startup" → sinal.
- [ ] Mover `emitirSinal(evento)` para o fim de `aplicarSemEspera`.
- [ ] Em `.abriuNao`, chamar `aoTrocarDeConta?()`.
- [ ] `relogioDoSono`: o laço termina quando não há mais `self`.

## Ondas

Onda 1: Tarefas 1–3, em sequência, pela sessão dona.

## Andamento
- [x] Tarefas 1–3 (sessão dona): suíte → 601 ok, `swift build` ok, `montar-app.sh` ok.
Prova no app (04/12, 17:17): ilha aberta com a raposinha em 100 pt, conteúdo a partir de 148, nome e estado dentro da altura mínima. A birra não foi clicada no app (sem ferramenta de mouse); quem a prova são os testes `seisCliquesNoMinutoResmunga` e `cliquesForaDoMinutoNaoResmungam`.
