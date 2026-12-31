#!/bin/bash
# usage: fetch-prs.sh <checkout> <outdir> --open | <pr>...
# Read-only on GitHub. Saves each PR's body, comments, reviews, checks, files and review threads,
# fetches its head to refs/remotes/pr/<n>, and records heads in <outdir>/heads.tsv.
# Run it again before writing anything: it lists every head that moved since the last run.
set -uo pipefail
[ $# -ge 3 ] || { sed -n 2,5p "$0"; exit 2; }
REPO_DIR=$1; OUT=$2; shift 2
SLUG=telcoin/tdab-platform
git -C "$REPO_DIR" remote get-url origin | grep -qE "[:/]$SLUG(\.git)?$" || { echo "$REPO_DIR is not a checkout of $SLUG"; exit 2; }
if [ "$1" != --open ]; then for n in "$@"; do [[ $n =~ ^[0-9]+$ ]] || { echo "not a PR number: $n"; exit 2; }; done; fi
mkdir -p "$OUT" || exit 2; OUT=$(cd "$OUT" && pwd)
save() { local f=$1 i; shift; for i in 1 2 3; do "$@" > "$f.tmp" 2> "$f.err" && { mv "$f.tmp" "$f"; rm -f "$f.err"; return 0; }; sleep $((i * 2)); done; cat "$f.err"; rm -f "$f.tmp" "$f.err"; return 1; }

# Every open PR, for scoping and for the duplicate check.
save "$OUT/open_prs.json" gh pr list -R $SLUG --state open --limit 1000 --json number,title,author,isDraft,headRefName,headRefOid,baseRefName,mergeable,reviewDecision || { echo "could not list open PRs"; exit 1; }
if [ "$1" = --open ]; then mapfile -t PRS < <(jq -r '.[].number' "$OUT/open_prs.json" | sort -n); else PRS=("$@"); fi

QUERY='query($n:Int!,$endCursor:String){repository(owner:"telcoin",name:"tdab-platform"){pullRequest(number:$n){reviewThreads(first:100,after:$endCursor){pageInfo{hasNextPage endCursor} nodes{isResolved isOutdated path line comments(first:100){nodes{author{login} createdAt url body}}}}}}}'
one() { # the PR file is written last, so its presence means the other two are complete
  local n=$1; rm -f "$OUT/$n.json"
  save "$OUT/$n.files.tsv" gh api --paginate "repos/$SLUG/pulls/$n/files?per_page=100" --jq '.[]|[.status,.additions,.deletions,.filename]|@tsv' \
    && save "$OUT/$n.threads.jsonl" gh api graphql --paginate -F n="$n" -f query="$QUERY" --jq '.data.repository.pullRequest.reviewThreads.nodes[]' \
    && save "$OUT/$n.json" gh pr view "$n" -R $SLUG --json number,title,body,author,url,state,isDraft,headRefName,headRefOid,baseRefName,mergeable,reviewDecision,comments,reviews,statusCheckRollup
}
refs=('+refs/heads/*:refs/remotes/origin/*'); for n in "${PRS[@]}"; do refs+=("+refs/pull/$n/head:refs/remotes/pr/$n"); done
git -C "$REPO_DIR" fetch -q origin "${refs[@]}" || { echo "git fetch failed"; exit 1; }
for n in "${PRS[@]}"; do while [ "$(jobs -rp | wc -l)" -ge 6 ]; do wait -n; done; one "$n" & done; wait

touch "$OUT/heads.tsv"; : > "$OUT/heads.new"; bad=0
for n in "${PRS[@]}"; do
  [ -s "$OUT/$n.json" ] || { echo "#$n INCOMPLETE: fetch failed, do not review from these files"; bad=1; continue; }
  head=$(jq -r .headRefOid "$OUT/$n.json"); base=$(jq -r .baseRefName "$OUT/$n.json")
  got=$(git -C "$REPO_DIR" rev-parse "refs/remotes/pr/$n")
  [ "$got" = "$head" ] || { echo "#$n INCOMPLETE: head moved while fetching (${got:0:8} to ${head:0:8}), run again"; bad=1; continue; }
  old=$(awk -F'\t' -v n="$n" '$1==n{print $2}' "$OUT/heads.tsv")
  [ -n "$old" ] && [ "$old" != "$head" ] && echo "#$n MOVED ${old:0:8} -> ${head:0:8}"
  printf '%s\t%s\t%s\t%s\n' "$n" "$head" "$base" "$(git -C "$REPO_DIR" rev-parse -q --verify "origin/$base" || echo unknown)" >> "$OUT/heads.new"
  jq -r '"#\(.number) \(.headRefOid[:8]) base=\(.baseRefName) \(.author.login) \(.state)\(if .isDraft then " draft" else "" end) \(.mergeable) \(.reviewDecision) | \(.title)"' "$OUT/$n.json"
done
# Keep the rows of PRs that this run did not ask for.
awk -F'\t' -v new="$OUT/heads.new" 'FILENAME==new{seen[$1]=1; print; next} !($1 in seen)' "$OUT/heads.new" "$OUT/heads.tsv" | sort -n > "$OUT/heads.tmp" && mv "$OUT/heads.tmp" "$OUT/heads.tsv"
rm -f "$OUT/heads.new"
echo "main $(git -C "$REPO_DIR" rev-parse origin/main)"
exit $bad
