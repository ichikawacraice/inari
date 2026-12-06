# Inari | A4 · Acessibilidade

**Commit lido** `2c3ce6d`

**Escopo** · Interface SwiftUI e AppKit em `Sources/Inari/`, com foco na ilha aberta e fechada, pílula, palco, cartões, Contas, Agenda, Lojinha, Ajustes e janela da raposinha. Foram seguidos os caminhos de abertura, foco, ações de teclado e chegada de avisos. O app ficou fechado para a auditoria. O comportamento efetivo do VoiceOver, da navegação por foco do macOS, do contraste sobre o desktop e das preferências em execução ficou fora da validação.

| Severidade | Achados confirmados no código |
| --- | ---: |
| Crítico | 0 |
| Importante | 5 |
| Menor | 6 |

A compilação de depuração passou. Os valores de contraste abaixo foram calculados a partir dos valores RGB e de superfícies opacas definidas no código.

## Importantes

### A4-01 · Enter e Esc podem decidir o cartão do topo enquanto outro controle está em foco

- **Referências** `Sources/Inari/Ilha/JanelaDaIlha.swift:141`, `Sources/Inari/Ilha/JanelaDaIlha.swift:154`, `Sources/InariNucleo/TecladoDaIlha.swift:72`, `Sources/Inari/ModeloDoApp.swift:260`.
- **Afeta** · Pessoas que usam teclado ou tecnologia assistiva em conjunto com o teclado.
- **Efeito e gatilho** · Na aba Precisa de você, o painel intercepta Enter e Esc antes da passagem ao componente em foco. A guarda libera os campos de texto detectados como `NSText`. Se o primeiro cartão for um pedido de permissão, Enter seleciona “Permitir” e Esc seleciona “Negar” nesse cartão, mesmo quando a pessoa está interagindo com um botão ou com outro cartão e a janela recebe a tecla sem modificadores. A ação é escolhida pela ordem da lista.
- **Correção sugerida** · Deixe o controle em foco receber as teclas. Vincule a ação de atalho ao cartão em foco e use teclas distintas para decisões de permissão que estão fora do foco.

### A4-02 · Os atalhos da pílula fechada só implementam o caminho de toque

- **Referências** `Sources/Inari/Ilha/IlhaView.swift:139`, `Sources/Inari/Ilha/IlhaView.swift:579`, `Sources/Inari/Ilha/MusicaNaPilula.swift:45`, `Sources/Inari/Raposinha/IconeDaRaposinha.swift:26`, `Sources/Inari/Ilha/JanelaDaIlha.swift:128`.
- **Afeta** · Pessoas que usam apenas teclado ou VoiceOver.
- **Efeito e gatilho** · Os controles para abrir a ilha ou ir direto a Avisos, Perguntas, Uso, Contas e Música são gestos de toque rotulados como botões. O painel recolhido não recebe foco de teclado pelo fluxo normal e o atalho global abre a ilha, sem oferecer as ações individuais da pílula. A descoberta por função e a ativação como botão pelo VoiceOver dependem do tratamento que o sistema der ao gesto.
- **Correção sugerida** · Use botões nativos para os atalhos, com rótulo e ação disponíveis à árvore de acessibilidade. Garanta um caminho de teclado equivalente iniciado pelo atalho global e confira a ativação no VoiceOver.

### A4-03 · Uma permissão ou pergunta pode chegar sem anúncio falado

- **Referências** `Sources/Inari/ModeloDoApp.swift:8`, `Sources/Inari/ModeloDoApp.swift:253`, `Sources/Inari/Ilha/JanelaDaIlha.swift:169`, `Sources/Inari/Ilha/JanelaDaIlha.swift:341`.
- **Afeta** · Pessoas com VoiceOver, especialmente com sons do Inari desligados.
- **Efeito e gatilho** · Na chegada de um pedido novo, o modelo altera o cartão, solicita abrir a ilha e toca um som configurável. A abertura automática preserva o foco na janela anterior. O caminho não pede ao VoiceOver que anuncie a chegada. Se a pessoa estiver em outro app, pode descobrir o pedido apenas quando voltar ao painel.
- **Correção sugerida** · Publique um anúncio acessível para pedidos relevantes, sem tirar o foco ou expor o conteúdo privado. Agrupe chegadas próximas e respeite o modo reunião.

### A4-04 · Ativar Reduzir movimento pode deixar uma animação em curso na raposinha

