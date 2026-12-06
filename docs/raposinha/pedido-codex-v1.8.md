# Pedido ao Codex · arte v1.8 da raposinha Inari (P15 a P18)

<!-- Lote v1.8 (INA-F82, 06/12/2026). Resumo em docs/raposinha/pedidos-de-arte.md. Mudou aqui, mude lá. -->

Cole este arquivo inteiro no Codex, com a pasta do kit da Inari aberta. Ele continua o v1.7 (P8 a P14): se o v1.7
ainda estiver em andamento, termine-o antes, porque a P15 desenha as outras vistas das peças que o v1.7 criou.

## Tarefa

Gere a arte v1.8 da raposinha Inari para o kit, nesta ordem:

1. **P15 · Vistas dos acessórios** (180 imagens): perfil esquerdo, perfil direito e costas de todas as 60 peças que
   hoje só têm frente (as 53 do v1.7 e as 7 das datas do P7).
2. **P16 · Datas comemorativas novas** (11 peças × 4 vistas = 44 imagens, mais 2 efeitos).
3. **P17 · Reações a eventos do app** (12 sequências).
4. **P18 · Sequências que ainda esperam arte** (7 sequências).

Use o gerador de imagem com o **bloco de estilo** abaixo colado antes de cada prompt e anexe sempre
`referencia/00-repouso.png`, pedindo para manter o personagem idêntico. O que anexar a mais está em cada parte.

## Entrega

1. Cada imagem: PNG 1024 × 1024, fundo transparente de verdade, nada cortado nem encostando na borda, mesmo
   alinhamento da referência (eixo da cabeça em x = 512, patinhas em y = 820). Nas vistas, o alinhamento é o da vista
   anexada (`modelo/vista-perfil-esq.png`, `vista-perfil-dir.png`, `vista-costas.png`).
2. Acessórios, vistas de acessório e efeitos em `inari/acessorios/<arquivo>.png`; sequências em
   `inari/quadros/<pasta>/01.png, 02.png…`.
3. Cada sequência nova entra no `inari/manifesto.json`, no mesmo formato das que já existem (quadros, `duracoesMs` —
   140 ms por quadro como base, 400 a 600 ms nos quadros do ápice — e `laco`).
4. **Conferência das vistas:** componha cada vista de acessório sobre a vista da raposa correspondente e confira que a
   peça acompanha a cabeça (não flutua, não entra no rosto do lado errado). Nas peças de datas (P16), componha também
   a frente sobre a referência com uma peça de cada outro encaixe (gorro de Natal, óculos de leitura, laço, cachecol,
   fone) e anote os pares que se sobrepõem.
5. No fim, um relatório curto: o que foi gerado, o que ficou com ressalva (arquivo e o que destoa), as peças da P15
   puladas porque a frente do v1.7 não existia, e os pares que colidem. Pode entregar por partes, na ordem acima.

## Bloco de estilo (cole antes de cada prompt)

