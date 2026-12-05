# Pedidos de arte da raposinha

Arte que falta para a raposinha viva (INA-F38). Cada pedido traz o nome do arquivo e o prompt pronto para colar no
gerador de imagem. Ordem = prioridade. P1 a P4 foram entregues na arte v1.5 e P5 a P7 na arte v1.6, junto com o fone v2 (todos em 04/12/2026); tudo já está
no app. Não há pedido aberto. Quem decide o que entra no app é a bíblia (`docs/raposinha/biblia.md`).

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

## Depois de importar

- P5 (feito na v1.6): importar com `scripts/importar-modelo-do-kit.sh`, passar `temTodasAsVistas` para os casos novos
  em `Acessorio` (`GuardaRoupa.swift`) e ajustar o teste `arquivoPorVista`.
- P2 (já feito na v1.5, vale para acessório novo): caso novo em `Acessorio` + peso no `GuardaRoupa.sortear` (+ teste de pesos).
- P3: caso novo em `Efeito` + roteiro que o use.
- P4: `Reacao` com a sequência + roteiro no `CatalogoDeRoteiros`.
- P6 (feito na v1.6): `.brava` e `.triste` usam `FonteDeReacao(sequencia: "brava-em-repouso", acaoDe: "resmungo",
  poseDaAcao: 3)` (e `"triste-em-repouso"`/`"triste"`): o laço do kit, e a cada `RitmoDoApp.lacosEntreAcoes` voltas a
  ação da sequência antiga; o laço montado sobre o quadro 04 ficou de reserva. Sequência nova importa com
  `scripts/importar-sequencias-do-kit.sh <kit> <nome>`.
