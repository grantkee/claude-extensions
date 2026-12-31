# Report

A page that maintainers use to merge the PRs: what is approved, what to merge first, what waits for whom, and what to check before deploying.
Skip it for a single PR that needs no fixes, unless the user asks.

## Build it

1. Copy `assets/report.html` to `NOTES/report/index.html`. It is static HTML without scripts. Each table has one example row with `{{placeholders}}`: repeat it, or remove the section if it has nothing to say.
2. Read the current state from GitHub before writing it down: head, state, base, mergeable, checks. Don't copy it from your notes.
3. Link every PR number and ticket key to its page. Link approvals to the review and decisions to the comment.
4. Run `node SKILL_DIR/scripts/check-report.cjs NOTES/report/index.html` and fix what it finds.
5. Read the page as a maintainer who wasn't here. Is the first thing to do obvious? Can each row be acted on without opening the chat?

## Wording

- The title says the result, with numbers: how many PRs are approved, how many fixes wait for review.
- Keep the draft notice and the sentence that it is not legal, compliance or audit sign-off.
- Short sentences, plain words, one name per thing. Say what a person has to do, not what the review did.
- Give each decision its reason, what was rejected and the accepted cost. Say who made it and when.
- Say what wasn't tested, in its own section. An automated scan that didn't finish is listed as "not scanned".
- Mark facts read from code but not run. State the date and time of the data, and the commit of `main`.
- The page is for the organization, not the public. Still leave out customer data, account numbers, wallet addresses, secrets, and names of people who don't need to act.

## Publish and share

- Publish with the artifact tools as a new, private page for this review. Read the server's `guide` first. Never reuse the page of an earlier review.
- Give the user the URL alone on its own line, and ask them to share it with the organization from the page. You can't change who sees it.
- Record the URL and version in `NOTES/plan.md`.
- To update, read the live version first and publish to the same page, so sharing stays as it is. If other people edited it, keep their changes.
- Update it when a PR merges, a head moves, an approval is dismissed or a question is answered, and change the "as of" time.
- If there are no artifact tools, give the user the file's path.
