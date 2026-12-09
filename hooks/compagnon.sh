#!/bin/bash
# Tient le Compagnon au courant : qui travaille, qui attend une réponse.
dir="$HOME/.claude/compagnon"; att="$HOME/.claude/compagnon-attention"; mkdir -p "$dir" "$att"
input=$(cat)
# Les questions posées directement à Pom ne comptent pas comme du travail de Claude Code.
case "$input" in *'/.claude/compagnon-chat"'*) exit 0 ;; esac
id=$(printf '%s' "$input" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([A-Za-z0-9_-]*\)".*/\1/p' | head -1)
tool=$(printf '%s' "$input" | sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([A-Za-z0-9_]*\)".*/\1/p' | head -1)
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
