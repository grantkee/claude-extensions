# Conflicts and combined merges

Two jobs use this file. Read `reviewer.md` in this folder first for the test scripts and limits.

## A. Resolve conflicts on a PR branch

Only for branches the user agreed to. The goal: the PR merges cleanly into its base, and the behavior of both sides is intact.

1. Make a worktree and local branch from the PR's current head on origin. Record the full SHA.
2. `git merge --no-ff origin/<base>`. No rebase, squash, amend or force push.
3. Resolve as little as possible and keep both sides' intent. Then look for breakage that git doesn't report: renamed helpers, changed signatures, duplicate imports, lost schema fields or scheduled jobs, and new call sites on the base that skip the PR's guard.
   - In a shared log or progress file, keep both sides' entries.
   - Take the base's version of generated files that `AGENTS.md` says not to edit.
   - Don't fix other findings here, and don't bring in code from another PR.
   - If a resolution would move, loosen or drop a check on money, auth or KYC, or needs a product choice, stop. Leave that PR unmerged and report the choice with `path:line` and your recommendation.
4. Commit as `Merge <base> into <branch>`, with a short list of what you resolved by hand. No co-author line.
5. Prove it: no conflict markers; codegen if types need it; the full suites of every affected service; `bundle-check.sh`; types and lint compared with the base. Compare the PR's diff before and after the merge and explain every difference.
6. Save `git show --cc <merge>` as `NOTES/merge/<n>.patch` so a person can read the hand edits.

Don't push. The orchestrator checks the merge and pushes with `push.sh`, which refuses if the author pushed in the meantime.
Tell the user that a push can dismiss an existing approval.

## B. Test PRs together

Goal: a tested merge order, and every conflict known before a maintainer meets it.

1. Make a throwaway worktree from `origin/main`. Local merge commits are fine there. Nothing leaves it.
2. Merge in the suggested order: a stacked fix into its parent first, then the parent into the running branch. After each merge, record clean or conflict, the files, and the resolution.
3. Resolve only what is mechanical or already described in the notes. If a conflict needs a decision or a redesign, leave that PR out, say why, and go on.
4. Run the affected suites after each conflict in money code, and all suites plus `bundle-check.sh` at the end. Explain every failure: changed expectation, bad resolution, or a real bug that appears only in the combination. Prove which.
5. Remove the worktree at the end.

## Checkpoint and answer

Checkpoint: `NOTES/merge/<ID>.md`, with `status:` and the completed PRs, rewritten after each one. If a write is refused, return the text instead.
Answer in under 40 lines. Per PR: old head, merge commit, files resolved by hand and how, silent breakage found, test results, anything that needs a person, anything not tested. For B, add the tested order and the bugs that appear only together.
