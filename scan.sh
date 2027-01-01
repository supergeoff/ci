#!/usr/bin/env bash
# Lance chaque contrôle qui concerne le repo courant, même si un autre a échoué. Sort en 1 s'il y a une alerte.
# Variables : CI_DIR (ce repo), BASE (commit de base de la PR, vide hors PR),
# SECRETS_EXCLUDE, PYTHON_EXCLUDE et JS_EXCLUDE (un motif par ligne).
set -uo pipefail

failed=0
check() { # check <nom> <commande...>
  local name=$1
  shift
  echo "::group::$name"
  if "$@"; then
    echo "::endgroup::"
    echo "- ✅ $name" >> "$GITHUB_STEP_SUMMARY"
  else
    echo "::endgroup::"
    echo "::error::$name a trouvé une alerte bloquante ou n'a pas pu finir. Le détail est dans son groupe."
    echo "- ❌ $name" >> "$GITHUB_STEP_SUMMARY"
    failed=1
  fi
}
tracked() { [ -n "$(git ls-files -- "$@" | head -c 1)" ]; }
options() { # options <option> <motifs> : remplit le tableau opts
  opts=()
  local line
  while IFS= read -r line; do
    [ -z "$line" ] || opts+=("$1" "$line")
  done <<< "$2"
}

# --no-validate : aucun secret trouvé n'est essayé auprès d'un service. --redact : aucun n'est affiché.
secrets=(kingfisher scan . --no-validate --redact --no-update-check)
[ ! -f .github/kingfisher-baseline.yml ] || secrets+=(--baseline-file .github/kingfisher-baseline.yml)
options --exclude "$SECRETS_EXCLUDE"
secrets+=("${opts[@]}")
check "Secrets dans les fichiers (Kingfisher)" "${secrets[@]}" --git-history none
if [ -n "$BASE" ]; then
  # Kingfisher sort en 0 quand la base est introuvable (clone incomplet, par exemple).
  check "Commit de base présent" git rev-parse --verify --quiet --end-of-options "$BASE^{commit}"
  check "Secrets dans les commits de la PR (Kingfisher)" "${secrets[@]}" --git-history full --since-commit "$BASE" --branch HEAD
fi

if tracked '.github/workflows/*.yml' '.github/workflows/*.yaml' '.github/dependabot.yml' '*action.yml' '*action.yaml'; then
  check "Workflows (zizmor)" zizmor --offline --no-progress --config "$CI_DIR/zizmor.yml" --min-severity high .
fi
if tracked '*.py'; then
  options --exclude "$PYTHON_EXCLUDE"
  check "Python (ruff)" ruff check --no-cache --isolated "${opts[@]}" --select E9,F63,F7,F82,S102,S301,S307,S501,S506,S602,S605,S608,S701 .
fi
if tracked '*.js' '*.mjs' '*.cjs' '*.jsx' '*.ts' '*.mts' '*.cts' '*.tsx'; then
  options --ignore-pattern "$JS_EXCLUDE"
  check "JavaScript et TypeScript (oxlint)" oxlint --no-error-on-unmatched-pattern --config "$CI_DIR/oxlint.json" "${opts[@]}" .
fi

exit "$failed"
