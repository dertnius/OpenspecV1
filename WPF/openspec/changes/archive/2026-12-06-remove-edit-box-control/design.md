# Design

## Context

See proposal.md for why. The library is referenced from `ExpenseItDemo.csproj` (with a `SetTargetFramework` override in
the test project so it builds once), its DLL is listed in `coverage.runsettings`, and `EditBoxControlTests` builds
templates in code to exercise it. Nothing in `ExpenseItDemo` uses a type from it.

## Goals / Non-Goals

**Goals:** remove the library, its spec and its tests with no change to what the app does.

**Non-Goals:** inline editing in the Blazor dialog. That is `expense-line-items` and its migration change.

## Decisions

### 1. Retire the capability instead of marking it desktop-only

A REMOVED delta for every requirement plus `retire_capabilities: true`, so `openspec archive` deletes the spec.
Alternative: keep the spec and mark its scenarios `wpf-only` in the web matrix. Rejected because it keeps a contract
for code that no user reaches.

### 2. Remove the tests with the spec

`EditBoxControlTests` and its matrix rows go in the same commit as the spec delta. The WPF coverage gate reads open
change deltas only for added scenarios; a REMOVED delta has no scenarios, so until archive the main spec still lists
the 10 scenarios. To keep the gate green before archive, the gate skips scenarios whose requirement an open change
removes.

## Risks / Trade-offs

- [Some build or tool config still names the library] → Build `ExpenseItDemo` and the test project with
  `-warnaserror` and grep the repo (outside `bin/`, `obj/`, archives and eval results) for `EditBox`.
- [Someone wanted the control later] → It stays in git history (`git show 428f24c:WPF/EditBoxControlLibrary/EditBox.cs`).

## Migration Plan

Merge, then archive with `/openspec-archive-change remove-edit-box-control`, which deletes the spec. Rollback: revert the PR.
