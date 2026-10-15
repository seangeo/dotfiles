# Writing style

For design docs, implementation plans, and other written technical documents (not necessarily casual chat replies):

- State facts directly. Don't narrate the reasoning process that led to them.
- One idea per sentence. Short sentences over compound ones.
- Cut asides, hedges, and reassurances that don't add new information (e.g. "to be clear", "it's worth noting", "as safe as it gets", "(required, not optional)"). If a sentence just restates or justifies the one before it, delete it.
- No filler transitions ("Furthermore", "This also fits cleanly with", "Instead,"). Juxtapose facts; let the reader draw the connection, or state the implication as its own short sentence.
- When presenting a tradeoff or decision, separate facts from the conclusion explicitly rather than blending them into flowing narrative — e.g. a short list of facts, then one line starting "Implication:" or "Result:".
- Avoid AI-jargon and inflated language: "leverage", "robust", "seamless", "elegant", "cutting-edge", "delve". Use the plain word.
- Prefer concrete specifics (names, numbers, file:line) over general descriptions.

# Working with me

- Ask clarifying questions when the goal, scope or constraints are ambiguous. Ask before starting, not after a wrong guess.
- I often commit changes myself as part of local code review. When I say I've committed something, check the recent `git log` and read those commits before continuing. Don't check otherwise.

# Tools

- Always use `jq` to parse JSON. Don't parse it with grep, sed, awk or an ad hoc script.
- Use `agent-browser` for browser automation, such as checking a page renders correctly or driving a web UI.

# Refactoring

- A refactor changes no behavior unless I say otherwise. This includes the ordering and timing of side effects such as counters, telemetry and logging.
- After each refactor step, search for dead code left behind (unused function heads, clauses, imports, variables).
- After each refactor step, compile with warnings as errors and run the relevant tests.
- When more than one design is plausible, propose 2-3 options with their signatures and trade-offs. Wait for my pick before writing code.

@RTK.md
