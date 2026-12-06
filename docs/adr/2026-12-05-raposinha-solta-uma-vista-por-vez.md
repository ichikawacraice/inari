# Raposinha solta: janela própria e uma `RaposinhaView` por vez

**Data:** 2026-12-05
**Status:** accepted

## Contexto
O operador quer a raposinha solta na tela (INA-F80): sem moldura, por cima de tudo, arrastável, só para ver as animações, e fora da ilha enquanto estiver solta. A `RaposinhaView` não é só desenho: ela roda o `dirigir()` (o diretor escolhe roteiros) e, ao fim de cada reação, chama `humor.animacaoTerminou()`. Duas vistas no mesmo `HumorDaRaposinha` sorteariam roteiros em dobro e avançariam a fila de reações duas vezes por reação.

## Decisão
`JanelaDaRaposinha`, um `NSPanel` sem borda e não-ativante no nível `.statusBar`, em todos os espaços, hospeda a mesma `RaposinhaView` no mesmo `modelo.humor`. Enquanto a opção está ligada, a `IlhaView` não desenha a `RaposinhaView` dela, nem na pílula nem aberta. Na pílula fechada fica só um ícone parado (`IconeDaRaposinha`, o quadro de repouso do kit, sem look, reação nem diretor), no lado e lugar de sempre, para marcar que a barra é dela (INA-F84); aberta, nada. O arrasto é do AppKit (`performDrag` no `mouseDown` do hospedeiro), e a posição vai para os ajustes ao soltar. Desligar fecha a janela e tira a vista (escondida, ela seguiria dirigindo o humor).

## Alternativas consideradas
### Separar quem dirige de quem desenha (diretor no modelo, vistas só tocam)
- **Prós:** a raposinha poderia aparecer na ilha e solta ao mesmo tempo.
- **Contras:** move o diretor e o fim das reações para fora da vista; é a área do INA-F78, em paralelo.
- **Por que não:** o pedido não quer as duas ao mesmo tempo; fica como caminho se um dia quiser.
### `isMovableByWindowBackground`
- **Contras:** o `NSHostingView` não diz que o fundo move a janela; o arrasto falha ou depende de detalhe do SwiftUI.
- **Por que não:** `performDrag` é explícito e devolve o controle no fim do arrasto, que é quando gravamos.

## Consequências
- **Melhora:** mesmas animações, mesmo humor, sem lógica duplicada.
- **Piora:** solta, a pílula mostra só o ícone parado: não reage nem veste o look (INA-F84; antes ficava vazia).
- **Riscos:** posição guardada numa tela que sumiu; mitigado por `PosicaoDaRaposinhaSolta`, que volta ao canto da tela principal.
