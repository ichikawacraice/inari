# Bíblia da raposinha

Quem ela é, como vive na ilha e como o código decide o que ela faz. Vale para quem desenha arte nova, escreve roteiro
ou mexe no diretor. Plano de origem: `docs/planos/2026-12-04-raposinha-viva-f38.md` (INA-F38).

## Quem ela é

**Inari** é uma raposinha que mora na ilha do topo da tela e cuida das suas sessões do Claude enquanto você trabalha.

- **Curiosa.** Olha para os lados, espia o canto da tela, fareja. Quando algo chama a atenção, a cabeça vai antes do corpo.
- **Vaidosa, do jeito bom.** Escolhe um look por dia (e se veste para as datas comemorativas) e gosta de como fica: de vez em quando olha para baixo,
  admira e solta um coração. Coroa é dia especial.
- **Tem ideias.** Às vezes fica pensativa e — plim — acende uma lâmpada. Não explica qual foi a ideia.
- **Gentil e discreta.** Nunca faz graça na hora errada: com aviso, pendência ou sessão trabalhando, ela está a
  serviço (ouvindo, digitando, segurando a ampulheta). As surpresas são só para o tempo parado.
- **Tem limite.** Clique demais e ela emburra por dois minutos (F28) — e fica viva emburrada: no laço `brava-em-repouso`
  (arte v1.6) ela respira, pisca brava, olha de lado desconfiada e bate o rabo, e a cada três voltas bufa com fumacinha
  até passar. Triste (cota perto) é igual, no laço `triste-em-repouso` (orelhas caídas, olha para baixo), com a lágrima
  no lugar do bufar. Triste só com motivo (INA-F78): a conta ativa do Claude com o último uso bom em 90 % ou mais
  (`cotaPertoDoFim`). Leitura de cota com erro (o 429 da conta em uso é frequente), nunca lida ou sem a chave não a
  entristecem: a pílula cinza e o cartão de permissão já contam isso. O quadro do laço triste tem cara de emburrada:
  ligado sem motivo, era a "triste ou brava sem motivo".
- **Gosta de carinho.** Um clique faz um gesto feliz; o mais comum (peso 3 contra 1 de cada outro, nunca o mesmo
  duas vezes seguidas) é abraçar o coração, que solta um coração (INA-F78). Sozinha à noite, fica sonolenta e põe o gorro.

Ela não fala, não pede atenção e não cobra nada. O carinho vem de quem olha.

## Regras de vida

1. **Trabalho primeiro.** O diretor só começa um roteiro com ela em repouso (sem aviso, pendência, sessão trabalhando,
   lembrete nem birra). Qualquer evento interrompe o roteiro na hora; o acessório temporário sai junto.
2. **Ritmo de gente, não de metrônomo.** Entre roteiros, 6 a 18 s sorteados. O mesmo roteiro nunca duas vezes seguidas,
   e cada um tem o seu descanso (cooldown).
3. **Surpresa é rara.** No máximo uma surpresa **rara** a cada 6 min e uma **épica** a cada 40 min. O comum (piscar,
   olhar, coçar a orelha) preenche o resto.
4. **Silêncio quando ninguém vê.** Ilha encoberta (tela cheia, outra Space, tela dormindo) ou "Reduzir movimento":
   nada se mexe. Com "Reduzir movimento" o look do dia aparece parado e a troca acontece sem cena.
5. **Nunca flutua.** O acessório acompanha a cabeça em cada quadro; onde a cabeça some (escondida), ele some junto
   com um fade curto. De perfil e de costas cada peça tem a própria arte (desde a v1.8).
6. **O que ela segura fica na frente.** Patas levantadas, teclado, coração, troféu, ampulheta e notinha passam por
   cima do acessório (INA-F75). Não há arte nem dado por pose: `FrenteDaPose` compara cada quadro das sequências do kit
   com o modelo (`olhar-centro`) alinhado pela âncora, abaixo da boca, e redesenha por cima do acessório o trecho de
   cada linha que mudou, com folga dos lados. Olhares e vistas do modelo não passam por isso. Sequência nova com
   objeto na mão: confira o quadro com cachecol antes de importar.

## Look do dia

