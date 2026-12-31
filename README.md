# Pom — un petit compagnon pour Claude sur Mac et Windows

Pom est un petit personnage qui vit sur ton écran, par défaut en bas à droite, mais tu peux le glisser où tu veux.

Ce qu'il sait faire :

- **Suivre Claude Code** : il tape sur son ordinateur quand Claude travaille, lève la main quand Claude attend ta réponse, et te prévient quand c'est fini.
- **Montrer la dernière réponse** dans une bulle, sans ouvrir Claude.
- **Discuter avec toi** ou **envoyer une demande à Claude Code**, en tapant ou à la voix.
- **Répondre à « Hey Pom »** : dis « Hey Pom » suivi de ta question, il t'écoute et te répond. Un court calibrage lui apprend ta voix.
- **Lire ses réponses à voix haute** avec une voix ElevenLabs : active-le dans son menu et colle ta clé. Le texte lu est envoyé à ElevenLabs et consomme tes crédits.
- **Regarder ton écran** pour répondre à une question sur ce que tu vois.
- **Retoucher le texte sélectionné**, partout sur le Mac : le corriger, le reformuler ou l'expliquer.
- **Lancer un minuteur, un chrono ou un pomodoro** : « lance un minuteur de 10 min », « un pomodoro de 50 min avec 10 min de pause ».
- **Garder l'historique** de vos conversations.
- **Gérer ton calendrier** : Pom lit ton agenda, propose d'ajouter tes devoirs, DS et rendez-vous, et peut y recopier une semaine type chaque semaine en sautant les vacances. Il ne change rien sans ton accord : une carte te montre les événements avant que tu valides.
- **Retrouver tes artefacts Claude** : la liste de tes artefacts et de ceux partagés avec toi, à ouvrir sur claude.ai ou à faire lire et résumer par Pom.
- **Se souvenir de toi** d'une conversation à l'autre : ton prénom, tes goûts, tes projets. Tu peux lire, corriger ou effacer sa mémoire.
- **Changer de tête** : plusieurs personnages, styles et couleurs.

## Installer

```bash
curl -fsSL https://raw.githubusercontent.com/ryn545/pom/main/install.sh | bash
```

Il faut macOS 13 ou plus, l'app Claude pour Mac (avec l'onglet Code) et les outils de ligne de commande d'Apple. S'ils manquent, le script ouvre leur installation : relance ensuite la commande.

Le script construit l'app dans `~/Applications/CompClaude.app`, installe un hook dans `~/.claude/hooks/compagnon.sh` et l'ajoute à `~/.claude/settings.json` (une copie de l'ancien fichier est gardée dans `settings.json.avant-pom`).

## Raccourcis

| Raccourci | Effet |
|---|---|
| Ctrl + I | parler à Pom (Chat) |
| Ctrl + U | envoyer une demande à Claude Code |
| Ctrl + Option + I | Pom regarde ton écran pour répondre |
| Ctrl + Option + M | activer / désactiver le micro (« Hey Pom ») |
| Ctrl + Y | masquer / réafficher la discussion en cours |
| Ctrl + N | nouvelle conversation, en Chat ou en Code selon là où tu parles |
| Ctrl + M | masquer / afficher Pom |
| Ctrl + E | remettre Pom à sa place d'origine |

Sélectionne du texte n'importe où : une petite bulle de Pom apparaît au-dessus, au milieu de la sélection, pour le **corriger**, le **reformuler** ou l'**expliquer**. Pour ça, autorise CompClaude dans Réglages Système › Confidentialité et sécurité › Accessibilité.

Le bouton horloge de sa bulle ouvre l'historique de vos conversations. Pour que Pom voie l'écran, autorise CompClaude dans Réglages Système › Confidentialité et sécurité › Enregistrement de l'écran.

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
