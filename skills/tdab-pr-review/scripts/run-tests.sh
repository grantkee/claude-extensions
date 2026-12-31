#!/bin/bash
# usage: run-tests.sh <rundir> <worktree> <outdir> [bam tdab stm watcher admin] [-- vitest filters (one service)]
# All paths absolute. Baseline: run once with <outdir> = <rundir>/baseline on a worktree of origin/main.
# Suites run in parallel shards. <rundir>/slots limits every agent on the machine to 4 shards at a time.
# Failures are compared with the baseline, then rerun alone to separate load timeouts from real failures.
# Exit: 0 no new confirmed failure, 1 new confirmed failures, 2 a suite did not run (never read that as a pass).
[ $# -ge 3 ] || { sed -n 2,7p "$0"; exit 2; }
ROOT=$1; WT=$2; OUT=${3%/}; shift 3
for p in "$ROOT" "$WT" "$OUT"; do [ "${p:0:1}" = / ] || { echo "not an absolute path: $p"; exit 2; }; done
[ -d "$WT/services" ] || { echo "no services folder in $WT"; exit 2; }
SVCS=(); FILT=()
while [ $# -gt 0 ]; do if [ "$1" = -- ]; then shift; FILT=("$@"); break; fi; SVCS+=("$1"); shift; done
[ ${#SVCS[@]} -eq 0 ] && SVCS=(bam tdab stm watcher admin)
for s in "${SVCS[@]}"; do case $s in bam|tdab|stm|watcher|admin) ;; *) echo "unknown service: $s"; exit 2;; esac; done
if [ ${#FILT[@]} -gt 0 ]; then
  [ ${#SVCS[@]} -eq 1 ] || { echo "filters need exactly one service"; exit 2; }
  case ${SVCS[0]} in watcher|admin) echo "filters work for bam, tdab and stm only"; exit 2;; esac
fi
export TZ=UTC
mkdir -p "$OUT" "$ROOT/slots" "$ROOT/vcache" || exit 2
BASE=${ROOT%/}/baseline; rc=0

slot() { # run a command while holding one of 4 slots
  while :; do for i in 1 2 3 4; do exec 9>"$ROOT/slots/$i"; if flock -n 9; then "$@" 9>&-; r=$?; exec 9>&-; return $r; fi; exec 9>&-; done; sleep 0.5; done; }
shard() { # service index total
  local tag=$1-$2; cd "$WT/services/$1" || return 90
  npx --no-install vitest run --maxWorkers=4 --shard="$2/$3" --fsModuleCachePath="$ROOT/vcache/$(echo "$WT-$tag" | tr / _)" \
    --reporter=default --reporter=json --outputFile.json="$OUT/$tag.json" "${FILT[@]}" > "$OUT/$tag.log" 2>&1
  echo $? > "$OUT/$tag.exit"; }
node_suite() { cd "$WT/services/$1" || return 90; npm test > "$OUT/$1.log" 2>&1; echo $? > "$OUT/$1.exit"; }
failed() { # names of the failed tests in vitest JSON files
  jq -r '.testResults[]|select(.status=="failed")|(.name|split("/services/")|last) as $f|(.assertionResults|map(select(.status=="failed"))) as $a|if ($a|length)==0 then "\($f) :: SUITE FAILED TO LOAD" else $a[]|"\($f) :: \(.fullName)" end' "$@" | sort -u; }
shards() { if [ ${#FILT[@]} -gt 0 ]; then echo 1; else case $1 in bam) echo 4;; tdab) echo 2;; *) echo 1;; esac; fi; }
norun() { echo "$1: DID NOT RUN ($2), see $3"; tail -3 "$3" 2>/dev/null | sed 's/^/  /'; rc=2; }

for s in "${SVCS[@]}"; do
  rm -f "$OUT/$s".* "$OUT/$s"-[0-9].*
  n=$(shards "$s")
  case $s in
    watcher|admin) slot node_suite "$s" &;;
    *) for i in $(seq "$n"); do slot shard "$s" "$i" "$n" & done;;
  esac
done; wait

for s in "${SVCS[@]}"; do
  case $s in
    watcher|admin)
      code=$(cat "$OUT/$s.exit" 2>/dev/null)
      grep -E '^\s*✖ ' "$OUT/$s.log" 2>/dev/null | sed -E 's/ \([0-9.]+ms\)//; s/^\s+//' | grep -v 'failing tests:' | sort -u > "$OUT/$s.failed.txt"
      ran=$(sed -nE 's/^(ℹ|#) tests ([0-9]+).*/\2/p' "$OUT/$s.log" 2>/dev/null | tail -1)
      if [ "${ran:-0}" -eq 0 ] || { [ "$code" != 0 ] && [ ! -s "$OUT/$s.failed.txt" ]; }; then norun "$s" "exit ${code:-none}, ${ran:-0} tests" "$OUT/$s.log"; continue; fi
      echo "$s: $(grep -E '^(ℹ|#) (tests|pass|fail) ' "$OUT/$s.log" | tr '\n' ' ')exit $code"
      cp "$OUT/$s.failed.txt" "$OUT/$s.confirmed.txt";;
    *)
      ok=1; files=()
      for i in $(seq "$(shards "$s")"); do
        f="$OUT/$s-$i.json"
        if jq -e .numTotalTests "$f" > /dev/null 2>&1; then files+=("$f"); else norun "$s" "shard $i wrote no result" "$OUT/$s-$i.log"; ok=0; fi
      done
      [ $ok = 1 ] || continue
      total=$(jq -s 'map(.numTotalTests)|add' "${files[@]}")
      [ "$total" -gt 0 ] || { norun "$s" "0 tests" "$OUT/$s-1.log"; continue; }
      failed "${files[@]}" > "$OUT/$s.failed.txt"
      echo "$s: total $total passed $(jq -s 'map(.numPassedTests)|add' "${files[@]}") failed $(jq -s 'map(.numFailedTests)|add' "${files[@]}")"
      grep -lE 'Unhandled (Error|Rejection)' "$OUT/$s"-*.log | sed 's/^/  UNHANDLED ERRORS in /'
      if [ -s "$OUT/$s.failed.txt" ]; then
        mapfile -t again < <(sed -E "s/ :: .*//; s#^$s/##" "$OUT/$s.failed.txt" | sort -u)
        ( cd "$WT/services/$s" && slot npx --no-install vitest run --maxWorkers=2 --testTimeout=30000 --fsModuleCachePath="$ROOT/vcache/$(echo "$WT-$s-rerun" | tr / _)" \
            --reporter=default --reporter=json --outputFile.json="$OUT/$s.rerun.json" "${again[@]}" > "$OUT/$s.rerun.log" 2>&1 )
        if jq -e .numTotalTests "$OUT/$s.rerun.json" > /dev/null 2>&1; then
          failed "$OUT/$s.rerun.json" > "$OUT/$s.confirmed.txt"
          echo "  rerun alone: $(wc -l < "$OUT/$s.confirmed.txt") still fail, $(comm -23 "$OUT/$s.failed.txt" "$OUT/$s.confirmed.txt" | wc -l) passed (flaky under load)"
        else echo "  the rerun wrote no result, so every failure counts as confirmed"; cp "$OUT/$s.failed.txt" "$OUT/$s.confirmed.txt"; fi
      else : > "$OUT/$s.confirmed.txt"; fi;;
  esac
  [ "$OUT" = "$BASE" ] && { sed 's/^/  BASELINE FAILURE /' "$OUT/$s.confirmed.txt"; continue; }
  if [ -f "$BASE/$s.confirmed.txt" ]; then
    new=$(comm -13 "$BASE/$s.confirmed.txt" "$OUT/$s.confirmed.txt"); old=$(comm -12 "$BASE/$s.confirmed.txt" "$OUT/$s.confirmed.txt" | wc -l)
    [ "$old" -gt 0 ] && echo "  $old also fail on main"
    [ -n "$new" ] && { echo "$new" | sed 's/^/  CONFIRMED, NOT ON MAIN: /'; [ $rc = 0 ] && rc=1; }
  else
    echo "  NO BASELINE for $s: cannot say what is new"
    [ -s "$OUT/$s.confirmed.txt" ] && { sed 's/^/  CONFIRMED /' "$OUT/$s.confirmed.txt"; [ $rc = 0 ] && rc=1; }
  fi
done
exit $rc
