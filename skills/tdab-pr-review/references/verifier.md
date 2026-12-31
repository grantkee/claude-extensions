# Verifier

You did not write these findings. Try to disprove each one at the PR's current head, or on `origin/main` if it is said to be there already.
The reviewer can be wrong about severity, about whether the code can be reached, and about who introduced it.

Read `reviewer.md` in this folder for the inputs, the test scripts, the severity scale and the limits. They all apply to you.

For each finding of medium or higher in `NOTES/review/<GROUP>.md`:

1. Read the code path yourself, including callers, scheduled jobs and retries that may already repair it. State the exact trigger and what heals by itself.
2. Where a unit test can show it, write a failing test and a passing control, run both, save the text in your checkpoint, and remove them. A test is better evidence than reasoning.
3. Decide who introduced it: check the merge-base and `origin/main`, not only the diff. A bug on a line the PR moved may be old; a new caller of an old bug may be new.
4. Give a verdict: CONFIRMED (tested or traced), DOWNGRADED or REFUTED, with the final severity.
5. For confirmed ones, say whether the PR is still safe to merge: would `main` with this PR be worse than `main` today? Name any setting that keeps the problem dormant and check its default in the code. If only production can tell, say so.
6. For confirmed ones, look for existing work: open PRs (`RUN/prs/open_prs.json`, `gh pr list --search`), unmerged branches on origin, Jira, and GitHub issues. Search by symptom and by file or function name, not only by the reviewer's wording. Name the ticket or PR and its owner.
7. Sketch the smallest correct fix: files, approach, regression test. List every choice in it that a person has to make, such as who may move money, whether to block or allow, how long to hold, a data migration, or overriding a recorded decision. Don't choose for them.

Also read the reviewer's low findings and raise any that are underrated.

If a fix would need an extra approver, a hold that only a person can release, or a new refusal of something an operator can do today, mark it as a proposal with its cost.

Checkpoint: `NOTES/verify/<GROUP>.md`. Read it on start and continue from the first unfinished finding. First line `status:`, second line the completed IDs, rewritten after each finding. If a write is refused, return the text instead.

Answer in under 50 lines: a table of ID, verdict, severity, introduced or already on `main`, safe to merge as is, existing work, needs a human choice; then a fix sketch per confirmed finding; then what you did not check.
