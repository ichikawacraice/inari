# Pedidos de arte da raposinha

Arte que falta para a raposinha viva (INA-F38). Cada pedido traz o nome do arquivo e o prompt pronto para colar no
gerador de imagem. Ordem = prioridade. P1 a P4 foram entregues na arte v1.5 e P5 a P7 na arte v1.6, junto com o fone v2 (todos em 04/12/2026); P8 a P14
na arte v1.7 (06/12/2026, INA-F85); P15 a P18 na arte v1.8 (06/12/2026, INA-F92). Tudo já está no app; só
`pr-mergeado`, `testes-falharam` e `entregando-presente` esperam gatilho (ver a bíblia). Nada aberto. Quem decide o que entra no app é a bíblia (`docs/raposinha/biblia.md`).

## Como devolver

1. Gere cada imagem com o **bloco de estilo** abaixo colado antes do prompt do pedido.
2. Confira: PNG 1024 × 1024, fundo transparente de verdade, nada cortado, mesmo alinhamento da referência.
3. Ponha os arquivos na pasta do kit (`inari/acessorios/` para acessórios e efeitos, `inari/modelo/` para vistas,
   `inari/quadros/<sequencia>/01.png…` para sequências) com o nome pedido.
4. Rode `scripts/importar-modelo-do-kit.sh <pasta-inari-do-kit>`: ele reduz para 320 px e copia para
   `Sources/Inari/Recursos/raposinha/kit/`. Sequências novas e acessórios novos ainda pedem uma linha de código
   (bíblia, "Acrescentar um roteiro" / "Acrescentar um acessório do dia").

Anexe sempre ao gerador `referencia/00-repouso.png` do kit (e, para acessórios, o PNG do acessório frontal que já
existe), pedindo para manter o personagem idêntico.

## Bloco de estilo (cole antes de cada prompt)