- **Encaixes.** Cada acessório ocupa um encaixe (85 peças desde a arte v1.8, INA-F92): **topo** (coroa, gorros, bonés,
  tiara, chapéus, orelhas de coelho, folha de kitsune, auréola, chifrinhos, capacete de obra, capelo, coroa de
  flores, chapéu-panamá, gorro de programador, gorrinho de saci, bandana na testa…), **olhos** e rosto (óculos de todo tipo, máscaras, monóculo, tapa-olho, curativo e adesivos de coração na
  bochecha), **boca** (pirulito, palitinho de chocolate, língua de sogra, bolha de chiclete, bigode postiço, rosa,
  trevo, dentinhos de vampiro, nariz de palhaço; a peça fica parada sobre a boca e não acompanha bocejo nem fala), **ouvidos** (fone,
  fone de gatinho, protetor de orelha, headset, fone retrô), **orelha** (laço, flor, brinco, prendedores, pena, lápis,
  folhinha, cerejas, sininho, cata-vento, laço verde e amarelo, joaninha, pulseira da amizade) e **pescoço** (cachecol, serpentina, lenço, gravatas, bandana, colares, babador, medalha,
  capa de herói, crachá, colar de coração, coleira com plaquinha). Um look tem de 0 a 3 peças (`RegrasDeEncaixe.maximoDePecas`), nunca duas no mesmo encaixe.
- **Incompatíveis** (`RegrasDeEncaixe.incompativeis`, medidas compondo a arte): ouvidos com topo (o arco do fone passa
  por cima da cabeça); gorro de Natal e gorro de dormir com a flor (o pompom cai em cima dela); fone de gatinho com o
  laço e com a flor (as orelhinhas de gato ocupam o lugar). O fone v2 (conchas grandes, desde a INA-F54) encosta
  nos óculos e na máscara de Carnaval, mas como se desenha por cima a haste e as peninhas passam por baixo da concha:
  combinam. Fora do fone, as peças das datas não têm um pixel em comum com nenhuma peça que a regra deixa juntar
  (`ArteDoLookTests`).
- **Incompatíveis da v1.7** (INA-F85, compondo cada par que se toca sobre o modelo): encostar não basta; só sai o par
  que fica errado na tela. Óculos de disfarce com toda peça de boca (o bigode desce até a boca); gorro de Natal e gorro
  de dormir com prendedor de estrela, cerejas e pena (o pompom cai em cima, como na flor); fone de gatinho com as peças
  da base da orelha (prendedores, lápis, folhinha, sininho); curativo e adesivos de coração com pirulito, rosa, trevo e
  língua de sogra (o adesivo cairia em cima do doce); monóculo com pirulito, trevo e língua de sogra (a correntinha cai em cima); palitinho de chocolate com oito
  óculos (ele sobe até a zona dos olhos e some atrás da lente; retoque pedido). Combinam, mesmo encostando: fones com
  óculos (a concha cobre a haste), peças de orelha sobre o arco do fone ou a aba do gorro (como o laço) e peça de boca
  na frente do cachecol.
- **Incompatíveis da v1.8** (INA-F92, mesmo critério): fone de gatinho com as quatro peças novas da orelha (cata-vento,
  laço verde e amarelo, joaninha, pulseira da amizade), como com laço e flor; nariz de palhaço com óculos de disfarce
  (que já tem nariz), óculos de realidade virtual e máscara de dormir (cobrem o nariz). Combinam: gorro de Natal e de
  dormir com as peças novas da orelha (ficam ao lado do pompom), fones com elas e colar/coleira com peça de boca.
- **Lojinha (INA-F79):** o look não é mais sorteado: vem da aba Lojinha. No **provador** o operador veste e tira peças
  (respeitando encaixes e o limite de peças); a escolha vale na hora. **Minhas roupas** é o armário
  (`~/Library/Application Support/Inari/lojinha.json`): guardar a roupa vestida a põe na lista, sem duplicar; tirar da
  lista não despe a raposinha. Uma roupa só: ela fica com ela. Duas ou mais: revezam, e a cada 2 a 5 horas
  (`GuardaRoupa.duracaoMinima/duracaoMaxima`) entra outra roupa da lista, nunca a que já está vestida. Na primeira
  abertura da versão com Lojinha ela começa sem nada. A aba (`LojinhaView`, ícone `tshirt`, entre Agendados e Ajustes)
  mostra cada peça numa miniatura da raposinha de referência recortada na cabeça (`MiniaturaDaPeca`); peça que estouraria
  o limite fica apagada.
