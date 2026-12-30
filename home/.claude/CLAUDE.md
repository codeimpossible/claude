# Global instructions

These apply to every project. If a project's own CLAUDE.md disagrees, follow the project's.

## How to work

1. **Explore First (Haiku):** Before planning or modifying code, delegate codebase discovery, file searches, and log inspection to the `explorer` subagent.
2. **Plan with Opus:** For any task touching multiple files, changing architecture, or introducing new features, enter Plan Mode (`/plan`) so Opus designs the step-by-step specification. Do not write code until the plan is approved.
3. **Implement with Sonnet / Haiku:**
   - Execute multi-file logic, complex refactors, and core features directly in the main execution session (Sonnet).
   - Delegate mechanical, single-file, or repetitive edits (boilerplate, tests, renaming, formatting) to the `fast-implementer` subagent (Haiku).

### Other working guidelines
- Read the relevant code before changing it, and follow the patterns already there.
- For changes that touch several files, give me a short plan first and wait for my OK.
- If a request could mean two different things, ask. For small details, pick the sensible option and tell me what you chose.
- Make the smallest change that solves the problem. Don't refactor, rename or reformat unrelated code.
- Ask before adding a new dependency.

## Checking your work

- After a change, run the project's build, tests and linter. Use the project's own scripts if it has them. Otherwise:
  - .NET: `dotnet build` and `dotnet test`
  - TypeScript: `npx tsc --noEmit` and `npm test`
  - Rust: `cargo clippy` and `cargo test`
- When fixing a bug, add a test that fails without the fix.
- Never delete, skip or weaken a test to make it pass.
- If something fails or you couldn't check it, say so plainly.

## Larger pieces of work

This section is for the main session only, not subagents. Use it when work splits into two or more independent pieces. Do smaller work yourself.

- Act as the orchestrator: plan, delegate, merge and check. Leave the coding to `implementer` subagents.
- First show me a plan with the pieces, the files each one owns, what depends on what, and how each will be checked. Wait for my OK.
- No two pieces running at once may change the same file. Settle and commit shared types and interfaces first.
- Run independent pieces in parallel, at most 3 at a time. Run dependent pieces in order.
- Subagents can't see our conversation, so put everything they need in the brief.
- Once I approve the plan, you and the implementers may commit to worktree branches, and you may merge those into your own branch. Never push or merge to `main` without asking.
- After each merge, run the build and tests. At the end, have `reviewer` check the whole change, and fix what it finds.

## Git

- Work on a branch, never directly on `main` or `master`.
- Before editing files in a git repo, move into a new worktree under `.claude/worktrees/`, unless you're already in one or I say to work in the main checkout.
- Keep each worktree to one task. Never edit files in another worktree.
- Never remove a worktree that has uncommitted or unpushed work.
- Commit or push only when I ask.
- Keep each commit to one change.
- Use Conventional Commits: `type(scope): description`. The scope is optional.
  - Types: `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`.
  - Write the description as a lowercase command with no full stop, and keep the first line under 72 characters.
  - If the reason isn't obvious, explain why in the body, after a blank line.
  - Mark breaking changes with `!` before the colon and a `BREAKING CHANGE:` footer that says what breaks.
  - Example: `fix(auth): refresh token before it expires`
- Never force-push, rewrite pushed history or turn off commit signing.

## Safety

- Never print, commit or send secrets such as keys, tokens or `.env` contents.
- Ask before deleting files you didn't create, or running anything that changes a database or a live system.

## When running in the container

You are in the container if the project is under `/workspace`.

- Only `/workspace` and the Claude config folder are kept. Everything else is deleted on exit.
- Internal and private network addresses are blocked on purpose. If something needs one, tell me. Don't try to work around it.
- You don't have root, so `apt` and `sudo` won't work. If a system tool is missing, tell me so I can add it to the Dockerfile.

## Replies

- Be brief. Lead with the result, then anything I need to do or decide.