- **Referências** `Sources/Inari/Raposinha/RaposinhaView.swift:80`, `Sources/Inari/Raposinha/RaposinhaView.swift:193`, `Sources/Inari/Raposinha/RaposinhaView.swift:306`, `Sources/InariNucleo/TocadorDeReacao.swift:93`, `Sources/Inari/Raposinha/CorpoVivoView.swift:201`, `docs/raposinha/biblia.md:36`.
- **Afeta** · Pessoas sensíveis a movimento.
- **Efeito e gatilho** · Mudar a preferência enquanto uma reação roda reinicia a tarefa que escolhe roteiros, mas a chave da tarefa que toca os quadros contém só o toque e o modo reunião. Uma sequência que já entrou no laço do tocador continua trocando quadros até o fim ou até mudar o toque. Em sequências de repetição contínua, isso pode durar até chegar outra reação. A camada AppKit interrompe suas próprias animações, mas a tarefa SwiftUI continua entregando quadros.
- **Correção sugerida** · Faça a preferência reiniciar ou cancelar a tarefa de reprodução e troque imediatamente para um quadro estático. Aplique a mesma condição à mola que reposiciona a pose em `RaposinhaView.swift:201`.

### A4-05 · O cartão de perguntas não informa quais opções estão selecionadas

- **Referências** `Sources/Inari/Telas/CartaoView.swift:250`, `Sources/Inari/Telas/CartaoView.swift:268`, `Sources/Inari/Telas/CartaoView.swift:273`.
- **Afeta** · Pessoas com VoiceOver que precisam responder uma pergunta, inclusive de múltipla escolha.
- **Efeito e gatilho** · Cada resposta é um botão com texto. A seleção muda a cor e o símbolo de rádio ou de caixa marcada, sem publicar valor ou traço de selecionado. Ao alternar duas opções e voltar aos botões, o texto acessível explícito continua sendo o mesmo.
- **Correção sugerida** · Use controles de opção e seleção com estado nativo ou exponha estado de seleção em cada botão. Preserve a diferença entre pergunta com resposta única e múltipla.

## Menores

### A4-06 · A pílula sinaliza cota no limite e leitura parada sobretudo pela cor

- **Referências** `Sources/Inari/Ilha/IlhaView.swift:676`, `Sources/Inari/Ilha/IlhaView.swift:703`, `Sources/Inari/Telas/ContasView.swift:198`, `Sources/Inari/Telas/ContasView.swift:226`.
- **Afeta** · Pessoas com daltonismo ou baixa visão e, para o limiar da cota, usuários de VoiceOver.
- **Efeito e gatilho** · Uma leitura de, por exemplo, 95% aparece com o mesmo número quando fresca ou parada. O anel e o texto mudam de cor e o detalhe fica na dica. O rótulo falado menciona leitura parada, enquanto deixa o limiar crítico implícito no número. A barra de cinco horas em Contas também comunica seu limiar pela cor.
- **Correção sugerida** · Adicione um marcador de estado distinguível sem cor e dê nome ao estado em voz alta. Mantenha o valor percentual para consulta.

### A4-07 · Alguns alvos de clique são menores que a área dos controles vizinhos

- **Referências** `Sources/Inari/Telas/LojinhaView.swift:120`, `Sources/Inari/Telas/AgendaView.swift:322`, `Sources/Inari/Ilha/IlhaView.swift:206`.
- **Afeta** · Pessoas com baixa precisão motora ou usando dispositivos apontadores alternativos.
- **Efeito e gatilho** · Remover roupa usa um símbolo de 14 pt em botão simples, deslocado para o canto e sem área ampliada. Cancelar pedido tem área explícita de 28 × 28 pt e os ícones de abas têm 34 × 30 pt. O controle de remoção fica perto do alvo que veste a roupa.
- **Correção sugerida** · Aumente a área interativa sem aumentar o símbolo, usando o espaço do cartão. Dê distância suficiente entre remover e vestir.

### A4-08 · Textos pequenos da ilha usam pontos fixos e podem encolher ainda mais

- **Referências** `Sources/Inari/Ilha/IlhaView.swift:295`, `Sources/Inari/Telas/AjustesView.swift:123`, `Sources/Inari/Telas/ContasView.swift:226`, `Sources/Inari/Ilha/Paleta.swift:38`.
- **Afeta** · Pessoas com baixa visão.
- **Efeito e gatilho** · O palco usa rótulos de 11–12 pt em coluna estreita. As tabelas e os botões também fixam tamanhos, e alguns rótulos são limitados a uma linha. O número do palco pode encolher até 60%. Esses componentes não leem uma preferência de escala de texto e o modo normal mantém os tamanhos fixos dos rótulos.
- **Correção sugerida** · Adote tamanhos semânticos onde o macOS oferecer escala ou uma escala de texto na ilha. Permita quebra de linha e altura flexível para rótulos, inclusive Contas e Ajustes.

