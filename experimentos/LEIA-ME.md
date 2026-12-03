# Experimentos (Tarefa 0)

Sonda usada em 03/12/2026 para medir, no app desktop do Claude, se os hooks seguram permissão (E1), respondem `AskUserQuestion` (E2) e avisam sessão ociosa (E3). Resultados na tabela "Experimentos: resultados" do plano `docs/planos/2026-12-03-inari-v1.md`.

- `sonda-hook.sh`: grava cada evento em `registro.jsonl` (fora do git) e responde `allow` / a primeira opção.
- `.claude/settings.json`: registra a sonda quando uma sessão abre **nesta** pasta.

Na medição, o app só abria sessões novas na raiz do projeto; a sonda foi registrada por alguns minutos em `.claude/settings.local.json` da raiz, ignorando a sessão que coordenava, e removida logo depois. Não deixe a sonda registrada: ela aprova permissões sozinha.
