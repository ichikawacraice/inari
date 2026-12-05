# Enviar mensagem a uma sessão do app do Claude pela Acessibilidade

- **Data:** 2026-12-04
- **Status:** aceito
- **Item:** INA-F47

## Contexto

Em 04/12 a cota acabou e o operador teve de abrir cada sessão parada e mandar continuar. O INA-F47 automatiza isso, e as próximas ondas (responder pela ilha, agendar pedido, arrastar para a sessão) precisam da mesma peça: pôr um texto na conversa de uma sessão como se o operador o tivesse digitado. As sessões vivem no app desktop do Claude (Electron); o processo do Claude Code de cada uma é do app, e o Inari só conversa com ele pelos hooks, que não aceitam mensagem nova.

Medição (04/12/2026, app do Claude com Claude Code 2.1.335):

- A árvore web do app, ligada com `AXManualAccessibility` (como no INA-F19), expõe a conversa na tela em `AXWebArea.AXURL = https://claude.ai/epitaxy/local_<uuid>` e o campo de mensagem como `AXTextArea` de título `Prompt` (vazio = `"\n"`).
- `claude://claude.ai/epitaxy/<id>` mostra a conversa em ~0,5 s sem trazer o Claude para a frente (aberto com `activates = false`).
- Pôr o texto no `AXValue` do campo atualiza o estado da página: aparece o `AXButton` `Enviar`. `AXPress` nele mandou a mensagem, que chegou à sessão (~0,9 s no total), e o campo voltou a vazio.

## Decisão

- A peça é o protocolo `EnviaMensagem` no núcleo (`enviar(_:para:) async -> ResultadoDoEnvio`), com as regras de conferência puras e testadas (`linkSeguroDaSessao`, `mostraSessao`, `campoVazio`, `linkDeVolta`). O app a implementa em `EnviadorDoClaude` pela Acessibilidade: espera o operador parar de digitar no Claude → deep link → confere que há uma só conversa na tela com a URL da sessão-alvo e um só campo `Prompt` dentro dela → confere que o campo está vazio → `AXValue` → `AXPress` em `Enviar` → espera o campo esvaziar → reabre a conversa que estava na tela.
- Nunca escreve sem as três conferências (sessão certa, campo dentro dela, campo sem rascunho) nem com o operador digitando no Claude. Nunca levanta, foca, move nem redimensiona janela.
- Um envio por vez; quem usa a peça trata os resultados (`enviou`, `semPermissao`, `naoAchou`, `rascunho`, `sessaoInvalida`, `ocupado`). A peça não sabe se a sessão ainda precisa da mensagem: quem usa confere antes (a retomada por cota lê o fim da transcrição).

## Alternativas consideradas

- **`claude --resume <id> -p "continue"`**: abre outro processo na mesma transcrição, fora do app; a conversa aberta no app não vê o turno e os dois processos disputam o arquivo.
- **Deep link com o texto** (parâmetro de prompt no `claude://`): não achei suporte no app (sem parâmetro de prompt no `app.asar`); seria contrato não documentado de qualquer forma.
- **Teclado sintético** (`CGEvent` com o texto e Enter): exige o Claude na frente e o campo com foco, e o texto cairia onde estivesse o foco — risco de escrever no lugar errado.
- **Ferramenta `send_message` das sessões (MCP do app)**: só existe para sessões do próprio app, não para um processo de fora.

## Consequências

- Depende do texto da interface (`Prompt`, `Enviar`/`Send`) e da URL `/epitaxy/` do app; mudança no app → `naoAchou`, nunca escrita no lugar errado.
- Exige a permissão de Acessibilidade do Inari (a mesma do INA-F19); o build ad hoc pode perdê-la a cada build novo.
- A conversa na tela do app troca por ~1 s em cada envio e depois volta; com vários envios seguidos, o operador vê a tela passar por elas.
- CLI no terminal e Codex ficam sem envio: o primeiro não tem por onde receber texto; o segundo pede medição própria (app ChatGPT/Codex).
- Rascunho do operador nunca é apagado: a sessão com rascunho fica sem a mensagem.
