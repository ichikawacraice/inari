# Inari

App de menu do macOS (Swift 6, SwiftPM, macOS 15+) que mostra os avisos e pedidos de permissão do Claude Code numa janela flutuante.
Um hook (`inari-hook`) conversa com o app por um socket local; o operador aprova ou nega num cartão (permissão, pergunta, sessão parada, turno que falhou).

Contratos e formato do socket: `docs/contratos.md`. Plano: `docs/planos/2026-12-03-inari-v1.md`.

## Instalar

1. `scripts/montar-app.sh` gera `build/Inari.app` (assinado ad hoc).
2. Copie para `/Applications` e abra.
3. Clique no ícone da barra de menu, na engrenagem do painel e em **Instalar hooks**. A tela lista os eventos antes de gravar em `~/.claude/settings.json` e mostra o caminho do backup depois.
4. Abra sessões novas do Claude Code: hooks são lidos na abertura da sessão.

O botão fica desabilitado fora de um `.app` (por exemplo, com `swift run`), porque o caminho gravado no hook é o do `inari-hook` dentro do `.app` em execução. Se mover o app, instale de novo.

## Desinstalar

1. Nos ajustes, **Remover hooks** (só tira o que é do Inari e faz backup antes).
2. Se estava ligado, desligue "Abrir no login".
3. Saia do Inari e apague `/Applications/Inari.app` e, se quiser, `~/Library/Application Support/Inari/`.

Os backups `~/.claude/settings.json.bak-inari-*` ficam; apague quando quiser.

## Limites conhecidos

- A parte visual (ícone e contador na barra, painel, cartões, balão, raposinha) ainda não foi conferida por captura de tela; a prova real com o Claude Code está pendente.
- Se o Inari estiver fechado, travado ou o hook desistir (300 ms sem confirmação, 120 s de espera), o Claude Code mostra o aviso nativo dele. Nada fica preso.
- Os cartões ficam só na memória: ao reiniciar o app, somem.
- O app desktop do Claude encerra processos ociosos; por isso `SessionEnd` com `reason: "other"` não limpa a sessão parada.
- O link "Abrir no Claude" só leva à sessão certa no app desktop (`local_...`); fora dele, só abre o app.
- A aba "Contas" ainda é um espaço reservado.
- Assinatura ad hoc: em outro Mac o Gatekeeper pede confirmação.
- Backups no mesmo segundo falham; a gravação do `settings.json` pelo Claude Code ao mesmo tempo que o Inari pode perder uma das duas.

## Desenvolver

- `swift build`, `swift test` (suíte inteira).
- Gate: `swift test` + `swift build` + `scripts/montar-app.sh`.