- **Peça sem arte** no bundle (`kit/acessorios/`) não aparece na Lojinha; data sem peça com arte é ignorada.
- **Datas** (abaixo): a Lojinha só as destaca; nenhuma peça de data é vestida sozinha.
- **Duração:** 2 a 5 horas. Guardado em `~/Library/Application Support/Inari/raposinha.json` (`pecas`; o formato
  antigo, com `acessorio`, ainda abre): fechar e abrir o app não troca o look.
- **Troca:** quando vence, o novo fica pendente e entra no próximo momento de repouso com o roteiro `troca-do-dia`:
  ela olha para baixo, *puf* (o velho encolhe, o novo cresce com mola), um coração sobe e ela pisca.
- **Roteiro que veste** (fone na música, coroa na rainha) põe a peça por cima do look e tira só o que não combina com
  ela; música e rainha só saem com o topo e os ouvidos livres, para nunca tirar a peça da data.
- **Peça já desenhada na arte (INA-F83):** o laço `ouvindo` (pendência e cena de aba) traz o fone fininho antigo
  desenhado na cabeça. Enquanto ele toca, a tela não compõe peça do encaixe ouvidos (fone, fone de gatinho, o fone da
  música): fica o desenhado, nunca dois fones. Fora dele vale o fone v2 (grandão) do look e da música; o roteiro
  `musica` curte a música com a dancinha, sob o fone v2. Quieta (modo reunião), a tela mostra o repouso e a peça do look
  volta. A regra mora em `Reacao.encaixesDesenhados` e `HumorDaRaposinha.pecasNaTela`.
  Desde a arte v1.8 (INA-F92) a música (roteiro `musica` e base com música) usa o laço `ouvindo-musica`, que também
  traz o fone desenhado: enquanto ele toca, a peça de ouvidos do look não é composta. O `boa-noite` traz o gorro de
  dormir desenhado: enquanto ele toca, a peça de topo não é composta.
- **Dormindo,** usa só o gorro de dormir, seja qual for o look; ao acordar volta o do dia. Pega no sono com o
  bocejo de dia e, das 22 h às 6 h, com o `boa-noite` (INA-F92).
- **Em todas as animações:** a cabeça é medida em cada quadro pelos olhos (posição, escala e giro); de olho fechado,
  pelo nariz. As peças do look são compostas numa imagem só, de baixo para cima: pescoço, boca, olhos, ouvidos,
  topo, orelha. Arte nova entra ancorada sem configuração.

## Calendário

Tabela `CalendarioDeDatas.todas` (`Sources/InariNucleo/CalendarioDeDatas.swift`). Datas móveis saem da Páscoa,
calculada para cada ano. Quando duas valem no mesmo dia, vence a de maior prioridade (empate: a primeira da tabela).

| Data | Quando | Prioridade | Peça da data (uma delas) | Extras |
|---|---|---|---|---|
| Natal | dezembro inteiro | 1 | gorro de Natal | cachecol |
| Halloween | outubro inteiro | 1 | chapéu de bruxa | — |
| Ano-Novo | 1 a 7 de janeiro | 2 | óculos de Ano-Novo, chapéu de aniversário | os mesmos dois |
| Carnaval | sábado de Carnaval à Quarta-Feira de Cinzas (Páscoa − 50 a − 46) | 2 | máscara de Carnaval | serpentina |
| Páscoa | Domingo de Ramos ao Domingo de Páscoa (Páscoa − 7 a 0) | 2 | orelhas de coelho | — |
| Festa Junina | junho inteiro | 1 | chapéu de palha | lenço xadrez |
| Dia dos Namorados | 12 de junho | 3 | óculos de coração | chapéu de palha, lenço xadrez |
| Dia das Mães | 2º domingo de maio | 3 | colar de coração | flor |
| Dia dos Pais | 2º domingo de agosto | 3 | chapéu-panamá | gravata |
| Dia das Crianças | 12 de outubro | 3 | cata-vento na orelha | boné de hélice |
| Independência | 7 de setembro | 3 | laço verde e amarelo | — |
| Dia do Programador | 256º dia do ano (13/9; 12/9 em ano bissexto) | 3 | gorro de programador | óculos |
| Dia do Folclore | 22 de agosto | 3 | gorrinho de saci | — |
| Dia da Mentira | 1º de abril | 3 | nariz de palhaço | — |
| Primavera | 22 a 30 de setembro | 1 | joaninha na orelha | coroa de flores |
| Dia dos Animais | 4 de outubro | 3 | coleira com plaquinha | — |
| Dia do Rock | 13 de julho | 3 | bandana na testa | óculos escuros |
| Dia do Amigo | 20 de julho | 3 | pulseira da amizade | — |

