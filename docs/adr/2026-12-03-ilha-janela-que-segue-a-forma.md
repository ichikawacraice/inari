# A ilha é uma janela que segue a forma; a forma anima dentro dela em SwiftUI

**Data:** 2026-12-03
**Status:** accepted

## Contexto
O desenho aprovado (INA-Q16, plano `docs/planos/2026-12-03-inari-ilha.md`) troca o painel e o balão por uma ilha preta presa ao topo da tela, que cresce de uma pílula de 300 × 32 pt até um quadro de 700 × até 560 pt: largura com mola em 380 ms, altura de 60 a 500 ms, raposinha crescendo junto, e o inverso em ~300 ms. A altura também muda com o conteúdo (de 1 a 10 avisos, 7+ contas). A janela precisa morar acima da barra de menus e do notch, em qualquer tela, sem roubar o foco quando abre sozinha.

## Decisão
Usamos um `NSPanel` sem borda e não-ativante (`JanelaDaIlha`) no nível `.statusBar`, preso ao topo da tela escolhida. O `frame` da janela só muda nos extremos: cresce para o tamanho alvo **antes** de a forma crescer, e encolhe **depois** de a forma encolher. A forma (pílula → quadro), a raposinha e o conteúdo animam dentro da janela, em SwiftUI, com molas e atrasos separados para largura e altura.

## Alternativas consideradas
### Animar o `frame` do `NSWindow` (`setFrame(_:display:animate:)` ou `NSAnimationContext`)
- **Prós:** a janela tem sempre o tamanho da forma; nenhum clique cai em área transparente.
- **Contras:** o AppKit anima o frame com curva própria, sem mola, e fora do passo do SwiftUI; o conteúdo redesenha a cada quadro e treme; largura e altura não se animam com tempos diferentes.
- **Por que não:** não entrega a animação aprovada (mola na largura, altura atrasada).
### Janela fixa do tamanho máximo, sempre transparente, com `ignoresMouseEvents` trocado conforme o mouse
- **Prós:** nenhum redimensionamento de janela; animação 100 % SwiftUI.
- **Contras:** 700 × 560 pt de área invisível no meio do topo da tela, que engole cliques quando a ilha está fechada, salvo um monitor de mouse ligando e desligando `ignoresMouseEvents` o tempo todo.
- **Por que não:** bloquear a barra de abas do navegador e do editor sob a ilha fechada é o pior defeito possível para um app que fica sempre na tela.
### Uma janela por estado (pílula e quadro separados, trocando com esmaecimento)
- **Prós:** simples.
- **Contras:** não "transforma a barra e vai aumentando", que foi pedido com essas palavras.
- **Por que não:** contraria o desenho aprovado.

## Consequências
- **Melhora:** a animação é a do protótipo; fechada, a janela ocupa só a pílula (e a margem da sombra).
- **Piora:** aberta, a margem transparente da sombra (30 pt) e o espaço entre a forma em transição e a borda da janela recebem cliques; durante ~0,3 s ao fechar, a janela ainda tem o tamanho aberto.
- **Riscos:** descompasso entre o fim da animação e o encolhimento da janela (cortar a forma no meio). Mitigação: encolher só depois do tempo da animação de fechar (300 ms, 180 ms com "Reduzir movimento"), e crescer antes de abrir.
- **Altura do conteúdo (INA-F33):** a regra "cresce antes" vale também para a troca de aba e para a lista que muda. A `IlhaView` mede `alturaDoConteudo`, mas a forma desenha `alturaDaForma`, que a `JanelaDaIlha` só copia depois de redimensionar. Antes, a janela crescia na mesma atualização em que a altura começava a animar, e a forma inteira descia (até ~100 pt) e voltava em ~250 ms (medido em vídeo, quadro a quadro).
- **Rolagem pelo conteúdo (INA-F37):** a rolagem do conteúdo tem a altura do conteúdo medido (`alturaDaRolagem`), não a da forma. Presa à forma, que anima atrasada, ela ficava ~0,4 s mais baixa que a tabela de Contas; com "Mostrar barras de rolagem: sempre" aparecia a barra clássica (~15 pt) e o conteúdo de largura fixa se recentrava 7 pt à esquerda, voltando à direita no fim da mola (medido em vídeo, quadro a quadro). A forma recorta o que passar dela, então a rolagem mais alta não aparece.
