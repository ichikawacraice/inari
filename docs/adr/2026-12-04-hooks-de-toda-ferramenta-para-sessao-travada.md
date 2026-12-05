# Hooks de toda ferramenta para avisar sessão travada ou em loop

- **Data:** 2026-12-04
- **Status:** aceito
- **Item:** INA-F51

## Contexto

O operador quer saber quando uma sessão do Claude ou do Codex empacou (muito tempo sem passo novo) ou entrou em loop (a mesma ação ou o mesmo erro várias vezes seguidas). Até aqui o Inari só recebia `PreToolUse` de `AskUserQuestion` e de `start_session`, `PostToolUse` dessas e o `PostToolBatch`: não sabia quando uma ferramenta começava, quanto podia durar (`timeout` do Bash) nem quando falhava. Medição em `docs/medicoes/2026-12-04-sessao-travada.md`.

## Decisão

- O Claude ganha `PreToolUse`, `PostToolUse` e `PostToolUseFailure` **sem matcher** (toda ferramenta). As entradas com matcher (`AskUserQuestion`, `start_session`, `dismiss_task`) saem: a entrada sem matcher já cobre essas ferramentas, e duas entradas fariam o hook rodar duas vezes (dois cartões de pergunta).
- O Codex ganha `PreToolUse` sem matcher (o `PostToolUse` já era de toda ferramenta).
- O `inari-hook` lê também `tool_use_id`, `error` e `is_interrupt`.
- Uma `VigiaDeTravamento` no núcleo guarda, por sessão, o turno, as ferramentas abertas com o prazo de cada uma e as rodadas; o `Coordenador` consulta a vigia a cada 15 s (relógio que para no sono) e mostra o cartão "Sessão travada?".

## Alternativas consideradas

- **Ler o transcript** (`transcript_path`) num vigia de arquivo: sem hook novo, mas o formato do `.jsonl` não é contrato, o Codex grava em outro lugar e outro formato, e o prazo da ferramenta teria de ser reconstruído do texto.
- **Só `PostToolUse`** (sem o começo): não distingue "ferramenta longa rodando" de "modelo parado"; o silêncio entre `PostToolUse` tem p99,9 de 595 s (comandos longos legítimos), o que forçaria um limite alto demais.
- **Matcher por lista de ferramentas**: a lista muda a cada servidor MCP novo; o custo de toda ferramenta é pequeno.

## Consequências

- +~10 ms por chamada de ferramenta (dois hooks de ~5 ms que saem em seguida).
- Hooks instalados antes contam como "não instalados": o operador clica Instalar de novo nos Ajustes. No Codex, a definição muda e é preciso confiar de novo em `/hooks`.
- `AskUserQuestion` e `start_session` continuam funcionando pela entrada sem matcher (o hook olha `tool_name`).
- Limites (10 min, 5 rodadas em 5 min) vêm da medição e mudam num número só (`LimitesDeTravamento`).
- Codex fica sem o laço de "mesmo erro": não tem evento de falha de ferramenta.