As peças do pedido de arte P7 (óculos de Ano-Novo, máscara, serpentina, orelhas de coelho, chapéu de palha, lenço
xadrez, óculos de coração) entram sozinhas quando o PNG chegar ao kit. As onze datas de baixo vieram com a arte v1.8
(P16, INA-F92): dia único vale 3 e vence o mês do Halloween, a Páscoa e o Natal. Ano-Novo e Independência têm o
roteiro `fogos`; o Dia das Crianças, o `baloes`.

**Ver uma data na ilha:** `INARI_DATA_DA_RAPOSINHA=2026-12-15 open Inari.app` faz a Lojinha achar que hoje é
esse dia (a hora segue a real) e destacar a data. Some com `INARI_RELOGIO_DA_RAPOSINHA=20` para trocar de look
em minutos.

### Acrescentar uma data

1. Uma linha em `CalendarioDeDatas.todas`: `id`, nome, prioridade, período (`.mes`, `.dias`, `.pascoa`, `.domingo(mes:ordem:)` ou `.diaDoAno`), peças da
   data e extras.
2. Peça nova? Siga "Acrescentar um acessório" abaixo e peça a arte em `pedidos-de-arte.md`.
3. Um teste em `CalendarioDeDatasTests` com o primeiro e o último dia e o dia seguinte; `swift test --filter
   "CalendarioDeDatasTests|GuardaRoupaTests"`.

## Olhar e mover para o lado

- **Olhares** (9 direções, `kit/modelo/olhar-*.png`): o rosto acompanha o olhar. Batida `olhar(direção, segundos)`.
- **Vistas** (frente, ¾ esq/dir, perfil esq/dir, costas): batida `vista(vista, segundos, passo)`; `passo` anda uma
  fração da largura para o lado, com mola.
- **Acessório em cada vista:** desde a arte v1.8 (INA-F92) toda peça tem arte de perfil esquerdo, perfil direito e
  costas (o ¾ usa a frente); aparece parada sobre a vista, sem *puf*. Onde a peça fica escondida naquele ângulo, o PNG
  é transparente de propósito (monóculo e curativo de perfil direito e de costas; adesivos, palitinho, bigode, trevo,
  dentinhos e nariz de palhaço de costas). A `voltinha` vale com qualquer look.
- **Andar:** passo com deslocamento no sentido da vista ¾ (`passinho-*`, `passeio`) toca o laço `andando-dir` ou
  `andando-esq` do kit enquanto ela anda (INA-F92); com "Reduzir movimento", nada anda.
- O corpo vivo (F18) continua por baixo de tudo: respira, balança e inclina para o mouse.

## Efeitos

Aparecem perto da cabeça e somem sozinhos (2,2 s): **lâmpada** (acende piscando), **coração** (sobe mais),
**estrelinhas** (cintilam), **confete**, **interrogação**, **exclamação**, **nuvem de pensamento**, **três zês** e,
desde a arte v1.5, **notas musicais** (sobem como o coração), **xícara de café**, **flocos de neve**, **borboleta**,
**arco-íris** e **brilho de ideia** (pisca como as estrelinhas) e, desde a arte v1.7, **bolhas de sabão** e **chuva
de corações** (sobem como o coração), **pétalas de sakura**, **folhas de outono**, **estrela cadente**, **reticências**,
**bolha de sono** (no nariz) e **lua crescente** e, desde a arte v1.8, **fogos de artifício** e **balões** (sobem
como o coração). Não bloqueiam a batida seguinte. O pivô de cada um (centro da caixa
alfa do PNG) mora em `CorpoVivoView.pivos`.

## Roteiros

