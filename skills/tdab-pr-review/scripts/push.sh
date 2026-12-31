#!/bin/bash
# usage: push.sh <worktree> <branch> <expected remote sha | new> [--go]
# Checks a push of the worktree's HEAD to origin/<branch>. Pushes only with --go, never forced.
# Refuses if the remote head is not the one expected: someone else pushed, so review that first.
[ $# -ge 3 ] || { sed -n 2,4p "$0"; exit 2; }
W=$1; BR=$2; WANT=$3; GO=${4:-}
no() { echo "NOT PUSHED $BR: $*"; exit 1; }
[ -z "$GO" ] || [ "$GO" = --go ] || no "unknown option $GO"
git -C "$W" remote get-url --push origin | grep -qE '[:/]telcoin/tdab-platform(\.git)?$' || no "origin is not telcoin/tdab-platform"
case "$BR" in ""|main|master|dev|staging|sandbox|prod|release*|refs/*|+*|*:*) no "protected or invalid branch name";; esac
git check-ref-format --branch "$BR" > /dev/null 2>&1 || no "invalid branch name"
[ -z "$(git -C "$W" status --porcelain --untracked-files=no)" ] || no "uncommitted changes in $W"
HEAD=$(git -C "$W" rev-parse HEAD) || no "no HEAD"
LS=$(git -C "$W" ls-remote origin "refs/heads/$BR") || no "could not read the remote"
REMOTE=$(echo "$LS" | cut -f1)
if [ "$WANT" = new ]; then
  [ -z "$REMOTE" ] || no "the branch already exists at ${REMOTE:0:8}"
else
  [[ $WANT =~ ^[0-9a-f]{8,40}$ ]] || no "the expected sha must be 8 to 40 hex digits"
  [ -n "$REMOTE" ] || no "the branch does not exist on origin"
  [ "${REMOTE:0:${#WANT}}" = "$WANT" ] || no "remote moved to ${REMOTE:0:8}, expected ${WANT:0:8}"
  [ "$REMOTE" = "$HEAD" ] && { echo "$BR is already at ${HEAD:0:8}"; exit 0; }
  git -C "$W" cat-file -e "$REMOTE" 2>/dev/null || no "the remote head is not in this clone, fetch it first"
  git -C "$W" merge-base --is-ancestor "$REMOTE" "$HEAD" || no "not a fast-forward from ${REMOTE:0:8}"
fi
NEW=(HEAD --not --remotes=origin)
git -C "$W" log --format=%B "${NEW[@]}" | grep -iE '^co-authored-by:.*(claude|anthropic)' && no "a commit has a Claude co-author line"
git -C "$W" grep -qE '^(<<<<<<<|>>>>>>>) ' HEAD -- && no "conflict markers in the tree"
echo "$BR: ${REMOTE:-new branch} -> $HEAD"; git -C "$W" log --format='  %h %an | %s' "${NEW[@]}"
[ "$GO" = --go ] || { echo "checks pass, nothing pushed (add --go)"; exit 0; }
git -C "$W" push origin "$HEAD:refs/heads/$BR" || no "git push failed"
NOW=$(git -C "$W" ls-remote origin "refs/heads/$BR" | cut -f1)
[ "$NOW" = "$HEAD" ] && echo "PUSHED $BR at $HEAD" || { echo "CHECK $BR: remote is now ${NOW:0:8}, not ${HEAD:0:8}"; exit 1; }