### A4-09 · A imagem decorativa da raposinha solta recebe um rótulo de leitura

- **Referências** `Sources/Inari/Raposinha/JanelaDaRaposinha.swift:74`, `Sources/Inari/Raposinha/JanelaDaRaposinha.swift:87`.
- **Afeta** · Pessoas com VoiceOver.
- **Efeito e gatilho** · No modo Raposinha solta, o hospedeiro só arrasta a janela com o mouse e o desenho recebe o rótulo “Raposinha”, sem ação acessível correspondente. A imagem, os acessórios e os efeitos são decorativos nessa janela.
- **Correção sugerida** · Oculte a arte decorativa da árvore de acessibilidade. Exponha ações separadas caso a janela precise oferecer comandos de posicionamento.

### A4-10 · Leitura dos botões de cancelar e remover omite o alvo

- **Referências** `Sources/Inari/Telas/AgendaView.swift:315`, `Sources/Inari/Telas/AgendaView.swift:332`, `Sources/Inari/Telas/LojinhaView.swift:120`.
- **Afeta** · Pessoas com VoiceOver que navegam diretamente entre controles.
- **Efeito e gatilho** · Vários pedidos agendados resultam em botões chamados “Cancelar pedido” e várias roupas resultam em “Tirar da lista”. O rótulo de cada ação não identifica texto ou destino do pedido, nem as peças da roupa.
- **Correção sugerida** · Inclua o destino e um trecho curto do pedido no rótulo acessível. Na Lojinha, inclua o nome das peças, com ambos os rótulos no catálogo.

### A4-11 · Alguns contornos informativos ficam abaixo de 3:1

- **Referências** `Sources/Inari/Ilha/Paleta.swift:3`, `Sources/Inari/Ilha/Paleta.swift:55`, `Sources/Inari/Ilha/IlhaView.swift:43`, `Sources/Inari/Ilha/IlhaView.swift:688`.
- **Afeta** · Pessoas com baixa visão.
- **Efeito e gatilho** · Sem valor de cota, o anel da pílula vira apenas o contorno `#57534E` sobre preto, com **2,75:1**. O mesmo contorno em um botão sobre o cartão `#161514` tem **2,39:1**. Sem preenchimento, pode ser difícil localizar o anel ou perceber a área de ação do botão. O texto do botão usa outra cor.
- **Correção sugerida** · Aumente o contraste do anel vazio e dos contornos que delimitam ações para pelo menos 3:1 sobre a superfície real. Dê ao estado “sem leitura” uma alternativa ao anel vazio.

## Contraste do texto e transparência

| Elemento | Primeiro plano / fundo | Contraste |
| --- | --- | ---: |
| Rótulo secundário do palco | `#A8A29E` / `#000000` | 8,33:1 |
| Secundário e disco do palco, comparação de paleta | `#A8A29E` / `#141210` | 7,41:1 |
| Texto principal da ilha | `#F5F5F4` / `#000000` | 19,25:1 |
| Nome da aba ativa | `#F5F5F4` / `#262422` | 14,18:1 |
| Texto do botão laranja | `#141210` / `#F47B20` | 6,85:1 |
| Cota no limite na pílula | `#F87171` / `#000000` | 7,59:1 |

O conteúdo principal é desenhado sobre preto opaco. A transparência da janela permite o recorte em volta da forma. A inspeção estática não identificou material de fundo translúcido atrás do texto nem um caso confirmado de perda de legibilidade com Reduzir transparência.

## Suspeitas

- **Foco em abas invisíveis quando a ilha está recolhida** · `Sources/Inari/Ilha/IlhaView.swift:90`, `:166`, `:376`, `:709`. A barra de abas permanece na hierarquia e some por opacidade, enquanto a coluna tem um `accessibilityHidden` explícito. Falta verificar se o SwiftUI já poda os elementos com opacidade zero no painel recolhido.
- **Ordem de leitura quando aba e cartões mudam** · `Sources/Inari/Ilha/IlhaView.swift:70`, `:90`, `:219`, `:390`. O foco de abas e cartões não é gerido explicitamente. Falta conferir o destino de Tab, Shift+Tab e do cursor do VoiceOver em cada aba e após remover um cartão em foco.
- **Símbolos redundantes dentro de rótulos nativos** · Os símbolos das miniaturas da Lojinha já são decorativos e a arte da aba Música é ocultada. A locução de símbolos em controles sem rótulo explícito deve ser verificada na árvore do macOS. Os rótulos de acessibilidade específicos que foram lidos usam `tr` ou texto já apresentado pelo modelo.
