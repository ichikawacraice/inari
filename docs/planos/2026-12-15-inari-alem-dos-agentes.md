# Inari além dos agentes

**Data:** 15/12/2026
**Status:** aprovado em conversa ("vamos fazer tudo"); cada etapa ainda passa por desenho curto antes do código.

## Por quê
O Inari nasceu preso ao Claude Code e ao ichikawa-plugins. O operador hoje usa o Orca e quer um produto que outras pessoas desejem: a raposinha cuida do dia de quem trabalha no Mac, e os agentes são uma conexão entre várias.

## Já feito
- Perguntas do Orca na ilha, sem hook (PR #111).
- Remover conta que não está em uso (PR #111).

## Próximas etapas, nesta ordem
1. **Conexões** (Ajustes): uma tela com o que o Inari sabe ler, cada uma com ligar/desligar e o que instala. Orca, Calendário, GitHub e música não instalam nada; Claude Code e Codex fora do Orca instalam hooks; ichikawa-plugins só lê arquivos. Detectar o que existe no Mac e sugerir. Hook disparado dentro do Orca (`ORCA_AGENT_HOOK_PORT` no ambiente) é ignorado para não duplicar o cartão. Testar "sem ichikawa-plugins" com `ICHIKAWA_HOME` numa pasta vazia.
2. **Reuniões:** EventKit (Calendário do Mac, que já recebe contas Google). Aviso 10 min e 1 min antes, com botão **Entrar** quando o evento tem link (Meet, Zoom, Teams). Liga o modo reunião na hora do evento.
3. **Lembrete rápido:** atalho abre um campo; "15h ligar pro João" vira lembrete com cartão na hora. Guardado como a agenda (`agenda.json`).
4. **Resumo da manhã:** na primeira abertura do dia, um cartão com as reuniões, os PRs esperando você e o que as sessões terminaram desde ontem.
5. **Foco:** 25 min em que a ilha segura os avisos (como o modo reunião) e depois conta o que chegou.

## Depois (sem data)
"Enquanto você estava fora" ao voltar ao Mac; avisos de deploy/CI; bateria do Mac e do fone; prateleira de arquivos; ação do app Atalhos para qualquer app mandar um cartão; raposinha que evolui com o uso.

## Fora
Chat com IA dentro do Inari (custo e chave de API; não é o que falta). Cobrança das funções atuais (memória `monetizacao-inari`).
