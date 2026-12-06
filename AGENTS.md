# AGENTS.md

Spec-driven development (SDD) with OpenSpec. **No spec, no code.**

## Workflow
1. **Explore** – read `openspec/specs/` and open `openspec/changes/` before touching code.
2. **Propose** – `/opsx:propose <name>` → `proposal.md`, `design.md`, `tasks.md`, spec deltas (ADDED/MODIFIED/REMOVED). Run `openspec validate <name> --strict`. Wait for human approval.
3. **Apply** – `/opsx:apply <name>`: implement tasks in order, tick `- [x]` as you go, stay in scope.
4. **Archive** – after merge, `/opsx:archive <name>` to fold deltas into `openspec/specs/`.

## Rules
- Requirements use SHALL/MUST, each with at least one `#### Scenario:` (GIVEN/WHEN/THEN).
- Code and spec disagree → fix the spec first via a change, never silently.
- Small fixes (typos, formatting, dependency bumps) skip the proposal.
- One change = one branch = one GitLab MR; link the change folder in the MR.
- Build and tests (`dotnet build`, `dotnet test`) pass before ticking a task done.