Um roteiro é uma lista de batidas: `pose` (sequência do kit; a arte v1.5 trouxe `trocando-de-acessorio`, `pulinho`, `abracando-coracao`, `admirando`,
`dancinha` e `espreguicando`; a v1.7, dez expressões e dezesseis comportamentos com objetos), `olhar`, `vista`, `pausa`,
`efeito`, `vestir`/`tirar` (acessório temporário), `vestirDoDia`. O catálogo vive em `Sources/InariNucleo/Roteiro.swift`
(`CatalogoDeRoteiros`).

**Condições** (`Condicao`, pela hora local do Mac): manhã 6–11 h, almoço 11–14 h, tarde 14–18 h, noitinha 18–22 h,
noite 22–6 h, escuro 18–6 h; primavera setembro a novembro e outono março a maio (hemisfério sul); **boca livre**
(nenhuma peça de boca: quem come, bebe, sopra, beija, assobia ou mostra a língua não sai de pirulito na boca) e **rosto
livre** (nem olhos nem boca: o `disfarce` desenha os óculos de disfarce na arte); com acessório, sem acessório na
cabeça, de fone (headset e fone retrô contam; protetor de orelha não), sem fone, de frio (gorros, gorro de pompom,
protetor de orelha, cachecol), todas as vistas, troca pendente, **em data** (`emData`: alguma das datas do calendário vale hoje).

| Roteiro | O que acontece | Raridade |
|---|---|---|
| piscadinha, inclinar | o básico de estar viva | comum |
| espiadinha | olha para a esquerda, depois para a direita | comum |
| olhar-em-volta | olha para a esquerda, para baixo de lado, para a direita e para baixo (INA-F78) | comum |
| passinho-dir, passinho-esq | vira ¾, dá um passinho para o lado, olha em volta e volta ao centro (INA-F78) | comum |
| pensativa | nuvem de pensamento, olha para o alto, pisca (INA-F78) | comum |
| nuvens | olha para cima, distraída | comum |
| de-canto | olha para baixo de lado, depois para cima do outro | comum |
| bocejo, coceira, farejar, espiar, notinha, digitar | as poses do kit, cada uma com o seu descanso (coceira, a única que mexe nas orelhas, com peso 2) | comum |
| soneca | três zês e um bocejo (só à noite) | comum |
| troca-do-dia | veste o look novo com *puf*, as patinhas ajeitam o acessório, coração, piscada | comum, passa na frente |
| ideia | olha para cima, a lâmpada acende, piscadinha | rara |
| pensando | fica pensativa até a ideia (pose do kit) | rara |
| curiosa | olha para o alto, interrogação, inclina a cabeça | rara |
| ue | exclamação e cara de surpresa | rara |
| passeio | vira ¾ e dá um passinho para um lado, depois para o outro | rara |
| musica | põe o fone, notas musicais, curte a música no laço `ouvindo-musica` (fone desenhado), tira o fone | rara (topo e ouvidos livres) |
| musica-de-fone | já de fone, notas musicais e dancinha | rara (de fone ou de fone de gatinho) |
| vaidosa | admira o próprio acessório (rubor), solta um coração e pisca | rara (com acessório) |
| voltinha | dá uma volta completa (¾, perfil, costas, perfil, ¾) e estrelinhas | épica |
| festa | confete e comemoração sem motivo | épica |
| rainha | põe a coroa, estrelinhas, pisca, tira | épica (topo e ouvidos livres) |
| espreguicar | estica as patinhas para cima e boceja | comum |
| cafezinho | xícara de café, olha para baixo de lado, pisca | comum (só de manhã, 6 h a 11 h) |
| alegria | pulinho de alegria | rara |
| abraco | abraça um coração junto da bochecha | rara |
| dancinha | notas musicais e balanço da cabeça no ritmo | rara (topo e ouvidos livres) |
| borboleta | uma borboleta pousa na orelha, ela olha e se surpreende | rara |
| neve | olha para cima, flocos de neve caem, pisca | rara (de gorro, gorro de Natal ou cachecol) |
| plim | olha para cima, brilho de ideia, pulinho | rara |
| arco-iris | olha para cima, arco-íris sobre a cabeça, pulinho | épica |
| contente | sorriso de repouso alegre (laço `feliz-em-repouso` por 4,3 s) | comum |
| envergonhada, risada | fica corada e esconde o rosto; ri de chorar | rara |
| apaixonada | olhos de coração e chuva de corações | rara |
| convencida | olhar de quem se acha, com o look | comum (com acessório) |
| blee, nao-fui-eu | língua de fora; assobia com cara de "não fui eu" | comum (boca livre) |
| desejo | olha para cima, estrela cadente, fica emocionada | épica (no escuro, 18 h a 6 h) |
| confusa | olhos de espiral e reticências | rara |
| pescando, boa-noite | bolha de sono e pesca de sono; lua crescente e bocejo | comum (à noite) |
| cafe-da-manha, jardinagem | toma café; rega a plantinha | comum (de manhã; café com boca livre) |
| almoco, onigiri | cup noodles; bolinho de arroz | comum (almoço, boca livre) |
| sorvete, bubble-tea | casquinha (rara); chá com bolinhas | à tarde, boca livre |
| pipoca, leitura | baldinho de pipoca (boca livre); lê um livrinho | comum (à noitinha) |
| disfarce | põe os óculos de disfarce e olha desconfiada | rara (rosto livre) |
| bolhas, chiclete, beijo | sopra bolhas de sabão; bola de chiclete; manda beijo com coração | rara (boca livre) |
| selfie | tira selfie e solta um coração | rara (com acessório) |
| detetive | veste o chapéu de detetive, investiga com a lupa e tira o chapéu | rara (topo, ouvidos e rosto livres) |
| lupa | investiga com a lupa | comum (rosto livre: a lente passa na frente do olho) |
| ukulele | notas musicais e dedilha o ukulele | rara |
| atchim | espirra e se assusta com o próprio espirro | comum |
| sakura, outono | olha para cima, pétalas de cerejeira (primavera) ou folhas de outono (outono), pisca | rara |
| fogos | olha para cima, fogos de artifício e comemoração | comum (Ano-Novo e Independência) |
| baloes | balões e pulinho | comum (Dia das Crianças) |

