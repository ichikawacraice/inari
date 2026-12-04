# Os logins do Codex ficam em arquivo 0600 na pasta de dados do Inari

**Data:** 2026-12-04
**Status:** proposed

Decisão assumida no plano [`2026-12-04-inari-contas-do-codex.md`](../planos/2026-12-04-inari-contas-do-codex.md) (INA-F40), a confirmar pelo operador.

## Contexto

O Inari passa a guardar mais de uma conta do Codex para trocar entre elas. O Codex (`codex-cli` 0.167.0 e o app ChatGPT) guarda o login em `~/.codex/auth.json`, JSON em texto, permissão 0600, com `access_token` (vale 10 dias), `refresh_token` e `account_id`. Não existe página de contas do Codex que o Inari precise manter como reserva, ao contrário do Claude ([logins na pasta do switcher](2026-12-03-logins-na-pasta-do-switcher.md)). Os logins do Claude ficam cifrados porque o próprio app do Claude os cifra; os do Codex nunca são cifrados pelo Codex.

## Decisão

O Inari guarda cada login do Codex em `~/Library/Application Support/Inari/codex/contas/<account_id>/auth.json` (0600, pastas 0700, gravação temporário + `rename`), com os nomes em `codex/estado.json`. A troca copia o guardado para `~/.codex/auth.json` sob `flock` em `auth.json.lock`, depois de guardar o login que sai. O Inari só renova o token de conta **parada**; a conta em uso é do Codex, que tem o `refresh_token` na memória.

## Alternativas consideradas

### Keychain pelo `inari-cofre`
- **Prós:** o login parado não fica em texto no disco.
- **Contras:** o login em uso continua em texto em `~/.codex/auth.json` (é o Codex que o lê), então o ganho é só nas contas paradas. Cada leitura de cota e cada troca passaria pelo ajudante, que hoje só guarda uma chave de 16 bytes e confere o processo pai; seria um protocolo novo, com versão nova do ajudante e um aviso do chaveiro por item.
- **Por que não:** custo alto para proteger contra um atacante que já lê a pasta do usuário — o mesmo que lê o `~/.codex/auth.json` em uso.

### Ao lado do Codex, em `~/.codex/contas/`
- **Prós:** tudo do Codex num lugar.
- **Contras:** a pasta é do Codex; uma atualização dele pode limpar ou reaproveitar o nome; o app ChatGPT também escreve ali.
- **Por que não:** o Inari não deve depender da pasta de outro programa para dado que só ele usa.

### Não guardar: `codex login` a cada troca
- **Prós:** nenhum token novo em disco.
- **Contras:** cada troca exige o navegador; a cota de conta parada não pode ser lida.
- **Por que não:** contraria o pedido (trocar e ler a cota de todas as contas).

## Consequências

- **Melhora:** troca instantânea, sem fechar nada; cota de todas as contas pelo mesmo endpoint do `/status` do Codex; nenhum outro programa depende da pasta.
- **Piora:** passa a haver N logins em texto no disco em vez de um, com a mesma proteção que o Codex dá ao dele (0600, só o usuário).
- **Riscos:**
  - **Refresh token queimado.** Renovar o login em uso invalidaria o do Codex aberto. Mitigação: o Inari nunca renova a conta em uso; a renovação de conta parada só grava se a resposta trouxer `access_token` e `refresh_token`.
  - **Login perdido na troca.** Mitigação: o `auth.json` que sai é guardado antes de sobrescrever; `auth.json` ilegível recusa a troca.
  - **Modo chaveiro do Codex** (`cli_auth_credentials_store = "keyring"`): a troca recusa com mensagem.
  - Mudar para o Keychain depois é uma migração simples (só o Inari lê a pasta); vira ADR novo que substitui este.
