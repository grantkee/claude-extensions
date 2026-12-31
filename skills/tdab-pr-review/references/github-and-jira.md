# Writing to GitHub and Jira

Everything here happens after the checkpoint, for items the user agreed to.
Run `fetch-prs.sh` again right before writing: if a head moved, look at the new commits first.

## Pull requests

- Title: the format in `AGENTS.md`, with the ticket's key. A stacked fix reuses the parent's key.
- Base: the parent's branch for a stacked PR, `main` otherwise.
- Push with `push.sh <worktree> <branch> new --go`. Open it with `gh pr create --draft --base <base> --head <branch> --title <title> --body-file <file>`. Always use a body file: backticks break on the command line.
- When its checks pass, `gh pr ready <n>`. Then read the PR back and compare its base, head and body with what you meant to write. Few test suites run on stacked PRs, so say that the results are local.
- After a later push, update the head commit, the test results and the decisions in the body.

Use all six headings from `.github/pull_request_template.md`:

| Heading | Contents |
| --- | --- |
| Summary | One sentence on what changes and why. Ticket link. For a stacked PR, the parent. Base and pushed head, as full commit SHAs |
| Changes | The behavior to check first. Every check that moved, was removed or was loosened. Accepted costs |
| Testing | What ran, at which commit, and the result. That the new tests fail on the parent. The important gaps |
| Decided by humans | The decision, why, what was rejected, the accepted cost, who decided and when, and a link. Or "None beyond Jira" |
| Decided by AI | Each choice, its reason and the alternative, the model, and "accepted by not reviewed" until a person accepts it. Then the AI-written code as `path:start-end` |
| Deploy notes | Order between services, settings, grants, migrations, rollback |

A decision counts as human only if a person made it. "All recommended" at the checkpoint accepts the listed recommendations, not the choices made later while coding.
End the body with the attribution line the session gives for PRs, if there is one. Commits get no Claude co-author line.

## Stacks

State the merge order in both PRs' text if the user agreed to a comment on the parent. When the parent moves, merge its new head into the fix; don't rebase.
A fix that must merge first says so at the top of its summary. A fix that follows says that the parent is safe to merge without it, and why.
After the parent merges, change the base of a following fix to `main` and check its diff again.

## Tickets

Search first, by symptom and by function name, including closed tickets. Use an existing one if it fits.
Read the project key and required fields from `AGENTS.md` and the project itself. Get the site with `getAccessibleAtlassianResources`.
Describe what happens, the trigger, the evidence (`path:line` at a commit), what heals by itself, and the smallest fix. Tell the user about any field you had to fill with a placeholder, such as a due date.
A bug that can lose money or bypass auth is not fixed yet when you write about it: keep it in the private repo and tracker.

## Approvals

`approve.sh <pr> <sha> <body file>` first without `--go`, then with it. One PR at a time.

> Reviewed at `<sha8>`. <What it does now, in one or two sentences.> <Which tests pass, and with which related PRs.>
>
> **Before merging:** <condition, or leave this out>
>
> **Before deploy:** <condition, or leave this out>
>
> Tested with fakes only, not against the bank or a deployed environment. Code-owner review is still required. <If it applies: the items under "Decided by AI" still need a named person to accept them.>
>
> _Drafted with Claude Code and approved by <user>._

A PR the user wrote can't be approved by them. Look up its files in `.github/CODEOWNERS` (the last matching line wins), leave out the author, and tell the user whom to ask.

## Comments

- An open question for the owner: background in a few lines, the options with their costs, your recommendation, and what it blocks. One comment per PR; edit it when the answer comes.
- A decision: what was decided, by whom and when, why, what was rejected, the accepted cost, what happens next. Link the question.
- Inline findings: use the `report-to-pr-comments` skill. It creates a pending review that the user submits. If the user already has a pending review on the PR, stop and tell them; never delete it.
- Don't mention people with `@` unless the user asks.
