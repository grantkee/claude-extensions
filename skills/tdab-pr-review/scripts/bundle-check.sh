#!/bin/bash
# usage: bundle-check.sh <worktree> [bam tdab stm watcher]
# Does every Convex file that runs outside Node bundle with the settings the Convex CLI uses?
# Unit tests don't check this. One file that reaches a Node-only import makes Convex refuse the whole deploy.
# Local only: it never calls Convex. Exit: 0 all bundle, 1 a service doesn't, 2 a service could not be checked.
[ $# -ge 1 ] || { sed -n 2,5p "$0"; exit 2; }
WT=$(cd "$1" 2>/dev/null && pwd) || { echo "no such worktree: $1"; exit 2; }; shift
SVCS=("$@"); [ ${#SVCS[@]} -eq 0 ] && SVCS=(bam tdab stm watcher)
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
check() {
  local s=$1 d f ESB= files=()
  cd "$WT/services/$s" 2>/dev/null && [ -d convex ] || { echo "$s: NOT CHECKED, no convex folder"; return 2; }
  for d in "$WT/services/$s" "$WT"; do [ -x "$d/node_modules/.bin/esbuild" ] && { ESB=$d/node_modules/.bin/esbuild; break; }; done
  [ -n "$ESB" ] || { echo "$s: NOT CHECKED, no esbuild (install dependencies in the worktree)"; return 2; }
  [ -d convex/_generated ] || { echo "$s: NOT CHECKED, no convex/_generated (run codegen or copy it)"; return 2; }
  while IFS= read -r f; do head -c 4000 "$f" | grep -qE "^[\"']use node[\"']" || files+=("$f"); done \
    < <(find convex -name '*.ts' ! -path 'convex/_generated/*' ! -name '*.*.ts')
  [ ${#files[@]} -gt 0 ] || { echo "$s: NOT CHECKED, no files found"; return 2; }
  if "$ESB" "${files[@]}" --bundle --platform=browser --format=esm --target=esnext --splitting --conditions=convex,module \
      --outdir="$TMP/$s" --log-level=error --log-limit=0 > "$TMP/$s.log" 2>&1; then
    echo "$s: ok, ${#files[@]} files at $(git rev-parse --short=8 HEAD)"
  else
    echo "$s: DOES NOT BUNDLE at $(git rev-parse --short=8 HEAD)"
    grep -h -A2 ERROR "$TMP/$s.log" | grep -v '^--$' | head -24 | sed 's/^/  /'; return 1
  fi
}
for s in "${SVCS[@]}"; do ( check "$s" > "$TMP/$s.out"; echo $? > "$TMP/$s.rc" ) & done; wait
rc=0
for s in "${SVCS[@]}"; do cat "$TMP/$s.out"; r=$(cat "$TMP/$s.rc"); [ "$r" = 1 ] && rc=1; [ "$r" = 0 ] || [ $rc = 1 ] || rc=2; done
exit $rc
