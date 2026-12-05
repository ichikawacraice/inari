# Resumo do turno no cartão "Esperando você" (INA-F52) — plano

> Para quem executa: use orquestracao:executar-plano. Passos em checkbox (`- [ ]`).

Desenho: dispensado — o brief já decide o formato (título, resumo de 2 frases limpas, pergunta em destaque, "Ver tudo" legível, sem modelo), como proposta *assumida, a confirmar*.

**Objetivo:** o cartão "Esperando você" mostra o título da sessão, um resumo curto e limpo do que foi feito e, se houver, a pergunta ao operador em destaque — tudo local, sem modelo.
**Arquitetura:** uma função pura no núcleo (`resumirTurno`) limpa o markdown e separa resumo, pergunta e texto legível; um leitor lê a última fala do Claude do transcript (o `idle_prompt` não a traz); o `ModeloDeCartao` ganha `destaque`; o `CartaoView` desenha.
**Stack:** Swift 6, SwiftPM, SwiftUI, Swift Testing.
**Branch:** `f52-cartao-esperando` a partir de `origin/develop`
**Verificação por tarefa:** `swift test --filter <Suite>` + `swift build`

## Medição (04/12/2026)

- O `Notification idle_prompt` do Claude Code 2.1.335 manda `message: "Claude is waiting for your input"`, `title`, `notification_type` e os campos comuns (`transcript_path` entre eles). **Não traz `last_assistant_message`** (lido no binário: a função monta `{...comuns, hook_event_name:"Notification", message, title, notification_type}`). Resultado: hoje o cartão do Claude mostra sempre "A sessão terminou o turno.".
- No Codex, o "Esperando você" nasce do `Stop`, que traz `last_assistant_message` cru: markdown, tabelas e blocos de código entram no corpo, cortados em 240 caracteres / 6 linhas.
- Mensagens reais (39 transcripts recentes): a maioria tem 1–2 frases; as longas trazem tabela markdown, links `[F51](#local_…)`, crases e negrito.

## Restrições globais

- Textos da interface em PT-BR; identificadores em português sem acento.
- Nada chama modelo nem rede.
- Leitura do transcript só do fim do arquivo (no máximo 512 KiB); falha → `nil` e o cartão cai na reserva.

## Foco de revisão

- Mensagem que é só bloco de código ou tabela: o resumo não pode ficar vazio.
- Pergunta no meio da mensagem e não no fim: não vira destaque (só a última frase conta).
- Transcript com subagente (`isSidechain: true`) depois da última fala do agente principal: ignorar o subagente.
- Link `[texto](#local_…)` vira só `texto`; crases e `**` somem do resumo.
- Mensagem de uma frase só, que é a pergunta: o resumo não repete a pergunta.

## Decisões assumidas

- *assumida, a confirmar:* resumo = 2 primeiras frases úteis, até 240 caracteres. Frase útil = não vazia e que não termina em `:` (introdução de lista/tabela/código), salvo se não houver outra.
- *assumida, a confirmar:* pergunta = a última frase da mensagem, quando termina em `?`.
- *assumida, a confirmar:* "Ver tudo" mostra o texto legível com markdown inline renderizado pelo SwiftUI (negrito, itálico, código, links); tabelas viram linhas `a · b`; cercas de código perdem as crases e mantêm o conteúdo; `#` de título some.
- *assumida, a confirmar:* no Claude, a mensagem vem do transcript lido quando o `idle_prompt` chega (no Coordenador) e fica em `evento.ultimaMensagem`; o cartão segue puro e vale igual para o Codex.

## Tarefa 1: resumo do turno (núcleo, puro)

**Risco:** não
**Depende de:** nenhuma
**Arquivos:** Criar `Sources/InariNucleo/ResumoDoTurno.swift`; Teste `Tests/InariNucleoTests/ResumoDoTurnoTests.swift`
**Produz:** `public struct ResumoDoTurno: Sendable, Equatable { resumo: String; pergunta: String?; legivel: String }` e `public func resumirTurno(_ markdown: String) -> ResumoDoTurno`

- [ ] Testes: tabela + link + crase → resumo limpo de 2 frases; termina em pergunta → `pergunta` e resumo sem repetir; pergunta no meio → `nil`; "Primeira linha da saída:" + código → resumo não vazio; `legivel` com tabela `a · b` e sem cercas; texto longo → ≤ 240 e `…`.
- [ ] Ver falhar, implementar, ver passar, commit `feat: resumo do turno sem markdown (INA-F52)`.

## Tarefa 2: última fala do transcript

**Risco:** não
**Depende de:** Tarefa 1 (mesmo arquivo)
**Arquivos:** Mudar `Sources/InariNucleo/ResumoDoTurno.swift`, `Sources/InariNucleo/Coordenador.swift` (`marcarParada`); Testes `ResumoDoTurnoTests.swift`, `CoordenadorTests.swift`
**Produz:** `public func ultimaMensagemDoTranscript(_ caminho: String?) -> String?`

- [ ] Testes: jsonl com fala de texto, depois só `tool_use`, depois subagente → devolve a fala do principal; caminho `nil`/inexistente → `nil`; `idle_prompt` com `transcricao` → pendência com `ultimaMensagem`.
- [ ] Commit `feat: lê a última fala do Claude do transcript (INA-F52)`.

## Tarefa 3: cartão e tela

**Risco:** não
**Depende de:** Tarefas 1 e 2
**Arquivos:** Mudar `Sources/InariNucleo/ModeloDeCartao.swift` (`destaque: String?`; `.sessaoParada` usa `resumirTurno`), `Sources/Inari/Telas/CartaoView.swift`, `docs/contratos.md`; Teste `Tests/InariNucleoTests/ModeloDeCartaoTests.swift`

- [ ] Testes: parada com pergunta → `corpo` = resumo, `destaque` = pergunta, `corpoCompleto` = legível; sem mensagem → "A sessão terminou o turno.", sem destaque.
- [ ] Tela: destaque em laranja semibold abaixo do resumo; compacto mostra o destaque quando há; "Ver tudo" com markdown inline.
- [ ] Commit `feat: cartão Esperando você com resumo e pergunta em destaque (INA-F52)`.

## Ondas

Onda 1: Tarefa 1 · Onda 2: Tarefa 2 · Onda 3: Tarefa 3 (arquivos encadeados; a dona executa em sequência).
