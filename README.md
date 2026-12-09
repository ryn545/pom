# Pom — un petit compagnon pour Claude sur Mac

Pom vit en bas à droite de ton écran. Il suit le travail de Claude Code (il tape sur son Mac quand Claude travaille, lève la main quand Claude attend ta réponse), te montre la dernière réponse dans une carte, et tu peux lui parler directement.

## Installer

```bash
curl -fsSL https://raw.githubusercontent.com/ryn545/pom/main/install.sh | bash
```

Il faut macOS 13 ou plus, l'app Claude pour Mac (avec l'onglet Code) et les outils de ligne de commande d'Apple. S'ils manquent, le script ouvre leur installation : relance ensuite la commande.

Le script construit l'app dans `~/Applications/Compagnon.app`, installe un hook dans `~/.claude/hooks/compagnon.sh` et l'ajoute à `~/.claude/settings.json` (une copie de l'ancien fichier est gardée dans `settings.json.avant-pom`).

## Raccourcis

| Raccourci | Effet |
|---|---|
| Ctrl + I | parler à Pom (Chat) |
| Ctrl + U | envoyer une demande à Claude Code |
| Ctrl + Option + I | Pom regarde ton écran pour répondre |
| Ctrl + M | masquer / afficher Pom |

Le bouton horloge de sa bulle ouvre l'historique de vos conversations. Pour que Pom voie l'écran, autorise Compagnon dans Réglages Système › Confidentialité et sécurité › Enregistrement de l'écran.

## Désinstaller

```bash
curl -fsSL https://raw.githubusercontent.com/ryn545/pom/main/uninstall.sh | bash
```

## Licence

MIT
