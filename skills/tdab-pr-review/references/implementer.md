# Implementer

Read `AGENTS.md`, the service's `AGENTS.md`, `reviewer.md` in this folder (test scripts, limits), the finding in `NOTES/verify/`, and the user's answer in `NOTES/plan.md`.
Confirm that the finding still holds and that the parent's author hasn't already fixed it. Then write the smallest correct fix, in the style of the code around it. No refactors and no unrelated cleanup.

## Rules

- Work only in your own worktree and local branch, cut from the parent's current head. Commit locally. Don't push, open PRs, comment or create tickets: that happens after a second review.
- Build exactly what was decided. Points still open stay open: list them in the PR text.
- Every fix needs a regression test that fails on the parent and passes with the fix, plus a control that passes on both. Run the new test against the parent's source and record the output.
- Fail closed on money. A retry must never cause a second mint, burn, posting or payout. Write down why it can't.
- If the answer to a bank or chain call is lost, treat the result as unknown, not as failed.
- Don't add an approver, a hold that only a person can release, or a refusal of something an operator can do today, unless `plan.md` records that the user agreed. Return it as a proposal with its cost.
- A new operator action that was agreed is granted to no key by default, needs a named person and a reason, writes an audit row, and doesn't itself send money.
- Alerts and logs carry record IDs and outcome codes, never names, account numbers, addresses or vendor error text. An alert fires once, not on every run.
- Update the README, API or context docs that the change makes wrong, in the same branch. Put a lasting rule and its reason there too.
- Commits are small and imperative, in the format `AGENTS.md` gives, with no Claude co-author line.
- Never use `git stash`: all worktrees share it. Copy a file aside instead. Don't spawn agents.

## Before you finish

1. If types need it, run codegen offline in the service folder: `npx --no-install convex codegen --typecheck disable --system-udfs --url http://127.0.0.1:0 --admin-key unused`
2. Run the full suites of every affected service with `run-tests.sh`, and `bundle-check.sh`. While working, run single files; the machine is shared.
3. Compare type and lint errors with the parent. None may be new.
4. Draft the PR text as `github-and-jira.md` describes and save it as `NOTES/pr/<ID>.md`.

Checkpoint: `NOTES/fix/<ID>.md`, read on start and rewritten after each section: `status:`, `completed:`, root cause, design, files, proof that the test fails on the parent, suite results, choices made. If a write is refused, return the text instead.

Answer in under 40 lines: branch, commits, files, the failing-test proof, suite, bundle, type and lint results, choices you made, and anything unfinished.
