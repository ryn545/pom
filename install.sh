#!/bin/bash
# Installe Pom, le petit compagnon de Claude, sur Mac ou Windows (dans Git Bash).
#   curl -fsSL https://raw.githubusercontent.com/ryn545/pom/main/install.sh | bash
set -euo pipefail

REPO="ryn545/pom"
APP="$HOME/Applications/CompClaude.app"
OLD_APP="$HOME/Applications/Compagnon.app"   # ancien nom de l'app
HOOK="$HOME/.claude/hooks/compagnon.sh"

say() { printf '\033[1m%s\033[0m\n' "$*"; }

# Version publiée (empreinte du dernier commit) : Pom la compare chaque jour à GitHub pour proposer les mises à jour.
latest="$(curl -fsSL -H "Accept: application/vnd.github.sha" "https://api.github.com/repos/$REPO/commits/main" 2>/dev/null || true)"
remember_version() { [ ${#latest} -eq 40 ] && mkdir -p "$HOME/.claude" && printf '%s\n' "$latest" > "$HOME/.claude/compagnon-version" || true; }

# Sources : le dossier local si on lance le script depuis le dépôt, sinon GitHub.
here="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ -n "$here" ] && [ -f "$here/src/main.swift" ]; then
  SRC="$here"
else
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  say "Téléchargement de Pom…"
  curl -fsSL "https://github.com/$REPO/archive/refs/heads/main.tar.gz" | tar -xz -C "$tmp"
  SRC="$(ls -d "$tmp"/*/ | head -1)"
fi

# Sur Windows (Git Bash), on passe la main à l'installateur PowerShell.
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$(cygpath -w "$SRC/windows/install.ps1")" && remember_version
    exit $? ;;
  Darwin) ;;
  *) echo "Pom fonctionne sur macOS et Windows."; exit 1 ;;
esac

# Le compilateur Swift vient des outils de ligne de commande d'Apple.
if ! xcrun --find swiftc >/dev/null 2>&1; then
  say "Il faut d'abord les outils de ligne de commande d'Apple."
  xcode-select --install 2>/dev/null || true
  echo "Une fenêtre d'installation vient de s'ouvrir. Une fois terminé, relance cette commande."
  exit 1
fi

say "Construction de l'app (environ une minute)…"
build="$(mktemp -d)/CompClaude.app"
mkdir -p "$build/Contents/MacOS"
cp "$SRC/src/Info.plist" "$build/Contents/Info.plist"
mkdir -p "$build/Contents/Resources"
cp -R "$SRC/src/serie" "$build/Contents/Resources/serie"
(cd "$SRC/src" && xcrun swiftc -O -swift-version 5 \
  main.swift Timers.swift Selection.swift Characters.swift PixelSprites.swift ChibiCharacters.swift Gallery.swift HandPixel.swift HandSpritesData.swift SerieCharacters.swift AppHistory.swift Artifacts.swift Agenda.swift Voice.swift WakeSpotter.swift WakeCalibration.swift ClaudeBand.swift \
  -o "$build/Contents/MacOS/CompClaude" 2>"$build.log") || { cat "$build.log"; echo "La construction a échoué."; exit 1; }
# Icône : Pom, dessiné par l'app elle-même.
"$build/Contents/MacOS/CompClaude" --export-icon "$build.iconset" 2>/dev/null \
  && iconutil -c icns "$build.iconset" -o "$build/Contents/Resources/AppIcon.icns" 2>/dev/null || true
codesign -s - --force -r='designated => identifier "local.compagnon"' "$build" >/dev/null 2>&1

pkill -x Compagnon 2>/dev/null || true
pkill -x CompClaude 2>/dev/null || true
mkdir -p "$HOME/Applications"
rm -rf "$APP" "$OLD_APP"
ditto "$build" "$APP"

say "Branchement à Claude Code…"
mkdir -p "$HOME/.claude/hooks" "$HOME/.claude/compagnon-chat"
cp "$SRC/hooks/compagnon.sh" "$HOOK"
chmod +x "$HOOK"

# Ajoute les hooks à ~/.claude/settings.json sans toucher au reste (copie de sécurité faite avant).
settings="$HOME/.claude/settings.json"
[ -f "$settings" ] && cp "$settings" "$settings.avant-pom"
/usr/bin/python3 - "$settings" "$HOOK" <<'PY'
import json, os, sys
path, hook = sys.argv[1], sys.argv[2]
data = {}
if os.path.exists(path):
    with open(path) as f:
        text = f.read().strip()
    data = json.loads(text) if text else {}
hooks = data.setdefault("hooks", {})
wanted = [
    ("UserPromptSubmit", None, "working"),
    ("PreToolUse", None, "pre"),
    ("PostToolUse", None, "working"),
    ("Stop", None, "idle"),
    ("Notification", "permission_prompt|elicitation_dialog", "attention"),
]
for event, matcher, mode in wanted:
    entries = hooks.setdefault(event, [])
    # Retire une ancienne entrée de Pom avant de remettre la bonne.
    entries[:] = [e for e in entries if "compagnon.sh" not in json.dumps(e)]
    entry = {"hooks": [{"type": "command", "command": f"{hook} {mode}"}]}
    if matcher:
        entry = {"matcher": matcher, **entry}
    entries.append(entry)
with open(path, "w") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write("\n")
PY

remember_version
open "$APP"
say "Pom est installé 🎉"
cat <<'TXT'
Il apparaît en bas à droite de l'écran.
  Ctrl+I  parler à Pom (Chat)        Ctrl+U  demander à Claude Code
  Ctrl+Option+I  Pom regarde ton écran   Ctrl+M  masquer / afficher
Redémarre tes sessions Claude Code pour qu'il suive leur travail.
TXT
