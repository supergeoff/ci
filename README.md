# ci

Contrôle de sécurité commun à tous mes repos. Il tourne sur chaque pull request vers `main`, dans un seul job nommé `securite`, sans secret et en lecture seule.

## Ce qui est contrôlé

| Outil | Quand | Ce qui bloque |
|---|---|---|
| [Kingfisher](https://github.com/mongodb/kingfisher) | toujours | Un secret dans les fichiers ou dans les commits de la PR. |
| [zizmor](https://github.com/zizmorcore/zizmor) | workflows, actions ou Dependabot | Une alerte haute, dont toute action non épinglée par commit. |
| [ruff](https://github.com/astral-sh/ruff) | fichiers Python | Erreurs de syntaxe, noms inconnus, `exec`, `eval`, pickle, TLS sans vérification, YAML non sûr, `shell=True`, SQL assemblé à la main, Jinja sans échappement. |
| [oxlint](https://github.com/oxc-project/oxc) | fichiers JS ou TS | La catégorie `correctness`. |
| [blood-scanner](https://github.com/hashgraph-online/blood-scanner) | paquets Blood | Une alerte haute ou critique, ou une analyse incomplète. |

Les langages sont détectés d'après les fichiers suivis par Git. Un secret trouvé n'est jamais affiché ni essayé auprès d'un service.

## Ajouter un repo

Crée `.github/workflows/securite.yml` :

```yaml
name: securite

on:
  pull_request:
    branches: [main]

permissions:
  contents: read

jobs:
  securite:
    runs-on: ubuntu-24.04
    timeout-minutes: 5
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          fetch-depth: 0
          persist-credentials: false
      - uses: supergeoff/ci@v1
```

Après la fusion, ajoute une règle GitHub sur `main` : pull request obligatoire, contrôle `securite` obligatoire, push forcé et suppression interdits, aucune exception.

Quand un workflow ouvre lui-même une PR avec le jeton d'Actions, GitHub attend qu'une personne clique sur « Approve workflows to run » dans la PR. Lancer le contrôle par `workflow_dispatch` ne remplace pas ce clic : ce résultat ne compte pas pour la règle.

## Accepter une alerte

Une exception porte toujours une raison et vise le plus petit endroit possible.

| Outil | Comment |
|---|---|
| Kingfisher | Empreinte dans `.github/kingfisher-baseline.yml`, ou entrée `secrets-exclude` pour un fichier de vecteurs de test. |
| zizmor | `# zizmor: ignore[règle]` sur la ligne. |
| ruff | `# noqa: RÈGLE` sur la ligne, ou entrée `python-exclude` pour du code tiers. |
| oxlint | `// oxlint-disable-next-line règle`, ou entrée `js-exclude` pour du code tiers. |
| blood-scanner | Entrée dans `.github/blood-accepted.toml`, avec propriétaire et date de fin. |

Un vrai secret se révoque d'abord. La branche se réécrit ensuite sans lui, car le retirer dans un nouveau commit ne suffit pas.

## Mettre à jour

Les versions sont figées avec leur empreinte dans `requirements.txt`, `package-lock.json` et `action.yml`. Dependabot propose les nouvelles versions après sept jours.

Le tag `v1` est ce que tous les repos utilisent. Il avance à la main, une fois la PR fusionnée et le nouveau commit essayé dans un repo.

## Limite

Ce contrôle protège des erreurs. Il n'arrête pas une personne ou un agent qui le modifierait dans sa propre PR : une PR qui touche à ces fichiers se relit.
