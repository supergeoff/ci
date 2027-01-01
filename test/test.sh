#!/usr/bin/env bash
# Prouve que scan.sh refuse chaque faute qu'il doit voir, et accepte un repo sain.
# Les fausses fautes sont écrites en morceaux, pour que ce fichier passe lui-même le contrôle.
set -euo pipefail
export CI_DIR BASE="" SECRETS_EXCLUDE="" PYTHON_EXCLUDE="" JS_EXCLUDE="" GITHUB_STEP_SUMMARY=/dev/null
CI_DIR=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

key="AKIA""Z7Q2M5XK4R3TWN6P"
secret="wJalrXUtnFEMI/K7MDENG/""bPxRfiCYq8Zt3LmVa9"
pinned=3d3c42e5aac5ba805825da76410c181273ba90b1

repo() { # repo <nom> : crée un repo sain et s'y place
  git init -q -b main "$work/$1"
  cd "$work/$1"
  echo "print('bonjour')" > ok.py
  echo "console.log('bonjour');" > ok.js
  mkdir -p .github/workflows
  workflow "actions/checkout@$pinned"
  commit
}
workflow() {
  printf 'name: t\non: push\npermissions: {}\njobs:\n  t:\n    runs-on: ubuntu-24.04\n    steps:\n      - uses: %s\n        with:\n          persist-credentials: false\n' "$1" > .github/workflows/t.yml
}
commit() { git add -A && git commit -qm test; }
expect() { # expect <0|1> <nom>
  local rc=0
  "$CI_DIR/scan.sh" > "$work/out" 2>&1 || rc=$?
  if [ "$rc" != "$1" ]; then
    cat "$work/out"
    echo "ÉCHEC : $2, code $rc au lieu de $1"
    exit 1
  fi
  echo "ok : $2"
}
aws() { printf 'aws_access_key_id = %s\naws_secret_access_key = %s\n' "$key" "$secret"; }

repo sain; expect 0 "un repo sain passe"
repo vide; git rm -rq .; echo texte > lisez.md; commit; expect 0 "un repo sans code passe"

repo secret; aws > conf.ini; commit
expect 1 "un secret est refusé"
if grep -qF "$secret" "$work/out"; then echo "ÉCHEC : le secret est affiché"; exit 1; fi
SECRETS_EXCLUDE=$'autre.ini\nconf.ini' expect 0 "un chemin exclu passe"

repo retire; base=$(git rev-parse HEAD); aws > conf.ini; commit; git rm -q conf.ini; commit
BASE=$base expect 1 "un secret retiré dans un commit suivant est refusé"
BASE=$(git rev-parse HEAD) expect 0 "un secret antérieur à la PR ne la bloque pas"
BASE=inconnu expect 1 "une base introuvable est refusée"

repo action; workflow actions/checkout@v4; commit; expect 1 "une action non épinglée est refusée"
workflow supergeoff/ci@v1; commit; expect 0 "l'action commune est acceptée par son tag"

repo python; printf 'import subprocess\nsubprocess.run(input(), shell=True)\n' > "avec espace.py"; commit; expect 1 "shell=True est refusé"
PYTHON_EXCLUDE="avec espace.py" expect 0 "un chemin Python exclu passe"
repo js; echo 'const a = 1; if (a === NaN) { console.log(a); }' > faux.ts; commit; expect 1 "une erreur JS est refusée"
JS_EXCLUDE="faux.ts" expect 0 "un chemin JS exclu passe"
git rm -q --cached ok.js faux.ts; rm ok.js faux.ts; echo 'var a=1;' > seul.min.js; commit; expect 0 "un repo dont le seul JS est minifié passe"
