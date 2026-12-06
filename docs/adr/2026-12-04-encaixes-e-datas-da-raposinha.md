# O look da raposinha combina peças por encaixe, e as datas comemorativas vivem numa tabela em código

**Data:** 2026-12-04
**Status:** proposed

Decisão do plano [`2026-12-04-looks-e-datas-f44.md`](../planos/2026-12-04-looks-e-datas-f44.md) (INA-F44), com as
escolhas finas marcadas como *assumidas, a confirmar* pelo operador.

## Contexto

Até a F38 a raposinha usava um acessório por vez, sorteado por peso, com três regras de época escritas no meio do
sorteio (gorro de Natal em dezembro, chapéu de bruxa em outubro, cachecol no inverno). O operador pediu que ela se
vista nas datas comemorativas e que combine acessórios (gorro com óculos), nunca dois chapéus. A arte de cada acessório
é um PNG do quadro inteiro, já alinhado à cabeça da referência, e a tela tem uma única camada de acessório que segue a
âncora da cabeça.

## Decisão

- Cada `Acessorio` declara um `Encaixe` (pescoço, olhos, ouvidos, topo, orelha). Um look tem no máximo duas peças,
  de encaixes diferentes e fora da lista de incompatíveis (`RegrasDeEncaixe`): ouvidos × topo por regra de encaixe, e
  quatro pares medidos na arte (pompom sobre a flor, orelhinhas do fone de gatinho sobre o laço e a flor).
- A ordem dos casos de `Encaixe` é a ordem de desenho. A tela compõe as peças numa imagem só (`CompositorDeLook`) e
  continua com uma camada de acessório: âncora, puf e fade não mudam.
- `CalendarioDeDatas.todas` é uma tabela em Swift: período (mês, dias fixos ou dias relativos à Páscoa calculada),
  prioridade, peças da data e extras. Na data, o look sempre leva uma peça da data e às vezes uma segunda.
- O núcleo recebe o conjunto de peças com arte (`disponiveis`): peça sem PNG nunca é sorteada, e data sem peça com
  arte é ignorada. Assim o código das peças novas entra antes da arte.
- O `raposinha.json` passa a gravar `pecas`; o formato antigo (`acessorio`) continua abrindo.

## Alternativas consideradas

### Calendário em JSON no bundle
- **Prós:** acrescentar data sem recompilar.
- **Contras:** toda data nova pede arte nova, que já exige build; o JSON perderia a checagem de tipo dos acessórios e
  pediria um decodificador e testes de esquema.
- **Por que não:** não há quem edite o calendário fora do código.

### Uma camada de Core Animation por encaixe
- **Prós:** cada peça poderia entrar com o próprio puf.
- **Contras:** multiplica a lógica de âncora, fade e saída por cinco; a troca de look já é uma cena só.
- **Por que não:** compor em imagem dá o mesmo resultado na ilha com uma fração do código.

### Arte pronta para cada combinação
- **Prós:** sem risco de colisão.
- **Contras:** explode o número de imagens a cada peça nova.
- **Por que não:** a arte já vem alinhada ao quadro; a lista de incompatíveis cobre as colisões.

## Consequências

- Peça nova = caso em `Acessorio` com arquivo e encaixe, e o PNG; se colidir com alguma, um par em `incompativeis`.
- Data nova = uma linha em `CalendarioDeDatas.todas`.
- O diretor passa a raciocinar sobre o conjunto de peças (música e rainha exigem topo e ouvidos livres).
- Uma versão anterior do app que abra o `raposinha.json` novo não o entende e sorteia outro look; nada se perde.

## Atualização (INA-F78, 05/12/2026)

- Encaixe novo **boca**, desenhado logo acima do pescoço: pescoço, boca, olhos, ouvidos, topo, orelha. Ainda sem peça;
  a arte entra pelo pedido da INA-F77.
- Um look tem de **0 a 3** peças (`RegrasDeEncaixe.maximoDePecas`). O sorteio escolhe primeiro quantas, favorecendo
  poucas (dia comum 30/40/20/10 % para 0/1/2/3; data 50/35/15 % para 1/2/3), e depois cada peça entre as que combinam
  com todas as já escolhidas. As regras de par (`combinam`) valem para cada par do trio.
- A F78 é dona da lista de encaixes; a lojinha (INA-F79) e os pedidos de arte (INA-F77) a consomem.

## Atualização (INA-F79, 05/12/2026)

- O sorteio do look (`GuardaRoupa.sortear`, os pesos da quantidade e do pool) sai. O look vem da Lojinha: o operador
  veste no provador e guarda roupas no armário (`lojinha.json`); com duas ou mais, elas revezam a cada 2 a 5 horas.
- Ficam os encaixes, o limite de peças (`RegrasDeEncaixe`) e o `CalendarioDeDatas`, que agora só destaca a data na
  Lojinha, sem vestir nada sozinho.
