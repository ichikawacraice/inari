# A aba Sessões porta para Swift a regra de sessões e o uso do computador do painel do kit

**Data:** 2026-12-05
**Status:** proposed

## Contexto
O operador pediu (05/12/2026) que o ichikawa-plugins tire o painel web (`perguntas pagina`, porta 4747) e "o que for só da página"; as sessões com etapa, os entregues, o custo, o uso do computador e o ausente passam a morar só no Inari (INA-F60). A regra do estado de cada item (esperando, parada, no PR…, em `lib/sessoes.mjs`) e a coleta do uso (`lib/uso.mjs`, `ps` agrupado por sessão) só existem para a página. O CLI `perguntas` não tem `--json` de sessões nem de uso: `item listar --json` só traz os itens abertos de um projeto, e `custo --json` só o custo.

## Decisão
O Inari lê direto os arquivos do kit (`itens/`, `custo/`, `perguntas/`, `sessoes-do-app.json`, `ausente.json`) e porta para Swift as regras de `sessoes.mjs` (`ItensDoKit.swift`, `PainelDeSessoes.swift`) e de `uso.mjs` (`UsoDoComputador.swift`). Não grava nada em `~/.claude/ichikawa/`.

## Alternativas consideradas
### Pedir ao kit `perguntas sessoes --json` e `perguntas uso --json`
- **Prós:** uma só cópia da regra; o kit continua dono dela.
- **Contras:** o Inari passa a depender de `node` e da versão do plugin para abrir uma aba; cada releitura abre um processo node; o item fica bloqueado até o ichikawa-plugins entregar e soltar release.
- **Por que não:** o pedido ao ichikawa-plugins é de remoção, e a regra que sobra é pequena (~150 linhas) e estável. Se o kit voltar a precisar dela, o caminho é o contrário: ele ler o que o Inari mostra.
### Manter o painel web e abrir a página pelo Inari
- **Prós:** nada a portar.
- **Contras:** contraria o pedido do operador; servidor local a mais, outra janela.
- **Por que não:** o operador decidiu tirar o painel.

## Consequências
- **Melhora:** a aba funciona sem node e sem servidor; o uso só coleta com a seção aberta.
- **Piora:** a regra de estado mora em dois lugares enquanto o kit não apagar `sessoes.mjs`; uma mudança lá não chega aqui sozinha.
- **Depois (INA-F72):** as sessões passaram a vir do próprio app Claude (`claude-code-sessions/`); `sessoes-do-app.json` só corrige, quando fresco. A aba funciona sem o kit.
- **Riscos:** o kit mudar o formato de `itens/` ou de `sessoes-do-app.json`. Mitigação: o `docs/contratos.md` lista os campos lidos, e o pedido ao ichikawa-plugins diz para não mudar o formato sem combinar.
