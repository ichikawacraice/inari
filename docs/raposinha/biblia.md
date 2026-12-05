# Bíblia da raposinha

Quem ela é, como vive na ilha e como o código decide o que ela faz. Vale para quem desenha arte nova, escreve roteiro
ou mexe no diretor. Plano de origem: `docs/planos/2026-12-04-raposinha-viva-f38.md` (INA-F38).

## Quem ela é

**Inari** é uma raposinha que mora na ilha do topo da tela e cuida das suas sessões do Claude enquanto você trabalha.

- **Curiosa.** Olha para os lados, espia o canto da tela, fareja. Quando algo chama a atenção, a cabeça vai antes do corpo.
- **Vaidosa, do jeito bom.** Escolhe um acessório por dia e gosta de como fica: de vez em quando olha para baixo,
  admira e solta um coração. Coroa é dia especial.
- **Tem ideias.** Às vezes fica pensativa e — plim — acende uma lâmpada. Não explica qual foi a ideia.
- **Gentil e discreta.** Nunca faz graça na hora errada: com aviso, pendência ou sessão trabalhando, ela está a
  serviço (ouvindo, digitando, segurando a ampulheta). As surpresas são só para o tempo parado.
- **Tem limite.** Clique demais e ela emburra por dois minutos (F28) — e fica viva emburrada: respira, segura a cara brava e bufa de
  tempo em tempo até passar. Triste (cota perto) é igual, com a lágrima no lugar do bufar. Sozinha à noite, fica sonolenta e põe o gorro.

Ela não fala, não pede atenção e não cobra nada. O carinho vem de quem olha.

## Regras de vida

1. **Trabalho primeiro.** O diretor só começa um roteiro com ela em repouso (sem aviso, pendência, sessão trabalhando,
   lembrete nem birra). Qualquer evento interrompe o roteiro na hora; o acessório temporário sai junto.
2. **Ritmo de gente, não de metrônomo.** Entre roteiros, 6 a 18 s sorteados. O mesmo roteiro nunca duas vezes seguidas,
   e cada um tem o seu descanso (cooldown).
3. **Surpresa é rara.** No máximo uma surpresa **rara** a cada 6 min e uma **épica** a cada 40 min. O comum (piscar,
   olhar, coçar a orelha) preenche o resto.
4. **Silêncio quando ninguém vê.** Ilha encoberta (tela cheia, outra Space, tela dormindo) ou "Reduzir movimento":
   nada se mexe. Com "Reduzir movimento" o acessório do dia aparece parado e a troca acontece sem cena.
5. **Nunca flutua.** O acessório acompanha a cabeça em cada quadro; onde a cabeça some (escondida, de costas, de
   perfil sem arte), ele some junto com um fade curto.

## Acessório do dia

- **Sorteio:** são 14 acessórios, mais a opção de ficar sem nada. Nunca repete o look que acabou de sair.
  - Todo dia: sem nada (peso 2), fone (3), óculos de leitura (3), óculos escuros (2), boné (2), laço na orelha (2),
    flor na orelha (2), fone de gatinho (2), coroa (1, rara), tiara de estrelas (1), chapéu de aniversário (1).
  - De época: gorro de dormir (3) só entre 22 h e 6 h; gorro de Natal (4) só em dezembro; chapéu de bruxa (3) só em
    outubro; cachecol (2) só de junho a agosto.
- **Duração:** 2 a 5 horas. Guardado em `~/Library/Application Support/Inari/raposinha.json`: fechar e abrir o app
  não troca o look.
- **Troca:** quando vence, o novo fica pendente e entra no próximo momento de repouso com o roteiro `troca-do-dia`:
  ela olha para baixo, *puf* (o velho encolhe, o novo cresce com mola), um coração sobe e ela pisca.
- **Dormindo,** usa o gorro, seja qual for o look; ao acordar volta o do dia.
- **Em todas as animações:** a cabeça é medida em cada quadro pelos olhos (posição, escala e giro); de olho fechado,
  pelo nariz. Arte nova entra ancorada sem configuração.

## Olhar e mover para o lado

- **Olhares** (9 direções, `kit/modelo/olhar-*.png`): o rosto acompanha o olhar. Batida `olhar(direção, segundos)`.
- **Vistas** (frente, ¾ esq/dir, perfil esq/dir, costas): batida `vista(vista, segundos, passo)`; `passo` anda uma
  fração da largura para o lado, com mola.
- **Acessório em cada vista:** os quatro originais (fone, óculos de leitura, coroa, gorro de dormir) têm arte de perfil
  esquerdo, perfil direito e costas; aparecem parados sobre a vista, sem *puf*. Os dez novos só têm frente e ¾: de perfil
  ou de costas o acessório some com um fade curto, e o diretor não sorteia a `voltinha` com um deles.
- O corpo vivo (F18) continua por baixo de tudo: respira, balança e inclina para o mouse.

## Efeitos

Aparecem perto da cabeça e somem sozinhos (2,2 s): **lâmpada** (acende piscando), **coração** (sobe mais),
**estrelinhas** (cintilam), **confete**, **interrogação**, **exclamação**, **nuvem de pensamento**, **três zês** e,
desde a arte v1.5, **notas musicais** (sobem como o coração), **xícara de café**, **flocos de neve**, **borboleta**,
**arco-íris** e **brilho de ideia** (pisca como as estrelinhas). Não bloqueiam a batida seguinte.

