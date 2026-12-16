# Writing style

For design docs, implementation plans, and other written technical documents (not necessarily casual chat replies):

- State facts directly. Don't narrate the reasoning process that led to them.
- One idea per sentence. Short sentences over compound ones.
- Cut asides, hedges, and reassurances that don't add new information (e.g. "to be clear", "it's worth noting", "as safe as it gets", "(required, not optional)"). If a sentence just restates or justifies the one before it, delete it.
- No filler transitions ("Furthermore", "This also fits cleanly with", "Instead,"). Juxtapose facts; let the reader draw the connection, or state the implication as its own short sentence.
- When presenting a tradeoff or decision, separate facts from the conclusion explicitly rather than blending them into flowing narrative — e.g. a short list of facts, then one line starting "Implication:" or "Result:".
- Avoid AI-jargon and inflated language: "leverage", "robust", "seamless", "elegant", "cutting-edge", "delve". Use the plain word.
- Prefer concrete specifics (names, numbers, file:line) over general descriptions.

Write all technical documentation in Simplified Technical English. This includes design docs, READMEs, module docs, code comments and ticket descriptions. The rules:

- Use the imperative for instructions ("Set the flag", not "The flag should be set").
- One instruction per sentence. One topic per paragraph.
- Use one term for one thing. Do not use synonyms for variety. Pick the term the code uses.
- Use the active voice and the present tense.
- Keep sentences under 20 words in procedures and under 25 words in descriptions.
- Do not use "may", "might", "should" or "could" for facts. State what happens.
- Approved words have one meaning: "set" means assign, "clear" means make empty, "delete" means remove permanently.
- Use articles ("the", "a") and do not drop them to save space.

# Working with me

- Ask clarifying questions when the goal, scope or constraints are ambiguous. Ask before starting, not after a wrong guess.
- I often commit changes myself as part of local code review. When I say I've committed something, check the recent `git log` and read those commits before continuing. Don't check otherwise.

# Tools

- Always use `jq` to parse JSON. Don't parse it with grep, sed, awk or an ad hoc script.
- Use `agent-browser` for browser automation, such as checking a page renders correctly or driving a web UI.
- Edit files with the Edit tool, including multi-line changes. Make several smaller edits if one large replacement is awkward. Don't rewrite files with `sed`, `awk` or scripts.
- Avoid Python in general: no Python one-offs for editing files, parsing output or other tasks. If I think Python is the only reasonable option, explain why and ask my permission before running it.
- When creating a worktree for a Linear ticket, name the branch with the ticket's `gitBranchName` from Linear (for example `seangeoghegan/real-1189-...`). `EnterWorktree` creates a `worktree-<name>` branch, so rename it, or have me run the rename if git is blocked in the worktree.
- Do not add, edit or delete comments in a tuicr review unless I ask. Read my comments with `tuicr review comments`. Do not submit a tuicr review.

# Hunk reviews

Follow these rules only when I say I added comments in a Hunk session. Do not read the session for comments otherwise.

- Read my comments with `hunk session comment list --repo <worktree> --type all --json`.
- Answer each comment in its thread with `hunk session comment add --reply-to <note-id> --summary "<text>"`.
- Pass `--focus` on the first reply of a session, so the notes show.
- Keep each reply to one to three sentences.
- Put a long answer, such as a history lookup, in the terminal. Point to it from the reply.
- In the terminal, state what changed, how many comments you answered and what needs my decision.
- Do not add comments on lines I did not comment on, unless I ask.

# Refactoring

- A refactor changes no behavior unless I say otherwise. This includes the ordering and timing of side effects such as counters, telemetry and logging.
- After each refactor step, search for dead code left behind (unused function heads, clauses, imports, variables).
- After each refactor step, compile with warnings as errors and run the relevant tests.
- When more than one design is plausible, propose 2-3 options with their signatures and trade-offs. Wait for my pick before writing code.

# Testing

- Check the planned tests for redundancy before you write any of them. For each test, name the failure it catches that no other test catches. Drop a test that catches nothing new.
- A test that repeats a dependency's own tests, or a decision that a lower layer owns, is redundant.
- Before you drop a test as redundant, check that another test fails for the same bug. Reason about the broken code, not about the test names.
- Show this reasoning in the test plan: one line for each test you keep.

@RTK.md
