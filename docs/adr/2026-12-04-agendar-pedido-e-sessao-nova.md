# Agendar pedido e criar sessão nova pela tela do app do Claude

- **Data:** 2026-12-04
- **Status:** aceito
- **Item:** INA-F57

## Contexto

O operador quer deixar trabalho pesado para fora do horário ou para quando a cota renovar ("rode isso às 02:00"). O destino pode ser uma sessão que já existe ou uma sessão nova num projeto. A F47 já manda texto a uma sessão existente pela Acessibilidade. Faltava criar sessão nova: a peça da F19 só aperta "Criar sessão" no cartão de sessão sugerida, que precisa de uma proposta já feita.

Medição (04/12/2026 ~23:50 SP): `claude://code/new?source=desktop_action` mostra, sem trazer o app para a frente, a tela de sessão nova (`AXURL = https://claude.ai/epitaxy`) com o campo `Prompt` e o seletor `Pasta: ~/…`; o menu do seletor lista as pastas recentes pelo nome. O app do Claude também tem tarefas agendadas próprias (`epitaxy/scheduled/`), por hora ou cron, guardadas em arquivo interno do app.

## Decisão

- A agenda mora no Inari (`agenda.json`), com o relógio injetado no núcleo. Envia na hora ou ao voltar (Mac acordou, Inari abriu), com aviso de atraso; mais de 12 h depois, não envia.
- "Quando a cota renovar" vira hora fixa ao agendar, lida da cota da conta ativa (+ 1 min).
- Sessão existente: a peça `EnviaMensagem` da F47. Sessão nova: `CriaSessao`, implementada pela tela de sessão nova do app (deep link, escolha da pasta no menu, `Prompt`, `Enviar`), com as mesmas conferências: tela única certa, seletor mostrando a pasta pedida, campo vazio.

## Alternativas consideradas

- **Tarefas agendadas do próprio app do Claude:** criam sessão nova numa hora, mas não há como o Inari criá-las sem escrever no arquivo interno do app (contrato não documentado), e não têm "quando a cota renovar" nem envio a sessão existente.
- **Esperar a leitura da cota dizer "abaixo de 100%"** em vez da hora fixa: a leitura pode atrasar ou falhar; a hora de renovação é a que a própria API informa. Custo aceito: trocar de conta antes não adianta o envio.
- **Acordar o Mac** (`pmset schedule wake`): exige root. Fica para depois, se o operador pedir.

## Consequências

- Depende dos textos da tela de sessão nova (`Pasta: `, `Prompt`, `Enviar`) e da URL `/epitaxy`; mudança no app → `naoAchou` e cartão, nunca escrita no lugar errado.
- Pasta fora do menu de recentes do app, ou com nome repetido sem desambiguação, não é escolhida.
- Ambiente, worktree, modelo e permissões da sessão nova são os que a tela mostra (os da última sessão criada à mão).
- Na hora do envio a tela do Claude passa ~2 s pela sessão nova e volta à conversa que estava aberta.
