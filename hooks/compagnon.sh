#!/bin/bash
# Tient le Compagnon au courant : qui travaille, qui attend une réponse.
dir="$HOME/.claude/compagnon"; att="$HOME/.claude/compagnon-attention"; mkdir -p "$dir" "$att"
input=$(cat)
# Les questions posées directement à Pom ne comptent pas comme du travail de Claude Code.
case "$input" in *'/.claude/compagnon-chat"'*) exit 0 ;; esac
# Le premier champ trouvé est celui de l'évènement : les suivants peuvent venir d'un outil
# qui parle d'une autre session, et feraient croire qu'elle travaille.
first() { printf '%s' "$input" | grep -o "\"$1\"[[:space:]]*:[[:space:]]*\"[A-Za-z0-9_-]*\"" | head -1 | sed 's/.*"\([A-Za-z0-9_-]*\)"$/\1/'; }
id=$(first session_id)
tool=$(first tool_name)
[ -z "$id" ] && id="inconnu"
mode="$1"
# Une question posée à l'utilisateur : il doit intervenir.
[ "$mode" = pre ] && { mode=working; case "$tool" in AskUserQuestion|ExitPlanMode) mode=attention ;; esac; }
case "$mode" in
  working) touch "$dir/$id"; rm -f "$att/$id" ;;
  attention) touch "$dir/$id" "$att/$id" ;;
  idle) rm -f "$dir/$id" "$att/$id" ;;
esac
# Carte de Pom : la dernière demande et la fin de la réponse.
card="$HOME/.claude/compagnon-card"; mkdir -p "$card"
case "$input" in
  *'"hook_event_name":"UserPromptSubmit"'*|*'"hook_event_name": "UserPromptSubmit"'*) printf '%s' "$input" > "$card/prompt.json" ;;
  *'"hook_event_name":"Stop"'*|*'"hook_event_name": "Stop"'*) printf '%s' "$input" > "$card/stop.json" ;;
esac
exit 0
