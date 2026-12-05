# Medição: sessão travada ou em loop (INA-F51)

- **Data:** 04/12/2026
- **Fonte:** transcripts do Claude Code em `~/.claude/projects/*/*.jsonl` (e `subagents/`) dos últimos 30 dias — 1.864 sessões, 439.441 chamadas de ferramenta; 11 sessões do Codex em `~/.codex/sessions/`.
- **Scripts:** `2026-12-04-sessao-travada/` (rodar com `python3 -I <script> 30 saida.json`; o `codex.py` não leva argumento).

## Silêncio

Intervalo entre eventos que o Inari veria (começo e fim de ferramenta, fala, prompt), sem contar o tempo em que uma ferramenta roda (que tem o próprio prazo). Turno termina no `stop_hook_summary`, na interrupção (`[Request interrupted`), em "No response requested." e em erro de API.

| | p50 | p90 | p99 | p99,9 | p99,99 | máx |
|---|---|---|---|---|---|---|
| silêncio do modelo (s) | 2,1 | 6,2 | 21,1 | 55,3 | 134,5 | 10.091 |

Silêncios acima de 120 s: 89; acima de 600 s: 24 (em 687 mil intervalos).

`simular.py` aplica a regra inteira (silêncio + prazo de cada ferramenta aberta) e conta os disparos:

| limite | disparos em 30 dias |
|---|---|
| 3 min | 296 |
| 5 min | 193 |
| **10 min** | **138** |
| 15 min | 115 |

Abaixo de 10 min os disparos são, na maioria, navegação de browser e comandos legítimos de 4–5 min. Com 10 min, os exemplos inspecionados são de três tipos: Mac dormindo (várias sessões no mesmo minuto, horas de "silêncio"; o Inari usa relógio que para no sono), turno interrompido sem `Stop` (o `idle_prompt` fecha o turno no Inari) e travas reais (comando muito além do próprio timeout, `until … sleep` sem prazo, 11 min a 4,5 h). Não classifiquei os 138 um a um.

## Ferramentas longas

- `Bash` dura até o `timeout` pedido (máx. 600 s); 94 chamadas passaram do timeout em mais de 30 s.
- `Agent` fica calado, mas o subagente manda os próprios eventos (contam como progresso).
- Codex: silêncio do modelo no máximo 408 s; `wait`, `wait_agent` e `sleep` chegaram a 2.941 s (espera legítima, sem prazo).

## Repetição

Rodada = lote de ferramentas de uma mensagem do assistente (no Inari, o que fecha no `PostToolBatch`).

- **Mesma ação** (mesmo conjunto de ferramenta + entrada) 5 rodadas seguidas **dentro de 5 min**: 4 casos, todos a mesma sessão repetindo a chamada a um servidor MCP que falhava. Sem a janela de 5 min: 37 casos, quase todos esperas por processo em fundo (`until grep … sleep`) feitas de propósito.
- **Mesmo erro** 5 rodadas seguidas: 3 casos (todos "Error POSTing to endpoint"); 4 seguidas: 75 rajadas curtas que se resolvem sozinhas.
- Por chamada (não por rodada), repetições seguidas da mesma entrada: 2× 507, 3× 69, 4× 19, 5× 7, 6× 3, 7× 2.

## Custo do hook a mais

`inari-hook` com evento que não espera: 4,7 ms (p50) e 6,5 ms (p90) por chamada. Pre + Post ≈ 10 ms por ferramenta.

## Limites escolhidos

`silencio = 600 s`, `folgaDeComando = 60 s`, `repeticoes = 5`, `janelaDeRepeticao = 300 s`. Regras completas em `docs/contratos.md`, seção "Sessão travada".
