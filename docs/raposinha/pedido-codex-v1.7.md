# Pedido ao Codex · arte v1.7 da raposinha Inari (P8 a P14)

<!-- Gerado a partir de docs/raposinha/pedidos-de-arte.md (lote v1.7, INA-F77). Mudou lá, mude aqui. -->

Cole este arquivo inteiro no Codex, com a pasta do kit da Inari aberta.

## Tarefa

Gere a arte nova da raposinha Inari para o kit: 53 acessórios (P8 a P11), 8 efeitos (P12), 10 expressões (P13) e
16 comportamentos (P14). Use o gerador de imagem com o **bloco de estilo** abaixo colado antes de cada prompt e
anexe sempre `referencia/00-repouso.png`, pedindo para manter o personagem idêntico. Para acessórios, anexe também a
peça de medida do encaixe (tabela "Encaixes").

## Entrega

1. Cada imagem: PNG 1024 × 1024, fundo transparente de verdade, nada cortado nem encostando na borda, mesmo
   alinhamento da referência (eixo da cabeça em x = 512, patinhas em y = 820).
2. Acessórios e efeitos em `inari/acessorios/<arquivo>.png`; sequências em `inari/quadros/<pasta>/01.png, 02.png…`.
3. Cada sequência nova entra no `inari/manifesto.json`, no mesmo formato das que já existem.
4. Para cada acessório, componha-o sobre a referência junto com uma peça de cada outro encaixe (gorro de Natal,
   óculos de leitura, laço, cachecol, fone) e anote os pares que se sobrepõem.
5. No fim, um relatório curto: o que foi gerado, o que ficou com ressalva (arquivo e o que destoa) e os pares que
   colidem. Pode entregar por partes, na ordem de prioridade abaixo.

## Bloco de estilo (cole antes de cada prompt)

> Arte de produção para o MESMO personagem da referência anexada: Inari, raposinha de cabeça grande com só duas
> patinhas apoiadas embaixo, sem corpo. Veludo laranja (#F7742A, luz #F97932, sombra #C84B13), bochechas largas
> creme (#F4BB93), olhos grandes castanho-escuros (#261309) com brilho claro (#F8E8E4), nariz pequeno, orelhas
> grandes. Luz de estúdio suave vinda de cima à esquerda, luz de recorte quente. Quadro quadrado 1024 × 1024, fundo
> transparente real, eixo da cabeça em x = 512 e patinhas apoiadas em y = 820, exatamente como na referência. Sem
> chão, sem sombra projetada, sem borda, sem texto, sem moldura. Nada pode encostar na borda do quadro.

Para **acessório sozinho** acrescente: *"Desenhe SOMENTE o acessório, sem a raposa, na posição exata em que ele
ficaria sobre a cabeça da referência; o resto do quadro transparente."*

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

Para **acessório sozinho** vale a frase acima: só o acessório, na posição exata sobre a cabeça
da referência, o resto transparente.

## P8 · Topo da cabeça (15 imagens, só frente)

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

## P9 · Olhos e rosto (10 imagens, só frente)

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

## P10 · Boca (8 imagens, só frente; encaixe novo da INA-F78)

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

## P11 · Ouvidos, orelha e pescoço (20 imagens, só frente)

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

## P12 · Efeitos novos (8 imagens)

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

## P13 · Expressões (10 sequências)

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

## P14 · Comportamentos com objetos (16 sequências)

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

