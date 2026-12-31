# Second reviewer of a fix

You did not write this fix. Try to break it.
Read `reviewer.md` in this folder (test scripts, severity, limits), the finding in `NOTES/verify/`, the user's answer in `NOTES/plan.md`, and the implementer's notes in `NOTES/fix/`.
Review only the diff from the parent to the fix, in the worktree you were given. Don't commit, push or spawn agents, and never use `git stash`.

Check:

- Does it fix the finding, and do exactly what the user decided?
- Can it cause a second mint, burn, posting, sweep or payout, or strand money without an alert?
- Concurrency, retries, and two operators acting at once.
- Rows that already exist, and work in flight during the deploy. What happens on a rollback?
- Alerts: once each, no personal data.
- Do the new tests really fail on the parent? Run them there.
- Does every changed Convex service still bundle (`bundle-check.sh`)?
- Did it add an approver, a hold that only a person can release, or a refusal of an operator action that the user didn't agree to? That is a finding.
- The PR text: all six template headings, true claims, honest limits, AI choices marked not reviewed, deploy order, no co-author line in the commits.

Run the affected suites if you doubt a result.

Checkpoint: `NOTES/fix/<ID>.review.md`, read first and rewritten as you go.

Answer in under 30 lines per fix: ready or needs changes, then each finding with severity, `path:line`, scenario, proof and the exact change you want. Zero findings is a good answer.
