# "Sempre permitir" devolve a regra ao Claude Code, que a grava nas regras locais do projeto

- **Data:** 2026-12-04
- **Status:** aceito
- **Item:** INA-F48

## Contexto

O operador aprova muitas vezes o mesmo comando (`swift test`, `git status`). O plano da v1 deixou "Sempre permitir" para depois. Medição no Claude Code 2.1.335 do app (04/12/2026, pasta isolada, plano `docs/planos/2026-12-04-sempre-permitir.md`):

- O `PermissionRequest` traz `permission_suggestions`, a regra que o próprio Claude Code gravaria no "não perguntar de novo" (ex.: `Bash` + `swift test *`, destino `localSettings`). Para `Write` no projeto ele sugere `setMode acceptEdits` da sessão, não regra; para leitura fora do projeto, regra `Read` só da sessão.
- O hook pode responder `allow` com `updatedPermissions` (`addRules`, `behavior: allow`, `destination`). O Claude Code grava a regra e o mesmo comando deixa de pedir.
- Com `localSettings` numa sessão em **worktree**, a regra cai no `.claude/settings.local.json` do **checkout principal**, e outro worktree do mesmo repositório já não pede.
- No Codex, `updatedPermissions` é reservado e falha fechado (learn.chatgpt.com/docs/hooks).

## Decisão

- O botão "Sempre permitir" só aparece no cartão de permissão do **Claude**, com o hook ainda esperando, e só quando o Inari acha uma regra estreita (`regraParaSempre`). A linha acima dos botões mostra a regra e o arquivo antes do clique, em laranja quando a regra é arriscada.
- Bash: a regra é a sugestão `addRules` do Claude Code. Sem sugestão, sem botão. Comando destrutivo, de rede, de elevação ou interpretador (na regra ou no comando cru, trecho por trecho; `git`, `gh` e gerenciadores de pacote fora dos subcomandos seguros) **não** tira o botão: a regra aparece com destaque de aviso. Decisão do operador: "pode aparecer, decisão da pessoa se aceita o sempre permitir ou não".
- Ferramenta de arquivo: o Inari monta a regra pela pasta do arquivo relativa à pasta da sessão (`Edit(/notas/**)`), nunca fora dela (symlink resolvido), com curinga no caminho, nem em `.claude`, `.git`, `.gitconfig`, `.gitmodules`, `.mcp.json`, `.husky`, `.vscode` ou `.env*` (comparação sem diferenciar maiúsculas, como o APFS).
- `start_session` (sessão sugerida) fica sem botão: o Inari usa esse pedido para o cartão "Sessão sugerida" (INA-F20), e uma regra permanente o apagaria.
- O botão fica depois do Negar (`Permitir`, `Negar`, `Sempre permitir`), para quem nega pelo costume não gravar regra.
- MCP: regra da ferramenta (`mcp__servidor__ferramenta`, sem conteúdo), com aviso. `WebFetch`: `domain:<host>`, com aviso. Outras ferramentas sem regra estreita (`WebSearch`, `Skill`, `Task`…): sem botão.
- Destino sempre `localSettings`. Quem grava o arquivo é o Claude Code; o Inari não escreve em `settings`.
- O `inari-hook` recalcula a regra antes de escrever: se a decisão que veio do app não bate, responde só `allow`.

## Alternativas consideradas

- **`userSettings`** (`~/.claude/settings.json`): vale em todo projeto; largo demais para um clique.
- **`session`**: some ao fim da sessão; não é "sempre".
- **`projectSettings`** (`.claude/settings.json`): versionado, entra em commit de quem não pediu.
- **O Inari gravar o arquivo**: duplica o que o Claude Code já faz, corre com a gravação dele e erra o checkout principal no worktree.
- **Esconder o botão em comando destrutivo** (o brief original): o operador preferiu decidir caso a caso, com o aviso.
- **Regra montada pelo Inari também no Bash**: o Claude Code já sabe separar comando composto e escolher o prefixo; repetir isso é fonte de divergência.

## Consequências

- Um clique com aviso pode gravar regra larga e perigosa (ex.: `git push *`); o aviso mostra a regra inteira antes.
- O botão não aparece em comando que o Claude Code não sabe resumir nem em `WebSearch`, `Skill` e `Task`. Em `Write` no projeto o Claude Code sugere modo, não regra; a regra é a que o Inari monta.
- O operador desfaz uma regra editando `.claude/settings.local.json` do projeto (ou `/permissions` no Claude Code).
- Os hooks do Claude apontam para o `inari-hook` de `~/Applications/Inari.app`. Um build aberto de outra pasta conversa com o hook desse app: se ele for anterior a este item, não decodifica `permitirSempre`, solta o pedido (`semDecisao`) e o aviso nativo do app do Claude assume, embora o cartão já diga "Sempre permitido". Por isso a prova real roda com o build desta branch em `~/Applications/Inari.app`.
- Codex: sem botão até o Codex aceitar `updatedPermissions`.