## Roteiros

Um roteiro é uma lista de batidas: `pose` (sequência do kit; a arte v1.5 trouxe `trocando-de-acessorio`, `pulinho`, `abracando-coracao`, `admirando`,
`dancinha` e `espreguicando`), `olhar`, `vista`, `pausa`, `efeito`, `vestir`/`tirar`
(acessório temporário), `vestirDoDia`. O catálogo vive em `Sources/InariNucleo/Roteiro.swift` (`CatalogoDeRoteiros`).

| Roteiro | O que acontece | Raridade |
|---|---|---|
| piscadinha, inclinar | o básico de estar viva | comum |
| espiadinha | olha para a esquerda, depois para a direita | comum |
| nuvens | olha para cima, distraída | comum |
| de-canto | olha para baixo de lado, depois para cima do outro | comum |
| bocejo, coceira, farejar, espiar, notinha, digitar | as poses do kit, cada uma com o seu descanso | comum |
| soneca | três zês e um bocejo (só à noite) | comum |
| troca-do-dia | veste o look novo com *puf*, as patinhas ajeitam o acessório, coração, piscada | comum, passa na frente |
| ideia | olha para cima, a lâmpada acende, piscadinha | rara |
| pensando | fica pensativa até a ideia (pose do kit) | rara |
| curiosa | olha para o alto, interrogação, inclina a cabeça | rara |
| ue | exclamação e cara de surpresa | rara |
| passeio | vira ¾ e dá um passinho para um lado, depois para o outro | rara |
| musica | põe o fone, notas musicais, curte a música, tira o fone | rara (sem fone) |
| musica-de-fone | já de fone, notas musicais e dancinha | rara (de fone ou de fone de gatinho) |
| vaidosa | admira o próprio acessório (rubor), solta um coração e pisca | rara (com acessório) |
| voltinha | dá uma volta completa (¾, perfil, costas, perfil, ¾) e estrelinhas | épica (sem acessório ou com um dos quatro originais) |
| festa | confete e comemoração sem motivo | épica |
| rainha | põe a coroa, estrelinhas, pisca, tira | épica (sem acessório) |
| espreguicar | estica as patinhas para cima e boceja | comum |
| cafezinho | xícara de café, olha para baixo de lado, pisca | comum (só de manhã, 6 h a 11 h) |
| alegria | pulinho de alegria | rara |
| abraco | abraça um coração junto da bochecha | rara |
| dancinha | notas musicais e balanço da cabeça no ritmo | rara (sem fone) |
| borboleta | uma borboleta pousa na orelha, ela olha e se surpreende | rara |
| neve | olha para cima, flocos de neve caem, pisca | rara (de gorro, gorro de Natal ou cachecol) |
| plim | olha para cima, brilho de ideia, pulinho | rara |
| arco-iris | olha para cima, arco-íris sobre a cabeça, pulinho | épica |

### Acrescentar um roteiro

1. Uma linha no `CatalogoDeRoteiros.todos`: `id`, batidas, peso, raridade, cooldown, condições (`Condicao`).
2. Se usar arte nova, importe antes (abaixo). Batida `pose` precisa de `Reacao` com sequência do kit.
3. Rode `swift test --filter DiretorDaRaposinhaTests`: os testes de ritmo valem para o catálogo inteiro.

### Acrescentar um acessório do dia

1. PNG 1024² alinhado a `referencia/00-repouso.png` (ver `pedidos-de-arte.md`).
2. Caso novo em `Acessorio` (`Sources/InariNucleo/GuardaRoupa.swift`) com `arquivo` e peso no sorteio. Se tiver arte de
   perfil e costas (`<nome>-perfil-esq.png`, `-perfil-dir.png`, `-costas.png`), entra também em `temTodasAsVistas`.
3. `scripts/importar-modelo-do-kit.sh <pasta-do-kit>` reduz e copia para `kit/acessorios/`.

## O diretor

`DiretorDaRaposinha` (núcleo, puro): a cada espera, filtra o catálogo pelo contexto (hora, acessório visível, troca
pendente), pelo descanso de cada roteiro, pelo último escolhido e pelo orçamento de raras e épicas; sorteia por peso.
A troca do dia pendente passa na frente. Para ver muita coisa em pouco tempo (prova, gravação):
`INARI_RELOGIO_DA_RAPOSINHA=20 open Inari.app` divide esperas, descansos, orçamentos e a duração do look por 20.

## Referências de mecânica (só inspiração)

- **Diretor de ritmo** dos jogos (alterna calma e pico, nunca dois picos seguidos) → orçamento de raras e épicas.
- **Pets de mesa e bichinhos virtuais** (Tamagotchi, os pets de mesa que voltaram em 2024–25): o bicho tem rotina,
  sono e humor, e age sozinho enquanto você trabalha → acessório do dia, sono com gorro, roteiros parados.
- **Mascotes com máquina de estados** (estilo Rive/Duolingo): estados de base + reações por cima, misturados em
  tempo real → base do humor + roteiros + corpo vivo.
- **Recompensa variável:** surpresa rara e imprevisível dá vontade de olhar de novo; frequente demais vira ruído.
- **O que evitar (Clippy):** interromper o trabalho, pedir atenção, repetir piada.
