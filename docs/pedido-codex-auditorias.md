# Pedido ao Codex · auditorias de código do Inari (só leitura)

<!-- INA-F82, 06/12/2026. Cada bloco "Cole no Codex" é independente: pode rodar um por conversa, em paralelo. -->

Cinco auditorias para o Codex ler o repositório e gravar um relatório cada, **sem mudar código**. Abra o Codex na
raiz do repositório do Inari (um clone da `develop` atualizada) e cole um bloco por conversa. Quem conserta é uma
sessão do Claude depois, a partir dos relatórios.

## Regras que valem para todas (já estão dentro de cada bloco)

- Só leitura: não edite, não apague, não formate, não commite nada fora de `docs/auditorias/`.
- Pode rodar `swift build` e `swift test` (nada exige Xcode). Não rode o app nem scripts que fechem ou abram o
  `Inari.app`, nem nada que fale com rede, GitHub, Keychain ou contas.
- O relatório vai em `docs/auditorias/2026-12-06-<tema>.md`, em português do Brasil.
- Cada achado: **severidade** (Crítico, Importante, Menor), `arquivo:linha`, o que acontece em linguagem de quem usa o
  app, o caso que dispara (entrada, estado, sequência de eventos), e a correção sugerida em uma ou duas frases. Sem
  patch.
- Confirme antes de afirmar: leia quem chama o código, não só o trecho. Achado que você não conseguiu confirmar vai
  numa seção "Suspeitas" separada, dizendo o que faltou para confirmar.
- No topo: o commit lido (`git rev-parse --short HEAD`), o que foi lido e o que ficou de fora, e uma tabela-resumo
  com a contagem por severidade. Máximo de 30 achados, os mais graves primeiro.

## Contexto do projeto (cole junto, se o Codex pedir)

App macOS em Swift 6 (SwiftPM, macOS 15+) que avisa o que as sessões do Claude Code estão fazendo, numa ilha no
topo da tela com a raposinha Inari. Alvos: `InariNucleo` (lógica pura, testada), `Inari` (interface SwiftUI/AppKit),
`InariMidia`, `inari-hook` (recebe os hooks do Claude Code por socket) e `inari-cofre` (Keychain). Interface em
PT-BR com inglês por catálogo em código (`Idioma`, ADR `docs/adr/2026-12-05-idioma-por-catalogo-em-codigo.md`).
Decisões em `docs/adr/`, planos em `docs/planos/`, a raposinha em `docs/raposinha/biblia.md`.

---

## A1 · Bugs de lógica

Cole no Codex:

> Audite o repositório do Inari (Swift 6, SwiftPM) atrás de bugs de lógica, **sem editar código**: grave só
> `docs/auditorias/2026-12-06-bugs.md`. Pode rodar `swift build` e `swift test`; não rode o app nem nada que use
> rede, GitHub, Keychain ou contas.
>
> Foque em: `Sources/InariNucleo/` (máquinas de estado como `HumorDaRaposinha`, `DiretorDaRaposinha`,
> `Coordenador`, `Pendencia`, `RetomadaPorCota`, `TrocaDeConta`, `LeitorDeCotas`, `Lembretes`, `Agenda`,
> `CalendarioDeDatas`, `GuardaRoupa`, `Lojinha`) e `Sources/inari-hook/`. Procure: estado que não volta (evento que
> liga e nada desliga), casos de `switch` tratados por engano no `default`, contas de data e fuso (o operador vive em
> America/Sao_Paulo; viradas de dia, horário de verão antigo, ano bissexto), arredondamento e divisão por zero em
> porcentagem de cota, arquivo JSON corrompido ou de versão antiga ao abrir, ordem de eventos de hook chegando fora
> de ordem ou duplicados, sessão que some sem `SessionEnd`, `try?` que engole um erro que o usuário precisaria ver.
> Para cada achado: severidade (Crítico, Importante, Menor), `arquivo:linha`, o que o usuário vê, o caso que dispara,
> e a correção sugerida em uma ou duas frases, sem patch. Leia quem chama antes de afirmar; o que não confirmar vai
> em "Suspeitas". Se faltar teste que pegaria o bug, diga qual teste (nome e o que afirma). No topo: commit lido,
> escopo, tabela por severidade. Máximo 30 achados, em português do Brasil.

## A2 · Concorrência no Swift 6

Cole no Codex:

> Audite a concorrência do Inari (Swift 6, linguagem em modo 6), **sem editar código**: grave só
> `docs/auditorias/2026-12-06-concorrencia.md`. Pode rodar `swift build` (anote os avisos) e `swift test`; não rode o
> app nem nada que use rede, GitHub, Keychain ou contas.
>
> Procure: `@unchecked Sendable`, `nonisolated(unsafe)`, `@preconcurrency`, `MainActor.assumeIsolated` e
> `DispatchQueue` misturados com `async/await` — cada um com a justificativa que o código dá e se ela se sustenta;
> estado mutável compartilhado entre o socket do hook, os vigias de pasta (`VigiaDePasta`, `VigiaRecursiva`), os
> leitores com prazo (`Processo`, `LeitorDoGitHub`, `LeitorDeCotas`) e a interface; `Task {}` sem cancelamento que
> sobrevive à tela ou ao objeto que a criou; reentrância de ator (estado lido antes de um `await` e usado depois);
> timers e observadores que não são invalidados; callbacks de AppKit/NotificationCenter chegando fora da main thread;
> processos filhos sem prazo ou cujo pipe pode encher e travar. Para cada achado: severidade (Crítico, Importante,
> Menor), `arquivo:linha`, o que o usuário veria (travamento, aviso perdido, crash, vazamento), a sequência que
> dispara, e a correção sugerida em uma ou duas frases, sem patch. Leia quem chama antes de afirmar; o que não
> confirmar vai em "Suspeitas". No topo: commit lido, escopo, avisos do `swift build`, tabela por severidade. Máximo
> 30 achados, em português do Brasil.

