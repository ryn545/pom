# Pom — un petit compagnon pour Claude sur Mac et Windows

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

Sélectionne du texte n'importe où : une petite bulle de Pom apparaît au-dessus, au milieu de la sélection, pour le **corriger**, le **reformuler** ou l'**expliquer**. Pour ça, autorise Compagnon dans Réglages Système › Confidentialité et sécurité › Accessibilité.

Le bouton horloge de sa bulle ouvre l'historique de vos conversations. Pour que Pom voie l'écran, autorise Compagnon dans Réglages Système › Confidentialité et sécurité › Enregistrement de l'écran.

## Mises à jour

Pom regarde chaque jour s'il existe une nouvelle version sur GitHub. Si oui, sa bulle affiche « Une mise à jour de Pom est prête » et reste là jusqu'à ce que tu choisisses : un clic l'installe (Pom se reconstruit et se relance, tes réglages sont gardés), la petite croix la refuse, et Pom ne la proposera plus. Il ne reparlera que de la version suivante. Si tu as installé Pom avant cette fonction, relance une dernière fois la commande d'installation.

## Windows

La même commande marche sur Windows : lancez-la dans **Git Bash** (installé avec [Git for Windows](https://git-scm.com/download/win), que Claude Code utilise déjà). Il faut aussi le [SDK .NET 8](https://dotnet.microsoft.com/download/dotnet/8.0) pour construire Pom.

```bash
curl -fsSL https://raw.githubusercontent.com/ryn545/pom/main/install.sh | bash
```

Raccourcis : `Ctrl+Alt+I` parler à Pom, `Ctrl+Alt+U` écrire à Claude Code, `Ctrl+Alt+M` afficher/masquer. L'icône près de l'horloge permet aussi de le cacher ou de le quitter. Pas encore sur Windows : les autres personnages, la retouche de texte sélectionné, la dictée et le regard sur l'écran. Le code est dans `windows/` (C# / WPF).

## Désinstaller

```bash
curl -fsSL https://raw.githubusercontent.com/ryn545/pom/main/uninstall.sh | bash
```

## Licence

MIT
