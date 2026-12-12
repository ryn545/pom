#!/bin/bash
# Désinstalle Pom : l'app, son hook et ses entrées dans ~/.claude/settings.json.
#   curl -fsSL https://raw.githubusercontent.com/ryn545/pom/main/uninstall.sh | bash
set -euo pipefail
pkill -x Compagnon 2>/dev/null || true
pkill -x CompClaude 2>/dev/null || true
rm -rf "$HOME/Applications/CompClaude.app" "$HOME/Applications/Compagnon.app" "$HOME/.claude/hooks/compagnon.sh" \
       "$HOME/.claude/compagnon" "$HOME/.claude/compagnon-attention" "$HOME/.claude/compagnon-card"
settings="$HOME/.claude/settings.json"
if [ -f "$settings" ]; then
  /usr/bin/python3 - "$settings" <<'PY'
import json, sys
path = sys.argv[1]
with open(path) as f:
    data = json.load(f)
hooks = data.get("hooks", {})
for event in list(hooks):
    hooks[event] = [e for e in hooks[event] if "compagnon.sh" not in json.dumps(e)]
    if not hooks[event]:
        del hooks[event]
with open(path, "w") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write("\n")
PY
fi
echo "Pom est désinstallé. Ses conversations restent dans ~/.claude/compagnon-chat (supprime ce dossier si tu veux)."