### Dançando com a música (base, não roteiro)

Com música tocando em qualquer app (INA-F53), a base vira `.dancarComMusica`: fone na cabeça (o look já de fone fica
como está) e o laço `ouvindo-musica` (arte v1.8, 1,38 s por volta, em ciclos de 12,8 s, ritmo fixo: o sistema não
diz o BPM; o fone vem desenhado), com notas musicais ao entrar e a cada volta. Prioridade: ampulheta > ouvindo > **música** > digitando > triste >
repouso. Pausada há 10 s, ela tira o fone e volta ao repouso. Aviso e reação passam na frente como sempre; a regra 4
(silêncio quando ninguém vê) vale também aqui.

### Acrescentar um roteiro

1. Uma linha no `CatalogoDeRoteiros.todos`: `id`, batidas, peso, raridade, cooldown, condições (`Condicao`).
2. Se usar arte nova, importe antes (abaixo). Batida `pose` precisa de `Reacao` com sequência do kit.
3. Rode `swift test --filter DiretorDaRaposinhaTests`: os testes de ritmo valem para o catálogo inteiro.

### Acrescentar um acessório

1. PNG 1024² alinhado a `referencia/00-repouso.png` (ver `pedidos-de-arte.md`).
2. Caso novo em `Acessorio` (`Sources/InariNucleo/GuardaRoupa.swift`) com `encaixe`; o PNG sai do nome do caso em
   kebab-case (`chapeuDeSapinho` → `chapeu-de-sapinho.png`), e só o que não bate entra explícito em `arquivo`. Entra
   sozinho na Lojinha (sem peso de sorteio, que não existe mais) e, se for de data, ganha lugar em
   `CalendarioDeDatas`. Componha com as peças dos outros encaixes sobre o modelo: ficou errado na tela (uma peça em
   cima da outra onde não faria sentido), acrescente o par em `RegrasDeEncaixe.incompativeis`; só encostar não basta.
   Toda peça precisa da arte de perfil e costas (`<nome>-perfil-esq.png`, `-perfil-dir.png`, `-costas.png`; PNG
   transparente onde ela some): o teste `todaPecaTemAsQuatroVistas` cobra.
3. `scripts/importar-modelo-do-kit.sh <pasta-do-kit>` reduz e copia para `kit/acessorios/`.

## Reações a eventos do app (arte v1.8, INA-F92)

Cada evento toca a sua sequência do kit uma vez e volta à base. A fiação mora em `Sources/Inari/ReacoesAosEventos.swift`
e nos métodos do `HumorDaRaposinha`.

