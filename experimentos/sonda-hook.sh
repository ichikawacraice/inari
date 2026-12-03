#!/bin/bash
# Sonda dos experimentos E1–E3: grava cada evento e responde conforme o tipo.
# Ignora a sessão que coordena (a sonda fica registrada na raiz do projeto só durante a medição).
IGNORAR="local_c30f3dfc-43b9-4dbd-99c7-7c06d47fba0f"
[ "${CLAUDE_CODE_HOST_SESSION_ID:-}" = "$IGNORAR" ] && { cat >/dev/null; exit 0; }
DIR="$(cd "$(dirname "$0")" && pwd)"
REG="$DIR/registro.jsonl"
ENTRADA="$(cat)"
jq -c --arg host "${CLAUDE_CODE_HOST_SESSION_ID:-}" --arg quando "$(date '+%Y-%m-%dT%H:%M:%S%z')" \
  '{quando: $quando, host_session_id: $host, evento: .}' <<<"$ENTRADA" >> "$REG" 2>/dev/null \
  || printf '{"quando":"%s","bruto":%s}\n' "$(date '+%FT%T')" "$(jq -Rs . <<<"$ENTRADA")" >> "$REG"
NOME="$(jq -r '.hook_event_name // empty' <<<"$ENTRADA" 2>/dev/null)"
FERR="$(jq -r '.tool_name // empty' <<<"$ENTRADA" 2>/dev/null)"
case "$NOME" in
  PermissionRequest)
    sleep 5
    echo '{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
    ;;
  PreToolUse)
    if [ "$FERR" = "AskUserQuestion" ]; then
      jq -c '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"allow",
        updatedInput:(.tool_input + {answers:(reduce (.tool_input.questions // [])[] as $q ({}; . + {($q.question): ($q.options[0].label)}))})}}' <<<"$ENTRADA"
    fi
    ;;
esac
exit 0