## A3 · Desempenho e energia

Cole no Codex:

> Audite desempenho, memória e gasto de energia do Inari, um app que fica aberto o dia inteiro na barra do topo, **sem
> editar código**: grave só `docs/auditorias/2026-12-06-desempenho.md`. Pode rodar `swift build -c release` e
> `swift test`; não rode o app nem nada que use rede, GitHub, Keychain ou contas.
>
> Procure: trabalho repetido por timer quando nada mudou (leituras de disco, `gh`, cotas, Codex, listas de
> sessões) e a frequência de cada um; animação da raposinha rodando com a ilha encoberta ou com "Reduzir movimento"
> (a bíblia, regra 4, diz que nada se mexe); decodificação de PNG/WebP por quadro em vez de cache; composição de
> acessórios refeita a cada quadro; `body` de SwiftUI que recalcula coisa cara ou observa objeto grande demais e
> redesenha a ilha inteira; vigias de pasta recursivos em pastas grandes (`~/.claude/projects`); JSON relido inteiro
> a cada evento; arquivos que só crescem (logs, históricos, `paradas-por-cota.json`) sem poda; vazamento por ciclo de
> referência em closures. Para cada achado: severidade (Crítico, Importante, Menor), `arquivo:linha`, o custo
> estimado (com que frequência roda e quanto trabalho faz), o caso que piora, e a correção sugerida em uma ou duas
> frases, sem patch. Separe "medido" de "estimado lendo o código". No topo: commit lido, escopo, tabela por
> severidade. Máximo 30 achados, em português do Brasil.

## A4 · Acessibilidade

Cole no Codex:

> Audite a acessibilidade da interface do Inari (SwiftUI/AppKit em `Sources/Inari/`), **sem editar código**: grave só
> `docs/auditorias/2026-12-06-acessibilidade.md`. Pode rodar `swift build`; não rode o app.
>
> Procure: botões só com ícone sem `accessibilityLabel`; imagens decorativas (raposinha, acessórios, efeitos) que o
> VoiceOver lê sem necessidade e imagens com informação sem rótulo; cartões e pílulas cuja informação depende só de
> cor (cinza, vermelho, verde de cota); contraste de texto sobre o fundo escuro da ilha e do palco (calcule quando a
> cor estiver no código); tamanho fixo de fonte que ignora o tamanho do sistema; alvos de clique pequenos; ordem de
> foco e atalhos de teclado nas abas e nos cartões (dá para usar a ilha sem mouse?); animações que não respeitam
> "Reduzir movimento" e "Reduzir transparência"; avisos importantes que não são anunciados ao VoiceOver; textos de
> acessibilidade fora do catálogo de idiomas (`Idioma`). Para cada achado: severidade (Crítico, Importante, Menor),
> `arquivo:linha`, quem é afetado (VoiceOver, baixa visão, daltonismo, só teclado, sensível a movimento), o que
> acontece, e a correção sugerida em uma ou duas frases, sem patch. No topo: commit lido, escopo, tabela por
> severidade. Máximo 30 achados, em português do Brasil.

## A5 · Textos em inglês e catálogo de idiomas

Cole no Codex:

> Audite os textos da interface do Inari nos dois idiomas, **sem editar código**: grave só
> `docs/auditorias/2026-12-06-textos-e-idiomas.md`. Leia antes `docs/adr/2026-12-05-idioma-por-catalogo-em-codigo.md`
> e `Sources/InariNucleo/Idioma.swift`. Pode rodar `swift build`; não rode o app.
>
> A interface é em português do Brasil e tem inglês por catálogo em código. Procure: (1) texto visível escrito direto
> numa tela (`Text("…")`, `Button("…")`, `help`, `alert`, menus, notificações, títulos de janela) que não passa pelo
> catálogo e por isso não muda para inglês; (2) chave do catálogo sem a versão em inglês ou com o português copiado
> no lugar; (3) inglês que soa traduzido palavra por palavra, termos inconsistentes entre telas (session/chat,
> quota/usage/limit, notice/alert) e maiúsculas fora do padrão do macOS (títulos em Title Case, rótulos em sentence
> case); (4) português com erro, acento faltando, termo em inglês sem necessidade, ou tom diferente do resto
> (a raposinha não cobra nem pede atenção); (5) datas, horas, números e porcentagens formatados à mão em vez de pelo
> `locale` do idioma; (6) plural (1 sessão / 2 sessões, 1 session / 2 sessions). Para cada achado: severidade
> (Importante, Menor), `arquivo:linha`, o texto atual, o problema e a sugestão de texto nos dois idiomas. Uma tabela
> final com todos os textos soltos do item (1). No topo: commit lido, escopo, contagem por tipo. Sem limite de
> achados no item (1); nos outros, os 30 mais importantes. Em português do Brasil.

---

## Depois que os relatórios chegarem

1. O Codex não commita: copie a pasta `docs/auditorias/` para um worktree do Inari e abra o PR só com ela, ou peça a
   uma sessão do Claude para fazer isso.
2. Para cada relatório, uma sessão do Claude confere os Críticos e Importantes contra o código (o relatório é ponto de
   partida, não verdade) e abre um item por grupo de conserto.
