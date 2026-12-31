#!/bin/bash
# usage: approve.sh <pr> <reviewed sha> <body file> [--go]
# Checks an approval. Submits it only with --go, pinned to the reviewed commit.
# Refuses if the head moved, the PR isn't open, or the user wrote it or already approved this commit.
[ $# -ge 3 ] || { sed -n 2,4p "$0"; exit 2; }
N=$1; WANT=$2; BODY=$3; GO=${4:-}; R=repos/telcoin/tdab-platform/pulls/$N
no() { echo "#$N NOT APPROVED: $*"; exit 1; }
[ -z "$GO" ] || [ "$GO" = --go ] || no "unknown option $GO"
[[ $N =~ ^[0-9]+$ ]] || no "not a PR number"
[[ $WANT =~ ^[0-9a-f]{8,40}$ ]] || no "the reviewed sha must be 8 to 40 hex digits"
[ -s "$BODY" ] || no "empty or missing body file"
grep -q "${WANT:0:8}" "$BODY" || no "the body doesn't name commit ${WANT:0:8}"
ME=$(gh api user -q .login) && [ -n "$ME" ] || no "could not read the GitHub user"
PR=$(gh api "$R") || no "could not read the PR"
read -r HEAD STATE AUTHOR DRAFT < <(jq -r '"\(.head.sha) \(.state) \(.user.login) \(.draft)"' <<< "$PR")
[ "$STATE" = open ] || no "the PR is $STATE"
[ "${HEAD:0:${#WANT}}" = "$WANT" ] || no "head moved to ${HEAD:0:8}, reviewed ${WANT:0:8}"
[ "$AUTHOR" != "$ME" ] || no "$ME wrote it; ask a code owner"
REVIEWS=$(gh api --paginate "$R/reviews?per_page=100" -q '.[]|"\(.user.login) \(.state) \(.commit_id)"') || no "could not read the reviews"
grep -qx "$ME APPROVED $HEAD" <<< "$REVIEWS" && no "$ME already approved this commit"
grep -q "^$ME PENDING " <<< "$REVIEWS" && no "$ME has an unsubmitted review on it; they must submit or discard it first"
[ "$DRAFT" = true ] && echo "#$N note: still a draft"
[ "$GO" = --go ] || { echo "#$N checks pass at ${HEAD:0:8}, nothing submitted (add --go)"; exit 0; }
gh api -X POST "$R/reviews" -f commit_id="$HEAD" -f event=APPROVE -F body=@"$BODY" -q '"#'"$N"' \(.state) \(.commit_id[:8]) \(.html_url)"' || no "GitHub refused the review"