> Arte de produção para o MESMO personagem da referência anexada: Inari, raposinha de cabeça grande com só duas
> patinhas apoiadas embaixo, sem corpo. Veludo laranja (#F7742A, luz #F97932, sombra #C84B13), bochechas largas
> creme (#F4BB93), olhos grandes castanho-escuros (#261309) com brilho claro (#F8E8E4), nariz pequeno, orelhas
> grandes. Luz de estúdio suave vinda de cima à esquerda, luz de recorte quente. Quadro quadrado 1024 × 1024, fundo
> transparente real, eixo da cabeça em x = 512 e patinhas apoiadas em y = 820, exatamente como na referência. Sem
> chão, sem sombra projetada, sem borda, sem texto, sem moldura. Nada pode encostar na borda do quadro.

Para **acessório sozinho** acrescente: *"Desenhe SOMENTE o acessório, sem a raposa, na posição exata em que ele
ficaria sobre a cabeça da referência; o resto do quadro transparente."*

## P1 · Acessórios do dia nas outras vistas (12 imagens) · entregue na v1.5 (04/12/2026)

Antes desta entrega o acessório sumia quando ela virava de perfil ou de costas. Agora os quatro acessórios originais
aparecem nessas vistas e ela dá a voltinha de fone, de coroa etc.

Ressalvas do Codex (usáveis, ligadas assim mesmo): `fone-de-ouvido-perfil-esq` tem o arco terminando sobre a testa e a
concha distante oculta; `fone-de-ouvido-perfil-dir` tem arco e concha mais espessos que no perfil esquerdo;
`coroa-perfil-esq` está mais inclinada que a do perfil direito. As outras nove estão ok.

Anexe também a vista correspondente (`modelo/vista-perfil-esq.png`, `vista-perfil-dir.png`, `vista-costas.png`).

| Arquivo | Prompt |
|---|---|
| `fone-de-ouvido-perfil-esq.png` | Só o fone de ouvido do acessório anexado, visto de perfil olhando para a esquerda, encaixado sobre a cabeça da vista de perfil esquerda anexada: concha cobrindo a orelha do lado de quem olha, arco por cima da cabeça. |
| `fone-de-ouvido-perfil-dir.png` | O mesmo, espelhando para a vista de perfil olhando para a direita. |
| `fone-de-ouvido-costas.png` | O mesmo fone visto por trás, sobre a nuca laranja da vista de costas: arco por cima, as duas conchas aparecendo dos lados. |
| `oculos-de-leitura-perfil-esq.png` | Só os óculos de leitura do acessório anexado, de perfil para a esquerda: uma lente na frente do olho, haste até a orelha. |
| `oculos-de-leitura-perfil-dir.png` | O mesmo, de perfil para a direita. |
| `oculos-de-leitura-costas.png` | Os óculos vistos por trás: só as duas hastes aparecendo junto às orelhas, quase nada visível. |
| `coroa-perfil-esq.png` | Só a coroa do acessório anexado, de perfil para a esquerda, pousada entre as orelhas, levemente inclinada para trás. |
| `coroa-perfil-dir.png` | O mesmo, de perfil para a direita. |
| `coroa-costas.png` | A coroa vista por trás, entre as orelhas, sobre a nuca. |
| `gorro-de-dormir-perfil-esq.png` | Só o gorro de dormir do acessório anexado, de perfil para a esquerda, a ponta caindo para trás com o pompom. |
| `gorro-de-dormir-perfil-dir.png` | O mesmo, de perfil para a direita. |
| `gorro-de-dormir-costas.png` | O gorro visto por trás, a ponta caindo de lado com o pompom. |

## P2 · Acessórios do dia novos (frontais) · entregue na v1.5 (04/12/2026)

Um por imagem, só o acessório, alinhado à cabeça da referência (frente). Cada um virou um caso novo em `Acessorio`. Os
dez chegaram sem ressalvas.

| Arquivo | Prompt |
|---|---|
| `gorro-de-natal.png` | Gorro de Papai Noel vermelho com barra e pompom brancos, pousado entre as orelhas, a ponta caindo para o lado direito de quem olha. |
| `oculos-escuros.png` | Óculos escuros redondos de armação preta fina, lentes pretas com um reflexo claro, na frente dos olhos. |
| `laco-na-orelha.png` | Laço de fita cor-de-rosa preso na base da orelha esquerda de quem olha. |
| `cachecol.png` | Cachecol de tricô listrado creme e verde-escuro em volta do pescoço, logo abaixo das bochechas, uma ponta caindo na frente das patinhas. |
| `flor-na-orelha.png` | Uma florzinha branca de miolo amarelo presa atrás da orelha direita de quem olha. |
| `bone.png` | Boné azul-marinho com aba para a frente, entre as orelhas, as orelhas passando por fora. |
| `tiara-de-estrelas.png` | Tiara fina dourada com três estrelinhas, entre as orelhas. |
| `chapeu-de-bruxa.png` | Chapéu de bruxa roxo com fita laranja, pequeno, entre as orelhas, a ponta dobrada para trás. |
| `chapeu-de-aniversario.png` | Chapéu de festa cônico listrado com pompom, entre as orelhas, levemente torto. |
| `fone-de-gatinho.png` | Fone de ouvido branco com orelhinhas de gato iluminadas em rosa, sobre a cabeça. |

## P3 · Efeitos novos · entregue na v1.5 (04/12/2026)

Os seis chegaram sem ressalvas. Aparecem perto da cabeça por 2,2 s. Só o efeito, sem a raposa, posicionado acima e ao lado da cabeça como
`acessorios/coracao.png` do kit (anexe-o como referência de lugar e tamanho).

| Arquivo | Prompt |
|---|---|
| `notas-musicais.png` | Duas ou três notas musicais pretas com brilho, subindo em curva à direita da cabeça. |
| `xicara-de-cafe.png` | Xicarazinha de café com fumacinha, flutuando à direita da cabeça. |
| `flocos-de-neve.png` | Quatro flocos de neve brancos de tamanhos diferentes caindo em volta da cabeça. |
| `borboleta.png` | Uma borboleta azul pequena pousando na ponta da orelha esquerda de quem olha. |
| `arco-iris.png` | Arco-íris pequeno e macio em cima da cabeça. |
| `brilho-de-ideia.png` | Raios curtos amarelos em volta da cabeça, como um "plim" de ideia. |

## P4 · Sequências novas · entregue na v1.5 (04/12/2026)

Sequências de quadros (4 a 8), cada quadro um PNG 1024 × 1024 com o personagem inteiro, como `quadros/<nome>/` do
kit. Anexe a referência e uma sequência do kit parecida.

Ressalvas do Codex (usáveis, ligadas assim mesmo; só vale refazer se incomodar na ilha):
- `abracando-coracao/04`: o coração fica na parte inferior da bochecha direita, com leve variação de altura em relação
  ao quadro anterior.
- `admirando/03`: o rubor aparece no quadro certo, mas o olhar para cima ficou mais sutil que o pedido.
- `dancinha/05`: no extremo direito do balanço, a cabeça fica um pouco mais estreita que nas poses centrais.
- `espreguicando/03`: o topo da testa fica entre as patinhas, acima das sobrancelhas; a extensão vertical é mais curta
  que a pedida.
- As outras 27 imagens estão ok.

| Pasta | Quadros | Prompt |
|---|---|---|
| `trocando-de-acessorio/` | 6 | Como `trocando-de-chapeu`, mas SEM chapéu pintado: as duas patinhas sobem até o topo da cabeça, ajeitam algo invisível e descem; olhos fechados de satisfação no quadro 4. O acessório é composto por código por cima. |
| `pulinho/` | 6 | Pulinho de alegria: agacha (cabeça desce 20 px), sobe (40 px acima do apoio, patinhas no ar), desce e assenta. Sorriso aberto. |
| `abracando-coracao/` | 6 | Segura um coração vermelho com as duas patinhas, aperta junto da bochecha com os olhos fechados, solta. |
| `admirando/` | 5 | Olha para cima com os olhos virados para o topo da própria cabeça (como quem admira o chapéu), sorriso fechado, bochechas coradas no quadro 3. |
| `dancinha/` | 8 | Balança a cabeça de um lado para o outro no ritmo, olhos fechados, sorriso; patinhas batendo alternadas. |
| `espreguicando/` | 6 | Estica as duas patinhas para cima, boca de bocejo, volta ao repouso. |

## P5 · Acessórios novos nas outras vistas (30 imagens) · entregue na v1.6 (04/12/2026)

Antes desta entrega os dez acessórios do P2 só tinham frente e ¾. Agora aparecem em todas as vistas, e a `voltinha`
sai com eles (INA-F54).

Ressalvas do Codex (usáveis, ligadas assim mesmo): `laco-na-orelha-perfil-esq` mostra o laço só em parte (está na orelha
mais distante) e `laco-na-orelha-costas` só uma dobra junto à orelha direita; em `flor-na-orelha-perfil-dir` a orelha
distante encobre parte das pétalas; `tiara-de-estrelas-perfil-dir` tem a curva lateral mais longa que a do perfil
esquerdo. As outras 26 estão ok.

Pedido original: Mesmo formato e mesmos prompts do
P1: para cada acessório, três arquivos `<nome>-perfil-esq.png`, `<nome>-perfil-dir.png` e `<nome>-costas.png`
(`<nome>` = o arquivo do P2 sem `.png`). Anexe a vista correspondente (`modelo/vista-perfil-esq.png`,
`vista-perfil-dir.png`, `vista-costas.png`) e o PNG frontal do acessório.

| Acessório (P2) | Lembrete para o prompt de perfil e costas |
|---|---|
| `gorro-de-natal` | ponta caindo para trás com o pompom, vista por trás com a ponta de lado |
| `oculos-escuros` | uma lente na frente do olho e a haste até a orelha; de costas, só as hastes junto às orelhas |
| `laco-na-orelha` | preso na base da orelha esquerda de quem olha; some de costas se a orelha esconder o laço |
| `cachecol` | em volta do pescoço, ponta caindo; de costas, o nó ou a volta por trás |
| `flor-na-orelha` | atrás da orelha direita de quem olha; de costas, a flor aparece ao lado da orelha |
| `bone` | aba para a frente no perfil; de costas, a regulagem do boné |
| `tiara-de-estrelas` | fina, entre as orelhas, estrelinhas de lado no perfil |
| `chapeu-de-bruxa` | ponta dobrada para trás; de costas, a fita e a dobra |
| `chapeu-de-aniversario` | cone levemente torto, pompom na ponta |
| `fone-de-gatinho` | concha na orelha do lado de quem olha, orelhinha de gato por cima; de costas, as duas conchas |

## P6 · Brava e triste em repouso vivo (2 laços) · entregue na v1.6 (04/12/2026)

Ligado na INA-F54: a brava e a triste ficam no laço do kit e, a cada três voltas, tocam a ação antiga (bufo, lágrima).
Ressalvas do Codex: a subida das bochechas da brava no quadro 02 não deu exatamente 4 px; o olhar lateral (04) é
discreto; na triste a respiração é discreta e as orelhas descem cerca de 6 px nos quadros 06–07, com variação entre os
lados. O quadro 08 é igual ao 01 nos dois laços.

Pedido original: hoje a brava (birra de 2 min) e a triste (cota perto do fim) se mantêm vivas com o que já existe: o corpo respira por
baixo, a cara fica no quadro 04 de `resmungo/` ou de `triste/` por 2,5 s e de tempo em tempo repete a ação do
kit (bufar com fumacinha; lágrima). Funciona, mas a cara fica parada entre uma ação e outra. Com estes dois laços,
ela pisca, olha para os lados e mexe o rabo sem sair do humor.

Laços de 8 quadros, PNG 1024 × 1024 com o personagem inteiro, como `quadros/<nome>/` do kit, com `laco: true` no
manifesto (o último quadro emenda no primeiro). Anexe a referência, `quadros/resmungo/04.png` (ou `triste/04.png`) e
`quadros/ouvindo/` como exemplo de laço.

| Pasta | Quadros | Prompt |
|---|---|---|
| `brava-em-repouso/` | 8 | Mesma cara de `resmungo/04` (sobrancelhas franzidas, boca fechada torta) do começo ao fim. Quadros 1–2: parada, respirando (bochechas sobem 4 px no 2). Quadro 3: pisca brava (pálpebras a meio, sobrancelhas ainda franzidas). Quadros 4–5: olha de lado para a esquerda de quem vê, desconfiada, e volta. Quadros 6–7: rabo bate uma vez atrás do corpo (aparece à direita de quem vê). Quadro 8: igual ao 1. Sem fumacinha, sem lágrima. |
| `triste-em-repouso/` | 8 | Mesma cara de `triste/04` (sobrancelhas caídas, boquinha para baixo). Quadros 1–2: respirando devagar, orelhas um pouco caídas. Quadro 3: pisca lenta. Quadros 4–5: olha para baixo e volta. Quadros 6–7: orelhas descem 6 px e sobem. Quadro 8: igual ao 1. Sem lágrima (a lágrima fica na sequência `triste`). |

## P7 · Peças das datas comemorativas (7 imagens, só frente) · entregue na v1.6 (04/12/2026)

As sete chegaram sem ressalvas e com a conferência de encaixe feita pelo Codex (75 pares, nenhum pixel em comum).
Entram no sorteio sozinhas desde a importação; `ArteDoLookTests` confere com a arte real que cada data veste a sua
peça e que as peças das datas não colidem com nada que a regra deixa juntar, fora o fone (que se desenha por cima).

Pedido original:

Desde a INA-F44 o acessório do dia virou um **look do dia**: uma peça por encaixe (topo da cabeça, olhos, orelha,
pescoço, ouvidos), às vezes duas peças juntas, e nas datas comemorativas ela veste a peça da data (bíblia, "Look do
dia" e "Calendário"). Natal (gorro de Natal) e Halloween (chapéu de bruxa) já têm arte; o Ano-Novo usa o chapéu de
aniversário até chegar o óculos. Estas sete peças completam o calendário. Peça que ainda não chegou fica fora do
sorteio: o app funciona sem elas.

Só a frente: o ¾ usa a arte da frente e, de perfil ou de costas, a peça some com um fade, como os dez do P2. Perfil e
costas não valem o custo agora (a data dura de um dia a um mês).

**Regra de encaixe para todas:** cada peça é desenhada para conviver, no mesmo quadro, com as peças de outros encaixes
listadas na linha dela, sem se sobrepor a elas. Na prática: peça de topo fica entre as orelhas e deixa as orelhas
livres (o laço fica na base da orelha esquerda de quem olha e a flor atrás da orelha direita); peça de olhos não sobe
acima das sobrancelhas (a aba dos chapéus fica logo acima); peça de pescoço fica abaixo das bochechas. Anexe, além da
referência, `acessorios/gorro-de-natal.png` e `acessorios/oculos-de-leitura.png` como medida de onde termina o topo e
onde ficam os olhos.

| Arquivo | Encaixe | Data | Prompt | Convive sem colidir com |
|---|---|---|---|---|
| `oculos-de-ano-novo.png` | olhos | Ano-Novo (1 a 7/1) | Óculos de festa dourados e brilhantes, lentes em forma de estrela com reflexo, armação com glitter, na frente dos olhos. Sem números nem texto. | chapéu de aniversário, gorro de Natal, coroa, tiara, boné; cachecol, lenço; laço, flor |
| `mascara-de-carnaval.png` | olhos | Carnaval (sábado à Quarta-Feira de Cinzas) | Máscara de baile (colombina) roxa e dourada com lantejoulas cobrindo só a área dos olhos, duas peninhas curtas saindo do lado direito de quem olha, sem passar da altura da testa. | serpentina, cachecol, lenço; laço, flor; boné, tiara, coroa, chapéu de aniversário |
| `serpentina.png` | pescoço | Carnaval (extra) | Serpentinas de papel coloridas (rosa, amarelo, azul, verde) enroladas frouxas em volta do pescoço, logo abaixo das bochechas, uma ponta caindo na frente das patinhas sem cobri-las. | máscara de Carnaval, qualquer óculos, qualquer peça de topo, fone, laço, flor |
| `orelhas-de-coelho.png` | topo | Páscoa (Domingo de Ramos ao Domingo de Páscoa) | Tiara fina branca com duas orelhinhas de coelho em pé, brancas com o miolo rosa-claro, entre as orelhas da raposa, sem cobri-las; uma das orelhinhas de coelho levemente dobrada. | qualquer óculos, cachecol, lenço, serpentina, laço, flor |
| `chapeu-de-palha.png` | topo | Festa Junina (junho) | Chapéu de palha de Festa Junina pequeno, aba curta desfiada, dois remendos de tecido xadrez colorido na copa, pousado entre as orelhas, as orelhas passando por fora. | lenço xadrez, cachecol, qualquer óculos, laço, flor |
| `lenco-xadrez.png` | pescoço | Festa Junina (extra) | Lenço xadrez vermelho e branco amarrado no pescoço, logo abaixo das bochechas, nó com as duas pontas caindo na frente, sem cobrir as patinhas. | chapéu de palha, qualquer peça de topo, qualquer óculos, fone, laço, flor |
| `oculos-de-coracao.png` | olhos | Dia dos Namorados (12/6) | Óculos de festa com lentes vermelhas em forma de coração, armação rosa fina, na frente dos olhos. | chapéu de palha, lenço xadrez, todas as peças de topo, cachecol, laço, flor |

Depois de importar: o arquivo já está ligado no código (`Acessorio` e `CalendarioDeDatas`); a peça entra no sorteio
sozinha assim que o PNG existe em `kit/acessorios/`. Confira na ilha forçando a data
(`INARI_DATA_DA_RAPOSINHA=2027-06-12`, bíblia "Calendário").

## Fone v2 · entregue em 04/12/2026

O fone de ouvido foi refeito maior, de concha (conchas azul-índigo, almofadas lilás, arco acolchoado), nas quatro
vistas, com os mesmos nomes de arquivo; só a troca do PNG. Os antigos ficaram no kit em `acessorios/_antigos/` (não
entram no app). Ressalva do Codex: a concha do perfil esquerdo chega a ~223 px na parte mais larga, e os perfis têm
pequenas diferenças na curva do arco.

## Lote v1.7 · P8 a P14 (pedido em 05/12/2026, INA-F77) · entregue em 06/12/2026

**Entrega (INA-F85):** 234 PNGs (53 acessórios, 8 efeitos, 173 quadros em 26 sequências), importados pelos scripts.
Cada acessório é um caso em `Acessorio` e aparece na Lojinha; cada efeito e sequência tem roteiro no diretor (bíblia,
"Roteiros"). Ressalvas do Codex, nenhuma bloqueia:

- `comendo-cup-noodles/05` → `06`: o copo muda um pouco de tamanho e de desenho.
- `corada/03` e `04`: patinhas um pouco maiores enquanto esconde o rosto.
- `feliz-em-repouso/05` e `07`: orelhas mexem menos que o pedido.
- `gorro-de-pompom`: as orelhas ficam por fora, nas laterais; os furinhos não aparecem de frente.
- `headset-gamer`: um iconezinho luminoso de controle nas conchas.

A tabela de sobreposições do Codex contava qualquer pixel em comum; no app só viraram incompatíveis os pares que ficam
errados compostos (bíblia, "Look do dia").


O operador pediu dezenas de acessórios novos (cabeça, rosto, boca, pescoço, orelhas), expressões novas e
comportamentos com objetos (tomar café, tomar sorvete, comer cup noodles, óculos de disfarce…), tudo fofo, bonito ou
engraçado. São 53 acessórios, 8 efeitos, 10 expressões e 16 comportamentos. O arquivo único para colar no Codex é
[`pedido-codex-v1.7.md`](pedido-codex-v1.7.md) (mesmo conteúdo, com as instruções de entrega na frente).

**Fontes de ideia:** acessórios e prendedores kawaii (morango, comida, chapéu de sapinho, orelhas que mexem) em
[Super Cute Kawaii](https://www.supercutekawaii.com/2025/03/kawaii-strawberry-accessories-2/),
[YumeTwins](https://yumetwins.com/news/cutest-japanese-hair-accessories) e
[Bustle](https://www.bustle.com/articles/160188-11-food-themed-hair-accessories-if-eating-is-always-on-your-mind-photos);
comportamentos de bichinho de mesa (comer, beber, cochilar, espirrar, brincar) em
[itch.io](https://itch.io/game-assets/newest/tag-desktop-pet) e em apps de pet virtual. A folha na cabeça (P8) é a
lenda da kitsune, a raposa que põe uma folha na testa para se transformar.

**Ordem de prioridade**, se o Codex entregar por partes: P14 (comportamentos) e P13 (expressões) primeiro, porque dão
vida sem depender de código novo de encaixe; depois P8, P9, P11, P12; por último P10 (boca), que só entra no app
quando a INA-F78 criar o encaixe boca.

**Só a frente.** Como no P7, os acessórios vêm só de frente: o ¾ usa a frente e, de perfil ou de costas, a peça some
com um fade. Perfil e costas ficam para um lote seguinte, só das peças que o operador mais gostar.

**Encaixes** (bíblia, "Look do dia"; a boca e o limite de 0 a 3 peças são da INA-F78): cada peça fica dentro da sua
zona para combinar com as dos outros encaixes sem se sobrepor.

| Encaixe | Zona da peça | Anexe como medida |
|---|---|---|
| topo | entre as orelhas, deixando as orelhas livres; não desce abaixo das sobrancelhas | `acessorios/gorro-de-natal.png` |
| olhos (rosto) | olhos e bochechas, sem subir acima das sobrancelhas nem descer abaixo do nariz | `acessorios/oculos-de-leitura.png` |
| boca | da ponta do nariz ao queixo, entre as bochechas; palito, cabo ou doce que sai para o lado pode passar da bochecha, sem subir acima do nariz | `referencia/00-repouso.png` (boca) |
| ouvidos | sobre as orelhas, com arco por cima da cabeça (não combina com topo) | `acessorios/fone-de-ouvido.png` |
| orelha | base ou ponta de uma orelha só | `acessorios/laco-na-orelha.png` |
| pescoço | abaixo das bochechas, sem cobrir as patinhas | `acessorios/cachecol.png` |

Para **acessório sozinho** vale a frase de sempre (bloco de estilo): só o acessório, na posição exata sobre a cabeça
da referência, o resto transparente.

## P8 · Topo da cabeça (15 imagens, só frente) · entregue na v1.7 (06/12/2026)

| Arquivo | Prompt |
|---|---|
| `folha-de-kitsune.png` | Uma folha verde de árvore, oval com nervura clara, pousada no alto da testa entre as orelhas, levemente inclinada, como a folha que a raposa mágica põe na cabeça para se transformar. Uma faisquinha dourada na ponta. |
| `chapeu-de-sapinho.png` | Chapéu de pescador (bucket hat) verde-claro de sapinho, com dois olhinhos redondos de sapo em cima da copa e bochechinhas rosadas bordadas na frente, entre as orelhas, as orelhas passando por fora. |
| `chapeu-de-morango.png` | Chapeuzinho de tricô em forma de morango: vermelho com sementinhas amarelas, folhas verdes e um cabinho no topo, pousado entre as orelhas. |
| `boina.png` | Boina francesa vermelha com o pininho em cima, caída de lado para a direita de quem olha, entre as orelhas. |
| `chapeu-de-cozinheiro.png` | Chapéu de cozinheiro branco alto e fofo, pregueado, pequeno, entre as orelhas. |
| `chapeu-de-detetive.png` | Chapéu de detetive xadrez marrom e bege com as duas abas (frente e trás) e as orelheiras amarradas em cima, entre as orelhas. |
| `cartola-de-magico.png` | Cartola preta pequena com fita vermelha, um pouco inclinada, entre as orelhas; uma estrelinha brilhando na aba. |
| `gorro-de-pompom.png` | Gorro de lã de inverno mostarda com barra dobrada canelada e um pompom grande e fofo em cima, entre as orelhas, as orelhas passando por fora por dois furinhos. |
| `chapeu-de-pescador.png` | Chapéu de pescador (bucket hat) azul-claro liso, aba curta, entre as orelhas, as orelhas passando por fora. |
| `aureola.png` | Auréola dourada fina e brilhante flutuando um pouco acima da cabeça, entre as orelhas, com um leve brilho em volta. |
| `chifrinhos-de-diabinho.png` | Tiara fina com dois chifrinhos vermelhos e curtos, pontinhas arredondadas e brilhantes, entre as orelhas. Fofo, nada assustador. |
| `capacete-de-obra.png` | Capacete de obra amarelo pequeno, com uma lanterninha na frente, pousado entre as orelhas (o "em construção" de quem programa). |
| `bone-de-helice.png` | Bonezinho colorido de gomos (vermelho, amarelo, azul, verde) com uma hélice no topo, entre as orelhas. |
| `capelo-de-formatura.png` | Capelo de formatura preto com borla dourada caindo para o lado direito de quem olha, entre as orelhas. |
| `coroa-de-flores.png` | Coroa de florzinhas do campo (margaridas, miosótis azuis, botões rosa) com folhinhas, em arco entre as orelhas, sem cobri-las. |

## P9 · Olhos e rosto (10 imagens, só frente) · entregue na v1.7 (06/12/2026)

| Arquivo | Prompt |
|---|---|
| `oculos-de-disfarce.png` | Óculos de disfarce de festa: armação preta redonda e grossa, sobrancelhas pretas grossas, nariz postiço rosado e bigode preto encaracolado, tudo numa peça, na frente dos olhos e do nariz. **Exceção da zona:** o bigode desce até a boca, por isso esta peça não combina com peça de boca. |
| `oculos-3d.png` | Óculos 3D de papelão branco com uma lente vermelha e outra azul-ciano, na frente dos olhos. |
| `oculos-de-natacao.png` | Óculos de natação azul-turquesa com elástico, lentes espelhadas com reflexo, um pouco apertando as bochechas de um jeito engraçado. |
| `oculos-gatinho.png` | Óculos retrô gatinho (cat-eye) rosa com pontinhas para cima e strass nos cantos, na frente dos olhos. |
| `monoculo.png` | Monóculo dourado redondo no olho direito de quem olha, com a correntinha dourada caindo em curva até a bochecha. |
| `mascara-de-dormir.png` | Máscara de dormir de cetim lavanda cobrindo os olhos, com dois olhinhos fechados e cílios bordados em branco (em arco, felizes), elástico passando por trás. |
| `tapa-olho-de-pirata.png` | Tapa-olho de pirata preto no olho esquerdo de quem olha, com uma caveirinha branca fofa, cordinha passando pela testa em diagonal. |
| `oculos-de-realidade-virtual.png` | Óculos de realidade virtual branco e arredondado cobrindo os olhos, uma luzinha azul na lateral, tira passando pela testa, sem subir acima das sobrancelhas. |
| `curativo-na-bochecha.png` | Um curativo bege em X na bochecha direita de quem olha, com um coraçãozinho vermelho desenhado no meio. Só o curativo. |
| `adesivos-de-coracao.png` | Dois adesivinhos de coração rosa brilhantes, um em cada bochecha, logo abaixo dos olhos, com um brilhinho branco. |

## P10 · Boca (8 imagens, só frente; encaixe novo da INA-F78) · entregue na v1.7 (06/12/2026)

Zona da boca: da ponta do nariz ao queixo, entre as bochechas. Nada aqui cobre os olhos. Estas peças só aparecem no
app depois que a INA-F78 criar o encaixe **boca**; podem ser geradas antes.

| Arquivo | Prompt |
|---|---|
| `pirulito.png` | Pirulito redondo em espiral rosa e branco, o palitinho branco saindo do canto direito da boca (de quem olha), o doce do lado de fora da bochecha, sem cobrir os olhos. |
| `palitinho-de-chocolate.png` | Um palitinho de biscoito coberto de chocolate (como os de caixinha) preso no canto da boca, inclinado para cima e para a esquerda de quem olha. |
| `lingua-de-sogra.png` | Língua de sogra de festa (apito desenrolado) listrada amarela e roxa saindo da boca para a frente e para o lado direito de quem olha, com a ponta enroladinha. |
| `bolha-de-chiclete.png` | Uma bolha de chiclete rosa, redonda e brilhante, na frente da boca, do tamanho do nariz até o queixo, com um reflexo claro. |
| `bigode-postico.png` | Bigode postiço preto encaracolado de pontas para cima, logo abaixo do nariz. |
| `rosa-na-boca.png` | Uma rosa vermelha de cabo verde presa entre os dentes, o cabo atravessado na horizontal para a esquerda de quem olha, a flor do lado direito, como num tango. |
| `trevo-na-boca.png` | Um trevinho verde de quatro folhas com o cabinho no canto da boca, as folhas viradas para o lado direito de quem olha. |
| `dentinhos-de-vampiro.png` | Dois dentinhos de vampiro brancos e curtinhos aparecendo para fora da boca fechada, com um brilhinho. Fofo, sem sangue. |

## P11 · Ouvidos, orelha e pescoço (20 imagens, só frente) · entregue na v1.7 (06/12/2026)

**Ouvidos** (com arco por cima da cabeça; não combinam com topo):

| Arquivo | Prompt |
|---|---|
| `protetor-de-orelha.png` | Protetor de orelha de pelúcia branca e fofa, uma bola de pelúcia cobrindo a base de cada orelha, arco fino rosa por cima da cabeça. |
| `headset-gamer.png` | Headset de jogo preto com luzes verde-neon nas conchas, microfone fino saindo da concha esquerda de quem olha até perto da boca. |
| `fone-retro.png` | Fone de ouvido retrô dos anos 80: arco de metal fino e almofadinhas de espuma laranja-claro redondas sobre as orelhas. |

**Orelha** (base ou ponta de uma orelha só):

| Arquivo | Prompt |
|---|---|
| `brinco-de-argola.png` | Brinquinho de argola dourada pequena na ponta da orelha direita de quem olha. |
| `prendedor-de-morango.png` | Prendedor de cabelo em forma de morango vermelho com folhinhas verdes, preso na base da orelha esquerda de quem olha. |
| `prendedor-de-estrela.png` | Prendedor de cabelo amarelo em forma de estrela, com brilho, preso na base da orelha direita de quem olha. |
| `pena-na-orelha.png` | Uma pena azul-turquesa com ponta clara presa atrás da orelha direita de quem olha, inclinada para trás. |
| `lapis-atras-da-orelha.png` | Um lápis amarelo com borracha rosa apoiado atrás da orelha esquerda de quem olha, a ponta para baixo e para a frente, como quem está trabalhando. |
| `folhinha-de-outono.png` | Uma folhinha de bordo vermelho-alaranjada presa na base da orelha esquerda de quem olha. |
| `cerejas-na-orelha.png` | Um par de cerejas vermelhas brilhantes penduradas pelo cabinho na ponta da orelha direita de quem olha, como brinco. |
| `sininho-na-orelha.png` | Um sininho dourado preso por uma fitinha vermelha com lacinho na base da orelha esquerda de quem olha. |

**Pescoço** (abaixo das bochechas, sem cobrir as patinhas):

| Arquivo | Prompt |
|---|---|
| `gravata-borboleta.png` | Gravata-borboleta vermelha de bolinhas brancas, logo abaixo das bochechas, no meio. |
| `bandana.png` | Bandana azul com estampa branca de florzinha, dobrada em triângulo, amarrada no pescoço com a ponta para baixo, sem cobrir as patinhas. |
| `colar-havaiano.png` | Colar havaiano de flores coloridas (rosa, amarelo, roxo) em volta do pescoço, logo abaixo das bochechas. |
| `babador.png` | Babador branco com barra vermelha e um desenho de tigelinha de lámen, amarrado no pescoço, sem cobrir as patinhas. |
| `gravata.png` | Gravata azul-marinho de listras finas diagonais com o nó logo abaixo das bochechas e a ponta descendo até perto das patinhas, sem cobri-las. Um colarinho branco aparecendo dos lados do nó. |
| `medalha-de-ouro.png` | Medalha de ouro redonda com uma estrela em relevo, pendurada numa fita azul e vermelha em volta do pescoço. |
| `colar-de-perolas.png` | Colar de pérolas brancas brilhantes em volta do pescoço, logo abaixo das bochechas. |
| `capa-de-heroi.png` | Capa vermelha de super-herói amarrada no pescoço com um laço dourado, a capa esvoaçando para trás e para o lado direito de quem olha, por trás da cabeça. |
| `cracha.png` | Crachá de cordão azul em volta do pescoço com um cartãozinho branco em branco (sem texto, sem foto), pendurado na frente, sem cobrir as patinhas. |

## P12 · Efeitos novos (8 imagens) · entregue na v1.7 (06/12/2026)

Só o efeito, sem a raposa, posicionado perto da cabeça como `acessorios/coracao.png` do kit (anexe-o como referência
de lugar e tamanho). Aparecem por 2,2 s.

| Arquivo | Prompt |
|---|---|
| `bolhas-de-sabao.png` | Cinco bolhas de sabão de tamanhos diferentes com reflexo arco-íris, subindo à direita da cabeça. |
| `petalas-de-sakura.png` | Seis pétalas de cerejeira rosa-claro caindo em volta da cabeça. |
| `folhas-de-outono.png` | Quatro folhinhas de outono (laranja, vermelha, amarela) caindo em volta da cabeça. |
| `chuva-de-coracoes.png` | Vários coraçõezinhos rosa e vermelhos pequenos subindo em volta da cabeça. |
| `estrela-cadente.png` | Uma estrela cadente amarela com rastro brilhante passando em diagonal acima da cabeça. |
| `reticencias.png` | Três pontinhos pretos em fila numa bolhinha de pensamento branca pequena, à direita da cabeça. Sem texto. |
| `bolha-de-sono.png` | Bolha de sono transparente azulada saindo do nariz, como nos desenhos japoneses: redonda, com reflexo. Posicionada no nariz da referência. |
| `lua-crescente.png` | Uma lua crescente amarelo-clara sorridente de olhos fechados, com duas estrelinhas, acima da cabeça. |

## P13 · Expressões (10 sequências) · entregue na v1.7 (06/12/2026)

Sequências de quadros, cada quadro um PNG 1024 × 1024 com o personagem inteiro, como `quadros/<nome>/` do kit.
O primeiro e o último quadro são o repouso (`referencia/00-repouso.png`), para a cena entrar e sair sem salto. Anexe
a referência e uma sequência do kit parecida (`surpresa/`, `admirando/`, `triste/`). O corpo, as patinhas e o
alinhamento ficam iguais aos da referência; só o rosto, as orelhas e o rabo atuam, salvo onde o prompt pede as patas.

| Pasta | Quadros | Prompt |
|---|---|---|
| `feliz-em-repouso/` | 8 (laço) | **Laço** (`laco: true`; o 8 emenda no 1). Sorriso suave e olhos contentes do começo ao fim. 1–2: respira. 3: pisca. 4: olha para a direita de quem vê. 5: mexe a orelha esquerda (gira um pouco para fora e volta). 6: olha para a esquerda. 7: as duas orelhas dão uma tremidinha. 8: igual ao 1. É o repouso alegre: dá vida sem parecer brava nem triste. |
| `corada/` | 6 | Fica com vergonha: bochechas rosadas, olhos fecham em arco, as duas patinhas sobem e cobrem metade do rosto, espia por entre as patinhas, abaixa as patinhas sorrindo. |
| `apaixonada/` | 6 | Os olhos viram dois corações vermelhos que pulsam (crescem no 3, diminuem no 4), sorrisinho, rubor; volta aos olhos normais. |
| `convencida/` | 5 | Olhos semicerrados, sorrisinho de lado, nariz um pouco para cima, uma sobrancelha erguida; segura; volta. |
| `lingua-de-fora/` | 5 | Pisca um olho e põe a pontinha da língua rosa para fora (careta brincalhona "blé"), segura, recolhe. |
| `risada/` | 6 | Ri de chorar: olhos fechados em arco, boca aberta, cabeça balança, duas lagriminhas de riso nos cantos dos olhos nos quadros 3–4, volta ao sorriso. |
| `emocionada/` | 5 | Olhos ficam enormes e brilhantes, com estrelinhas refletidas, boquinha aberta em "oh", as patinhas juntas embaixo do queixo; volta. |
| `confusa/` | 6 | Inclina a cabeça para o lado, olhos viram espiraizinhas, uma orelha cai; balança a cabeça e volta ao normal. |
| `assobiando/` | 6 | Cara de "não fui eu": olha para cima e de lado, boca em biquinho assobiando, sobrancelhas inocentes, uma notinha musical pequena no 3–4; volta e pisca. |
| `pescando-de-sono/` | 6 | Olhos pesam, a cabeça cai devagar para a frente (2–3), dá um tranco e acorda com os olhos arregalados (4), olha em volta (5) e volta ao repouso. |

## P14 · Comportamentos com objetos (16 sequências) · entregue na v1.7 (06/12/2026)

Mesmo formato do P13 (primeiro e último quadro no repouso, personagem inteiro, alinhamento da referência). O objeto é
pintado no quadro, nas patinhas: o app já põe o que ela segura por cima do acessório (bíblia, regra 6). Anexe a
referência e `quadros/bebendo-agua/` como exemplo de quem segura e bebe. Os objetos são pequenos, do tamanho das
patinhas, e não encostam na borda.

| Pasta | Quadros | Prompt |
|---|---|---|
| `tomando-cafe/` | 8 | Segura com as duas patinhas uma xícara de café branca com fumacinha; sopra (bochechas cheias, 3), bebe um golinho de olhos fechados (4–5), suspira satisfeita com rubor e uma fumacinha subindo (6), abaixa a xícara (7). |
| `tomando-sorvete/` | 8 | Segura uma casquinha com uma bola de sorvete de morango; lambe com a pontinha da língua (2–3), lambe de novo (4), congela o cérebro: olhos apertados, orelhas em pé, tremidinha (5–6), ri e lambe outra vez (7). |
| `comendo-cup-noodles/` | 10 | Segura um copo de macarrão instantâneo com fumacinha e um par de hashis; levanta os fios longos com o hashi (2–3), sopra (4), puxa o macarrão para a boca, fios compridos balançando (5–6), bochechas cheias mastigando feliz (7–8), suspira "ahh" (9). |
| `disfarce/` | 8 | Põe os óculos de disfarce (armação preta, sobrancelhas grossas, nariz postiço e bigode) com as duas patinhas (2–3), olha desconfiada para a esquerda (4) e para a direita (5) de olhos estreitos, finge que nada aconteceu com cara séria (6), tira os óculos (7). |
| `tomando-bubble-tea/` | 6 | Segura um copo de chá com bolinhas de tapioca e canudo grosso rosa; suga (bochechas encolhidas, 3), as bolinhas sobem pelo canudo (4), mastiga feliz (5). |
| `comendo-onigiri/` | 6 | Segura um bolinho de arroz triangular com alga; dá uma mordidinha (3), bochechas cheias mastigando (4), olha a mordida no bolinho e sorri (5). |
| `soprando-bolhas/` | 6 | Segura um soprador de bolhas de sabão em forma de varinha; sopra (3), três bolhas saem e sobem (4–5), ela olha para elas encantada. |
| `lendo-um-livro/` | 8 | Segura um livrinho aberto de capa vermelha; os olhos correm a página (2–4), vira a página com uma patinha (5), arregala os olhos surpresa com a história (6), sorri (7). |
| `regando-plantinha/` | 8 | Segura com as duas patinhas um regadorzinho verde e, à frente das patinhas, um vasinho com um broto; inclina o regador, gotinhas caem (3–4), o broto ganha uma folhinha nova (5–6), ela sorri orgulhosa (7). |
| `tirando-selfie/` | 6 | Levanta um celularzinho com uma patinha, a tela virada para ela; faz biquinho e pisca um olho (3), clarão branco de flash (4), olha a foto no celular e sorri (5). |
| `comendo-pipoca/` | 8 | Segura um baldinho de pipoca listrado vermelho e branco; joga uma pipoca para o alto (2–3), acompanha com os olhos (4), pega com a boca (5), mastiga contente (6–7). |
| `fazendo-bola-de-chiclete/` | 6 | Faz uma bola de chiclete rosa que cresce (2–4) até ficar maior que o nariz, estoura (5) e fica grudada no focinho, ela pisca surpresa e ri. |
| `investigando/` | 6 | Segura uma lupa; aproxima a lupa do olho e o olho aparece enorme na lente (3–4), olha para um lado e para o outro pela lente (5). |
| `tocando-ukulele/` | 8 | Segura um ukulele de madeira clara; dedilha balançando a cabeça no ritmo, olhos fechados, sorriso (2–7), notinhas musicais pequenas no 4 e no 6. |
| `espirro/` | 6 | Fareja, o nariz coça (2), a cara se franze e a cabeça vai para trás (3), espirra "atchim" com a cabeça para a frente e as orelhas para trás (4, uma nuvenzinha pequena saindo), fica surpresa com o próprio espirro (5). Sem texto. |
| `mandando-beijo/` | 6 | Leva uma patinha à boca (2), fecha os olhos e manda um beijo (3), a patinha abre para a frente e um coraçãozinho voa (4–5), ela sorri corada. |

**Manifesto:** cada sequência nova entra no `manifesto.json` do kit no mesmo formato das que já estão lá (quadros,
`duracoesMs` — 140 ms por quadro como base, 400 a 600 ms nos quadros do ápice — e `laco`), para o
`scripts/importar-sequencias-do-kit.sh` ler as durações certas.

## Lote v1.8 · P15 a P18 (pedido em 06/12/2026, INA-F82) · entregue em 06/12/2026 (INA-F92)

O operador tinha a semana de cota do Codex sobrando, com o plano acabando no dia seguinte, e pediu mais trabalho para
ele. O arquivo único para colar é [`pedido-codex-v1.8.md`](pedido-codex-v1.8.md); continua o v1.7 e depende dele
(a P15 desenha as vistas das peças que o v1.7 cria).

- **P15 · Vistas** (180 imagens): perfil esquerdo, perfil direito e costas das 60 peças que só têm frente (53 do v1.7
  e 7 das datas do P7). O v1.7 adiava isso "só para as favoritas"; com cota sobrando, vão todas. Peça que nada mostra
  de costas vem como PNG transparente.
- **P16 · Datas novas** (11 peças com as quatro vistas e 2 efeitos): Dia das Mães, Dia dos Pais, Dia das Crianças,
  Independência, Dia do Programador, Dia do Folclore, Dia da Mentira, Primavera, Dia dos Animais, Dia do Rock e Dia
  do Amigo. Ficaram de fora, de propósito, as datas em que fantasia vira caricatura de um povo (Dia dos Povos
  Indígenas, Consciência Negra) e as que dependem de calendário lunar (Ano-Novo Lunar).
- **P17 · Reações a eventos** (12 sequências): aviso chegando, resposta pronta, PR integrado, CI falhou, cota
  acabando, cota acabou, cota renovou, pergunta nova, pergunta respondida, sessão travada, modo reunião e item
  entregue.
- **P18 · Sequências que esperam arte** (7): ouvindo música separada do "ouvindo" do aviso (ressalva da INA-Q46),
  piscada de verdade, andar para os dois lados, ser arrastada e pousar (raposinha solta, INA-F80) e boa-noite.

**Datas sem arte nova**, só com peças que já existem ou chegam no v1.7 (entram com uma linha em
`CalendarioDeDatas.todas` quando a peça estiver no kit): Dia Internacional da Mulher (8/3, `coroa-de-flores`), Dia do
Trabalhador (1/5, `capacete-de-obra`), Dia do Professor (15/10, `capelo-de-formatura` e `lapis-atras-da-orelha`), Dia
do Chocolate (7/7, `palitinho-de-chocolate`), Dia do Gamer (29/8, `headset-gamer`), Outono (20 a 26/3,
`folhinha-de-outono`) e aniversário do Inari (3/12, data do primeiro commit, `chapeu-de-aniversario`; cai dentro do
Natal, então precisa de prioridade maior que 1).

## Depois de importar

- P5 (feito na v1.6): importar com `scripts/importar-modelo-do-kit.sh`, passar `temTodasAsVistas` para os casos novos
  em `Acessorio` (`GuardaRoupa.swift`) e ajustar o teste `arquivoPorVista`.
- P2 (já feito na v1.5, vale para acessório novo): caso novo em `Acessorio` com `arquivo` e `encaixe`; aparece sozinho na Lojinha (INA-F79).
- P3: caso novo em `Efeito` + roteiro que o use.
- P4: `Reacao` com a sequência + roteiro no `CatalogoDeRoteiros`.
- P6 (feito na v1.6): `.brava` e `.triste` usam `FonteDeReacao(sequencia: "brava-em-repouso", acaoDe: "resmungo",
  poseDaAcao: 3)` (e `"triste-em-repouso"`/`"triste"`): o laço do kit, e a cada `RitmoDoApp.lacosEntreAcoes` voltas a
  ação da sequência antiga; o laço montado sobre o quadro 04 ficou de reserva. Sequência nova importa com
  `scripts/importar-sequencias-do-kit.sh <kit> <nome>`.
- P8 a P14 (feito na v1.7, INA-F85): acessório novo é caso em `Acessorio` (o PNG sai do nome do caso em kebab-case;
  só os que não batem ficam explícitos em `arquivo`), com `encaixe`, fora de `temTodasAsVistas`. Incompatíveis:
  componha o par sobre o modelo e só liste o que fica errado na tela. Sequência nova: `Reacao` + roteiro, com
  `Condicao` de hora, estação ou boca livre quando a cena pede; laço (`feliz-em-repouso`) só com `duracaoAlvo`.
  Efeito novo: caso em `Efeito`, pivô (centro da caixa alfa) em `CorpoVivoView.pivos` e um roteiro.
- P15 (feito na v1.8, INA-F92): importado; `temTodasAsVistas` vale para toda peça e a `voltinha` para qualquer look.
  Dez vistas vieram transparentes de propósito (lista na bíblia).
- P16 (v1.8): Dia das Mães e Dia dos Pais pedem um período novo em `PeriodoDaData` (n-ésimo domingo do mês) e o Dia do
  Programador outro (256º dia do ano). Dia das Crianças (12/10) e Dia dos Animais (4/10) caem no mês do Halloween:
  prioridade 3 para vencerem. Efeitos novos: caso em `Efeito`. Feito na v1.8 (INA-F92): `.domingo(mes:ordem:)`,
  `.diaDoAno`, fogos no Ano-Novo e na Independência, balões no Dia das Crianças.
- P17 (v1.8): cada sequência vira `Reacao` e é tocada no evento dela em `HumorDaRaposinha` (aviso → `falando-com-voce`,
  `.respondeu` → `pronto`, `.sessaoTravada` → `sessao-travada`…). PR integrado, CI falhou, pergunta nova/respondida,
  cota renovou e item entregue pedem sinais novos ligando `ModeloDoGitHub`, `PerguntasDoKit` e a retomada por cota ao
  humor. Feito na v1.8 (INA-F92), tabela na bíblia; sem gatilho ainda: PR integrado e CI que falhou (o leitor do GitHub
  não percebe esses eventos) e item entregue (`humor.donaEntregou`, depende do aviso das donas).
- P18 (v1.8): `ouvindo-musica` substitui a pose do roteiro `musica`; `piscada` vira sequência; andar, arrasto e pouso
  são da raposinha solta (INA-F80) e dos passinhos. Feito na v1.8 (INA-F92), e o `boa-noite` substitui o bocejo
  quando ela pega no sono entre 22 h e 6 h.

## Retoques para depois do v1.8

Anotados na importação do v1.7 (INA-F85) e na entrega do v1.8 (INA-F92); nenhum impede o uso. Entram num lote de
retoque:

- `mascara-de-carnaval-costas.png`: fita e penas abaixo das pontas das orelhas (anotado pelo Codex).
- `colar-havaiano-costas.png` e `colar-de-perolas-costas.png`: a volta sai mais larga que na frente (anotado pelo Codex).

- `comendo-cup-noodles/06.png`: igualar o copo ao do quadro 05.
- `corada/03.png` e `04.png`: patinhas no tamanho das do repouso.
- `feliz-em-repouso/05.png` e `07.png`: orelha mais visível (gira para fora e volta; tremidinha das duas).
- `gorro-de-pompom.png`: as orelhas passando pelos furinhos, como o pedido.
- `headset-gamer.png`: tirar o ícone de controle das conchas (fica só a luz verde).
- `palitinho-de-chocolate.png`: inclinar menos, para não subir até a zona dos olhos (hoje some atrás de oito óculos
  e por isso não combina com eles; com o retoque, os pares saem de `RegrasDeEncaixe.incompativeis`).