> Arte de produção para o MESMO personagem da referência anexada: Inari, raposinha de cabeça grande com só duas
> patinhas apoiadas embaixo, sem corpo. Veludo laranja (#F7742A, luz #F97932, sombra #C84B13), bochechas largas
> creme (#F4BB93), olhos grandes castanho-escuros (#261309) com brilho claro (#F8E8E4), nariz pequeno, orelhas
> grandes. Luz de estúdio suave vinda de cima à esquerda, luz de recorte quente. Quadro quadrado 1024 × 1024, fundo
> transparente real, eixo da cabeça em x = 512 e patinhas apoiadas em y = 820, exatamente como na referência. Sem
> chão, sem sombra projetada, sem borda, sem texto, sem moldura. Nada pode encostar na borda do quadro.

Para **acessório sozinho** acrescente: *"Desenhe SOMENTE o acessório, sem a raposa, na posição exata em que ele
ficaria sobre a cabeça da referência; o resto do quadro transparente."*

Para **vista de acessório** acrescente: *"Desenhe SOMENTE o acessório da frente anexada, visto de <perfil esquerdo |
perfil direito | costas>, na posição exata em que ele ficaria sobre a cabeça da vista anexada; o resto do quadro
transparente. Mesmas cores, materiais e tamanho da frente."*

**Encaixes** (zona de cada peça; vale para a P16):

| Encaixe | Zona da peça | Anexe como medida |
|---|---|---|
| topo | entre as orelhas, deixando as orelhas livres; não desce abaixo das sobrancelhas | `acessorios/gorro-de-natal.png` |
| olhos (rosto) | olhos e bochechas, sem subir acima das sobrancelhas nem descer abaixo do nariz | `acessorios/oculos-de-leitura.png` |
| boca | da ponta do nariz ao queixo, entre as bochechas | `referencia/00-repouso.png` (boca) |
| ouvidos | sobre as orelhas, com arco por cima da cabeça (não combina com topo) | `acessorios/fone-de-ouvido.png` |
| orelha | base ou ponta de uma orelha só | `acessorios/laco-na-orelha.png` |
| pescoço | abaixo das bochechas, sem cobrir as patinhas | `acessorios/cachecol.png` |

## P15 · Perfil e costas de todos os acessórios que só têm frente (180 imagens)

Hoje, de perfil ou de costas, essas peças somem com um fade, e a raposinha não dá a volta inteira (`voltinha`) com
nenhuma delas. Para cada peça, três arquivos: `<nome>-perfil-esq.png`, `<nome>-perfil-dir.png` e `<nome>-costas.png`
(`<nome>` = o arquivo da frente sem `.png`). Anexe a frente da peça (`acessorios/<nome>.png`) e a vista da raposa
correspondente (`modelo/vista-perfil-esq.png`, `vista-perfil-dir.png`, `vista-costas.png`). Exemplo do que se espera:
`acessorios/gorro-de-natal-perfil-esq.png`, `-perfil-dir.png` e `-costas.png`, que já estão no kit.

**Regra das costas:** desenhe o que aparece de quem olha por trás da cabeça. Peça que fica inteira na frente do rosto
(óculos, adesivos, boca) mostra só o que sobra para trás: elástico, hastes, tira, cabinho que passa da bochecha. Se
nada aparece de costas, gere o PNG **totalmente transparente** e anote no relatório (a peça segue sumindo de
costas, mas a volta inteira passa a valer com ela). Lado: "esquerda/direita de quem olha" na frente vira o lado oposto da raposa; no
perfil, a peça de uma orelha só aparece inteira quando a orelha dela está do lado de quem olha, e só em parte do outro.

**Ordem:** topo, pescoço, orelha, ouvidos e olhos primeiro (os que mais aparecem de lado); boca por último.

**P7 · peças das datas (7 peças, 21 imagens)**

| Peça | Lembrete para perfil e costas |
|---|---|
| `oculos-de-ano-novo` | armação com os números para a frente; de perfil, a haste até a orelha; de costas, só as hastes |
| `mascara-de-carnaval` | máscara rente aos olhos, peninhas para cima e para o lado; de costas, as peninhas acima da cabeça e a fita |
| `serpentina` | enrolada no pescoço, pontas soltas caindo; de costas, a volta por trás |
| `orelhas-de-coelho` | tiara entre as orelhas, orelhas de coelho para cima; de perfil, as duas se sobrepõem; de costas, o verso branco |
| `chapeu-de-palha` | aba larga e redonda; de perfil, uma elipse fina com a copa; de costas, a copa e a fita |
| `lenco-xadrez` | dobrado em triângulo no pescoço; de costas, o nó |
| `oculos-de-coracao` | lentes de coração na frente; de perfil, uma lente e a haste; de costas, só as hastes |

**P8 · topo (15 peças, 45 imagens)**

| Peça | Lembrete para perfil e costas |
|---|---|
| `folha-de-kitsune` | folha deitada no alto da testa; de perfil, fina e inclinada; de costas, a ponta aparecendo acima da cabeça |
| `chapeu-de-sapinho` | olhinhos de sapo em cima da copa (no perfil, um de cada lado da copa); de costas, a copa lisa e os dois olhinhos |
| `chapeu-de-morango` | folhas e cabinho no topo; de costas, sementinhas também atrás |
| `boina` | caída para a direita de quem olha na frente; mantenha a mesma queda (o lado muda conforme a vista) |
| `chapeu-de-cozinheiro` | alto e pregueado; de perfil, a mesma altura; de costas, as pregas |
| `chapeu-de-detetive` | aba da frente e aba de trás; de perfil, as duas abas visíveis; de costas, a aba de trás em primeiro plano |
| `cartola-de-magico` | mesma inclinação; de costas, a fita vermelha continua atrás |
| `gorro-de-pompom` | barra dobrada em volta, pompom em cima; de costas, a costura e o pompom |
| `chapeu-de-pescador` | aba curta em volta inteira; de perfil, a aba dos dois lados |
| `aureola` | anel dourado plano acima da cabeça; de perfil, uma elipse bem fina; de costas, igual à frente |
| `chifrinhos-de-diabinho` | de perfil, os dois chifres em fila, um meio escondido; de costas, os dois e a tiara |
| `capacete-de-obra` | lanterninha na frente; de perfil, a lanterna para o lado do focinho; de costas, a aba de trás sem a lanterna |
| `bone-de-helice` | hélice em cima; de perfil, a aba para o lado do focinho; de costas, os gomos coloridos e a hélice |
| `capelo-de-formatura` | tábua quadrada; de perfil, um losango fino; a borla cai sempre do mesmo lado da cabeça |
| `coroa-de-flores` | arco entre as orelhas; de costas, as flores aparecem por trás entre as orelhas |

**P9 · olhos e rosto (10 peças, 30 imagens)**

| Peça | Lembrete para perfil e costas |
|---|---|
| `oculos-de-disfarce` | de perfil, o nariz postiço para a frente e o bigode de lado; de costas, só as hastes |
| `oculos-3d` | de perfil, a lente da vista e a haste de papelão; de costas, só as hastes |
| `oculos-de-natacao` | de perfil, uma lente e o elástico até a nuca; de costas, o elástico passando atrás da cabeça |
| `oculos-gatinho` | de perfil, a pontinha para cima e a haste; de costas, só as hastes |
| `monoculo` | só aparece no perfil do lado do olho que o usa; no outro perfil e de costas, transparente (ou só a correntinha) |
| `mascara-de-dormir` | de perfil, a máscara rente e o elástico; de costas, o elástico atrás da cabeça |
| `tapa-olho-de-pirata` | aparece no perfil do lado dele; a cordinha passa pela testa e por trás da cabeça; de costas, a cordinha |
| `oculos-de-realidade-virtual` | de perfil, o volume para a frente e a luzinha azul na lateral; de costas, a tira atrás da cabeça |
| `curativo-na-bochecha` | aparece no perfil do lado da bochecha dele; no outro e de costas, transparente |
| `adesivos-de-coracao` | um em cada perfil (o da bochecha à vista); de costas, transparente |

**P10 · boca (8 peças, 24 imagens; por último)**

| Peça | Lembrete para perfil e costas |
|---|---|
| `pirulito` | de perfil, o palito saindo da boca para a frente e o doce visível; de costas, o doce aparecendo de lado, se passar da bochecha |
| `palitinho-de-chocolate` | de perfil, o palito para a frente e para cima; de costas, transparente |
| `lingua-de-sogra` | de perfil, desenrolada para a frente; de costas, a ponta aparecendo de lado |
| `bolha-de-chiclete` | de perfil, a bolha à frente do focinho; de costas, um pedaço da bolha de cada lado da cabeça |
| `bigode-postico` | de perfil, metade do bigode com a ponta enrolada; de costas, transparente |
| `rosa-na-boca` | de perfil, o cabo atravessado e a flor de um lado; de costas, a flor e o cabo passando dos lados |
| `trevo-na-boca` | de perfil, o cabinho e as folhas para a frente; de costas, transparente |
| `dentinhos-de-vampiro` | de perfil, um dentinho; de costas, transparente |

**P11 · ouvidos, orelha e pescoço (20 peças, 60 imagens)**

| Peça | Lembrete para perfil e costas |
|---|---|
| `protetor-de-orelha` | de perfil, uma bola de pelúcia e o arco; de costas, as duas bolas e o arco |
| `headset-gamer` | de perfil, a concha com luz verde e o microfone para a frente; de costas, as duas conchas e o arco |
| `fone-retro` | de perfil, uma almofadinha laranja e o arco fino; de costas, as duas almofadas |
| `brinco-de-argola` | na ponta de uma orelha só (a direita de quem olha na frente); no perfil do outro lado só um pedaço; de costas, aparece |
| `prendedor-de-morango` | na base de uma orelha só; mesmo raciocínio do brinco |
| `prendedor-de-estrela` | na base de uma orelha só; mesmo raciocínio do brinco |
| `pena-na-orelha` | atrás da orelha, inclinada para trás: aparece inteira de costas |
| `lapis-atras-da-orelha` | atrás da orelha; de perfil, o lápis inteiro; de costas, a borracha rosa aparecendo |
| `folhinha-de-outono` | na base de uma orelha só; mesmo raciocínio do brinco |
| `cerejas-na-orelha` | penduradas na ponta da orelha; de costas, as duas cerejas balançando |
| `sininho-na-orelha` | na base de uma orelha, com fitinha; de costas, o laço da fita |
| `gravata-borboleta` | de perfil, metade da gravata; de costas, a tira que passa atrás do pescoço |
| `bandana` | de perfil, o triângulo de lado; de costas, o nó |
| `colar-havaiano` | flores em volta do pescoço inteiro; de costas, a volta de flores |
| `babador` | de perfil, o babador rente; de costas, o laço da amarração |
| `gravata` | de perfil, o nó e a ponta descendo; de costas, a gola branca e a volta |
| `medalha-de-ouro` | de perfil, a medalha de lado (fina); de costas, a fita atrás do pescoço |
| `colar-de-perolas` | volta inteira; de costas, as pérolas atrás |
| `capa-de-heroi` | de perfil, a capa esvoaçando para trás; de costas, a capa inteira cobrindo atrás, sem cobrir a cabeça |
| `cracha` | de perfil, o cordão e o cartão de lado; de costas, o cordão atrás do pescoço |

## P16 · Datas comemorativas novas (11 peças × 4 vistas = 44 imagens, mais 2 efeitos)

Hoje o calendário tem Natal, Halloween, Ano-Novo, Carnaval, Páscoa, Festa Junina e Dia dos Namorados. Estas são as
datas novas que pedem peça própria. **Cada peça vem com as quatro vistas de uma vez** (`<nome>.png`,
`-perfil-esq.png`, `-perfil-dir.png`, `-costas.png`), para a `voltinha` valer com elas desde o primeiro dia. Anexe a
peça de medida do encaixe (tabela "Encaixes") e, para as vistas, a vista da raposa correspondente.

| Arquivo | Data | Encaixe | Prompt |
|---|---|---|---|
| `colar-de-coracao.png` | Dia das Mães (2º domingo de maio) | pescoço | Cordãozinho dourado fino com um pingente de coração rosa brilhante, logo abaixo das bochechas, no meio. |
| `chapeu-panama.png` | Dia dos Pais (2º domingo de agosto) | topo | Chapéu panamá de palha clara pequeno, com fita marrom-escura, entre as orelhas, as orelhas passando por fora. |
| `cata-vento-na-orelha.png` | Dia das Crianças (12 de outubro) | orelha | Cata-vento de papel colorido (vermelho, amarelo, azul, verde) com cabinho, preso na base da orelha direita de quem olha. |
| `laco-verde-e-amarelo.png` | Independência (7 de setembro) | orelha | Laço de fita verde e amarelo, preso na base da orelha esquerda de quem olha. Sem bandeira, sem texto. |
| `gorro-de-programador.png` | Dia do Programador (13 de setembro; 12 em ano bissexto) | topo | Gorro de lã preto justo, com um pequeno símbolo `</>` bordado em verde-neon na frente, entre as orelhas, as orelhas passando por fora. Só o símbolo, nenhuma letra. |
| `gorrinho-de-saci.png` | Dia do Folclore (22 de agosto) | topo | Gorrinho vermelho de ponta caída, de tecido macio, entre as orelhas, a ponta caindo para trás e para o lado. Só o gorro, sem cachimbo. |
| `nariz-de-palhaco.png` | Dia da Mentira (1º de abril) | boca | Bolinha vermelha de nariz de palhaço, brilhante, encaixada na ponta do nariz da referência. |
| `joaninha-na-orelha.png` | Primavera (22 a 30 de setembro) | orelha | Uma joaninha vermelha de bolinhas pretas, pequena e fofa, pousada na base da orelha direita de quem olha, com uma florzinha branca ao lado. |
| `coleira-com-plaquinha.png` | Dia dos Animais (4 de outubro) | pescoço | Coleirinha de couro azul-marinho com uma plaquinha dourada em forma de coração pendurada na frente, sem texto. |
| `bandana-na-testa.png` | Dia do Rock (13 de julho) | topo | Bandana preta com estampa paisley branca amarrada na testa, acima das sobrancelhas, as pontas do nó caindo de lado atrás. |
| `pulseira-da-amizade.png` | Dia do Amigo (20 de julho) | orelha | Fitinha trançada colorida (rosa, turquesa, amarelo) amarrada na base da orelha esquerda de quem olha, as duas pontinhas soltas caindo. |

**Efeitos** (só o efeito, sem a raposa, perto da cabeça como `acessorios/coracao.png`, anexe-o como referência de
lugar e tamanho; aparecem por 2,2 s):

| Arquivo | Prompt |
|---|---|
| `fogos-de-artificio.png` | Três fogos de artifício pequenos estourando acima da cabeça (dourado, rosa, azul), com faíscas. Para o Ano-Novo e a Independência. |
| `baloes.png` | Três balões de festa (vermelho, amarelo, azul) com cordinhas, subindo à direita da cabeça. Para o Dia das Crianças e aniversários. |

## P17 · Reações a eventos do app (12 sequências)

O app já percebe estes eventos, mas eles não têm cena própria: hoje reaproveitam uma pose genérica (a mesma imagem
parada de "falando" para aviso e resposta, a cara de susto para sessão travada) ou nada acontece. Sequências de
quadros, cada quadro um PNG 1024 × 1024 com o personagem inteiro. O primeiro e o último quadro são o repouso
(`referencia/00-repouso.png`), para a cena entrar e sair sem salto. Anexe a referência e uma sequência parecida do kit
(`surpresa/`, `comemoracao/`, `lendo-a-notinha/`, `segurando-a-ampulheta/`). Objetos são pequenos, do tamanho das
patinhas, pintados nas patinhas, e não encostam na borda. Sem texto em nada (cartões, papéis e telas ficam lisos ou
com símbolos simples).

| Pasta | Quadros | Evento | Prompt |
|---|---|---|---|
| `falando-com-voce/` | 6 | Chegou pedido de permissão ou pergunta do Claude | Olha para quem vê, ergue as orelhas, abre a boquinha como quem chama (2–4, a boca abre e fecha duas vezes), levanta uma patinha de leve (4), espera com a cabeça um pouco inclinada (5). |
| `pronto/` | 6 | O Claude terminou de responder | Ergue com as duas patinhas um cartãozinho branco com um visto verde grande, mostra para quem vê sorrindo (3–4), abaixa o cartão e pisca (5). |
| `pr-mergeado/` | 8 | Um PR foi integrado | Segura um carimbo de madeira, carimba um papelzinho à frente das patinhas (3, tranco do carimbo), um selo verde redondo com visto aparece no papel (4), ela levanta o papel orgulhosa (5–6), pulinho curto (7). Sem logotipo. |
| `testes-falharam/` | 6 | O CI de um PR falhou | Olha um papelzinho com um X vermelho grande, as orelhas caem (3), coça a cabeça com uma patinha (4), suspira e arregaça as patinhas, decidida (5). |
| `cota-acabando/` | 6 | Uso da conta passou de 90 % | Segura um medidorzinho redondo de ponteiro; o ponteiro anda até o vermelho (2–3), ela arregala os olhos e engole seco (4), abaixa o medidor com as orelhas caídas (5). Termina no repouso; o app segue para o laço `triste-em-repouso`. |
| `cota-acabou/` | 8 | A sessão parou porque a cota acabou | Segura uma pilhazinha que vai de verde a vazia em três tracinhos (2–4), a pilha pisca vazia (5), ela amolece, os olhos pesam e as orelhas deitam (6–7). |
| `cota-renovou/` | 6 | A cota renovou e a sessão retomou sozinha | Segura a pilhazinha vazia; ela enche de verde num estalo com faísca (3), os olhos brilham e as orelhas sobem (4), pulinho de alegria (5). |
| `pergunta-nova/` | 6 | Chegou uma pergunta para você no painel de perguntas | Puxa um cartãozinho com um ponto de interrogação grande e o ergue para quem vê (2–3), inclina a cabeça curiosa (4), segura o cartão esperando (5). |
| `pergunta-respondida/` | 6 | Você respondeu uma pergunta | Recebe o cartão de volta, lê com os olhos correndo (2–3), acena com a cabeça satisfeita (4), guarda o cartão e solta um coraçãozinho (5). |
| `sessao-travada/` | 8 | Uma sessão parece travada ou em laço | Segura a ampulheta e percebe que a areia parou (2–3), dá umas batidinhas nela com a patinha (4), sacode a ampulheta (5–6), olha para quem vê preocupada (7). |
| `shh/` | 5 | O modo reunião ligou (tela compartilhada) | Leva uma patinha à boca fazendo "shh", olhos arregalados para o lado (2–3), abaixa as orelhas e encolhe um pouquinho, discreta (4). |
| `entregando-presente/` | 6 | Uma dona entregou o item (trabalho concluído) | Segura uma caixinha de presente com laço e a estende para quem vê (2–4), sorri corada (5). |

## P18 · Sequências que ainda esperam arte (7 sequências)

Mesmo formato da P17.

| Pasta | Quadros | Por que falta | Prompt |
|---|---|---|---|
| `ouvindo-musica/` | 8 (laço) | Hoje a música usa a mesma pose "ouvindo" do aviso pendente (ressalva da INA-Q46): quem olha não sabe se é aviso ou música. | **Laço** (`laco: true`; o 8 emenda no 1). Com o fone de ouvido do kit (`acessorios/fone-de-ouvido.png`), olhos fechados e sorriso tranquilo, a cabeça balança devagar de um lado para o outro (2–7), uma orelha marca o ritmo (4 e 7). Mais calma que a `dancinha`. |
| `piscada/` | 5 | Hoje a piscada é uma imagem só, sem meio-termo. | Olhos meio fechados (2), fechados (3), meio abertos (4), repouso (5). Só as pálpebras mexem. |
| `andando-dir/` | 6 (laço) | Os passinhos e a raposinha solta deslizam a vista ¾ com mola, sem andar. | **Laço.** Vista ¾ direita (`modelo/vista-tres-quartos-dir.png` como referência, no lugar da frente): as duas patinhas alternam o passo, a cabeça sobe e desce um pouquinho, as orelhas balançam. Primeiro e último quadro na vista ¾ parada. |
| `andando-esq/` | 6 (laço) | Idem, para a esquerda. | Espelho do `andando-dir/`, com `modelo/vista-tres-quartos-esq.png`. |
| `sendo-arrastada/` | 6 (laço) | A raposinha solta é arrastável (INA-F80) e hoje não reage ao arrasto. | **Laço.** Erguida no ar: patinhas balançando soltas, orelhas para trás, olhos arregalados que viram riso (3–5), como quem está num balanço. Patinhas um pouco acima de y = 820. |
| `pousando/` | 5 | Ao soltar o arrasto, ela só para. | Cai do alto do quadro (1 um pouco acima, ainda nas patinhas soltas), pousa nas patinhas com as orelhas sacudindo (2–3), se ajeita e sacode a cabeça (4), repouso (5). |
| `boa-noite/` | 6 | O sono começa com bocejo; não há despedida ao fim do dia. | Põe o gorro de dormir do kit (`acessorios/gorro-de-dormir.png`) com as duas patinhas (2–3), acena "boa noite" com uma patinha, olhos fechando (4–5), fecha os olhos sorrindo (6, emenda no `dormindo/`). |

**Manifesto:** cada sequência nova da P17 e da P18 entra no `manifesto.json` do kit no mesmo formato das que já estão
lá (quadros, `duracoesMs`, `laco`), para o `scripts/importar-sequencias-do-kit.sh` ler as durações certas.
