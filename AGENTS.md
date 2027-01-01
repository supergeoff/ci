# ci : interdits propres au dépôt

Les règles communes à tous les dépôts sont dans `INSTRUCTIONS.md` du dépôt agents. Ce fichier ne garde que ce que la lecture du dépôt ne montre pas.

- Ne renomme pas le job `securite` : la règle GitHub de chaque dépôt l'exige sous ce nom, et toutes les PR seraient bloquées.
- Ne déplace pas le tag `v1` avant d'avoir essayé le nouveau commit dans un dépôt : tous les autres le suivent aussitôt.
- N'ajoute aucun test des dépôts ici : ce contrôle ne porte que sur la sécurité.