| Evento | Cena |
|---|---|
| aviso de permissão, pergunta ou pedido no app | `falando-com-voce` |
| resposta dada pelo Inari | `pronto` |
| sessão travada | `sessao-travada` (turno que falhou segue com o susto) |
| cota da conta ativa passa de 90 % | `cota-acabando`, depois a base triste; também na abertura do app, se já estiver acima |
| parada por cota do Claude (`StopFailure` `rate_limit`) | `cota-acabou`, mesmo com a retomada desligada |
| a retomada mandou ao menos uma sessão continuar | `cota-renovou` |
| pergunta aberta nova no kit (não na primeira leitura) | `pergunta-nova` |
| pergunta respondida ou recomendação aceita pelo Inari (dispensar não conta) | `pergunta-respondida` |
| modo reunião liga | `shh` (toca mesmo quieta; depois ela fica quieta) |
| piscadinha | `piscada` do kit (a antiga fica de reserva) |
| raposinha solta arrastada (mais de 3 pt) / solta | `sendo-arrastada` (laço até soltar; acorda se dormia) / `pousando` |
| uma dona entregou o item, inteiro ou em parte (aviso das donas, INA-F91; parado não conta) | `entregando-presente` |
| PR do operador integrado entre duas leituras do GitHub (não na primeira) | `pr-mergeado` |
| CI de um PR aberto do operador passa a falhar (de novo só depois de sair de falhou) | `testes-falharam` |

PR integrado e CI que falhou (INA-F93): as notificações não trazem esses estados, então a cada leitura do GitHub o
Inari pede pelo `gh` uma consulta GraphQL com os PRs de autoria da conta (30 abertos, com o estado do CI do último
commit, e 10 integrados) e compara com a leitura anterior (`VigiaDePRs`). A primeira leitura, ao abrir, ao religar ou
depois de perder o `gh`/login, só guarda o retrato.

## Palco: uma cena por aba (INA-F71)

Aberta, a ilha põe a raposinha num disco escuro, o palco. Embaixo dele ficam o número que resume a aba, o rótulo e uma linha. A linha só aparece no modo normal.

Ao trocar de aba ela toca a cena da aba e volta à base. Ouvindo, digitando e ampulheta são laços no kit: como cena de aba tocam só 3 s (`Reacao.cenaOuvindo`, `.cenaDigitando`, `.cenaAmpulheta`, `duracaoDaCenaDeAba`), senão ela ficaria presa na cena:

| Aba | Cena |
|---|---|
| Precisa de você | ouvindo |
| Perguntas | pensando |
| Sessões | digitando |
| Agenda | segurando a ampulheta |
| Contas | lendo a notinha |
| Música, Lojinha, Ajustes | nenhuma |

Aviso aberto, lembrete, birra e modo reunião vencem a cena: nesses casos a troca de aba não mexe nela (`HumorDaRaposinha.abaMudou`).

## O diretor

`DiretorDaRaposinha` (núcleo, puro): a cada espera, filtra o catálogo pelo contexto (hora, acessório visível, troca
pendente), pelo descanso de cada roteiro, pelo último escolhido e pelo orçamento de raras e épicas; sorteia por peso.
A troca do dia pendente passa na frente. Para ver muita coisa em pouco tempo (prova, gravação):
`INARI_RELOGIO_DA_RAPOSINHA=20 open Inari.app` divide esperas, descansos, orçamentos e a duração do look por 20.

## Referências de mecânica (só inspiração)

- **Diretor de ritmo** dos jogos (alterna calma e pico, nunca dois picos seguidos) → orçamento de raras e épicas.
- **Pets de mesa e bichinhos virtuais** (Tamagotchi, os pets de mesa que voltaram em 2024–25): o bicho tem rotina,
  sono e humor, e age sozinho enquanto você trabalha → look do dia, sono com gorro, roteiros parados.
- **Mascotes com máquina de estados** (estilo Rive/Duolingo): estados de base + reações por cima, misturados em
  tempo real → base do humor + roteiros + corpo vivo.
- **Recompensa variável:** surpresa rara e imprevisível dá vontade de olhar de novo; frequente demais vira ruído.
- **O que evitar (Clippy):** interromper o trabalho, pedir atenção, repetir piada.
