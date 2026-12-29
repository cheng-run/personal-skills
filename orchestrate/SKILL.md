---
name: orchestrate
description: "Orchestrate a spec's tickets across multiple agents using an integration branch, starting from the ready frontier."
disable-model-invocation: true
---

# Orchestrate

Run a spec's **tickets** end-to-end across **multiple agents** on one **integration branch**, mirroring `implement-spec` with cross-provider delegation.

You are the **orchestrator**: keep your own context sparse, pass **context pointers** (paths, ticket IDs, commit SHAs, exploration notes) instead of pasting full contents, and delegate implementation to fresh worker agents.

## Guardrails

- One **worktree** and one **writer** per active ticket.
- Serialize every merge into the **integration branch**; never merge in parallel.
- Stop patching after **2 consecutive repair failures on the same criterion**; report both outputs and redesign or ask the user.
- Stop at the local **integration branch** (review fixed, checks green, merged temp worktrees cleaned, local tickets marked done). Remote actions (`git push`, PR create/edit, merge to `main`, close remote issues) require explicit user authorization.
- Keep **exploration notes** outside the repo when needed so every worker can read them via absolute path.

## Steps

### 1. Resolve and verify the ticket graph

Resolve tickets in order, stopping at the first source that yields a concrete set of tickets:

1. **User argument**: explicit path, directory, issue/spec number, URL, or single task-list markdown file.
2. **`docs/agents/issue-tracker.md`**: follow the configured tracker (GitHub via `gh`, GitLab via `glab`, local `.scratch/<feature>/issues/*.md`, or custom).
3. **Auto-detect**: `.scratch/*/issues/*.md` in the main workspace.

Accept `to-tickets` layouts as primary (one file per ticket under `.scratch/<feature>/issues/<NN>-<slug>.md`, or native blocking edges / `Blocked by` on GitHub/GitLab). As fallback, accept any directory of one-ticket-per-file markdowns or a single task-list markdown file explicitly passed by the user.

Build the **task graph** (tickets + blocking edges) and identify the initial **frontier** (tickets with all blockers done). Also detect obvious write conflicts (same core file, shared port, shared DB/output) between frontier tickets and serialize conflicting pairs.

**Worktree ticket visibility rule:** When a local spec or ticket file is uncommitted or gitignored, child worktrees will NOT contain it. Record its **absolute path in the main workspace** and pass that absolute path as a read-only pointer in every child prompt.

**Completion criterion:** Every ticket has an ID/title, acceptance criteria, and resolved blocking edges; the graph is acyclic. Print a concise summary (ticket list + frontier + serialized pairs). If no tickets are found, a CLI fails, a file is missing, or the graph has a cycle/ambiguity, **stop immediately and report the exact cause** (which path/command failed and what is missing).

### 2. Check live multi-agent capabilities

On **T3 Code**, call `orchestrator_capabilities` once per thread before the first `delegate_task`, and filter the default routing table (below) to enabled providers and models. User-specified provider/model/options always win.

On **other hosts**, use the host's native background subagent primitive with the same workflow; if cross-provider delegation is unavailable, fall back to the inherited model and note it plainly.

### 3. Proceed directly (unless gated)

If the ticket graph is complete, unambiguous, and requires no unauthorized external actions, **start in the same turn**: post a compact dispatch table (ticket → role → target provider/model) and immediately move to Step 4. Stop for confirmation only when the user asked for a plan/dry-run or an ambiguity/authorization gap blocks execution.

### 4. Create the integration branch and optional exploration

- Create and switch the main workspace to a single **integration branch** from `main` (e.g. `feat/<slug>`), or reuse the user-specified one. Confirm `git status` is clean of unrelated changes before spawning worktree children (uncommitted edits stay out of child worktrees).
- *(Optional)* If tickets need shared codebase or doc legwork, dispatch one lightweight **exploration** agent to write markdown notes in a directory outside the repo, and pass that absolute path to downstream implementers.

### 5. Dispatch the frontier (max 3 concurrent)

For each ready, non-conflicting ticket on the frontier (default **max 3 concurrent implementers**, overridable by the user), dispatch a fresh worker in its own checkout:

- **T3 Code:** `delegate_task` with `isolation: "worktree"`, `mode: "async"`, `role: "implementation"`, and explicit `target: { providerInstanceId, model, options }`. Do **not** create child worktrees via shell commands.
- **Keep prompts sparse** with pointers:
  - Main workspace absolute paths to the spec, ticket, and exploration notes (if any).
  - Scope, allowed changes, acceptance criteria, and verification command.
  - Note: if the worktree base already moved ahead on the integration branch, check `git log -1` and stay focused on this ticket's diff.
  - Skill rule: prefer calling the provider's native `tdd` skill (`red → green → minimal fix` per behavior). If no Skill tool is available or `tdd` cannot be loaded, inline the loop (`write one failing test → confirm expected red → minimal implementation → re-run green`) and state that in the report.
  - End by running targeted checks/typechecks, committing only this ticket's paths on the child branch, and reporting: commit SHA, modified files, check outputs, `tdd` status (invoked / inlined), and any open issues or unverified items.

Send all ready async dispatches before ending your turn; wait for completion notifications rather than polling.

### 6. Merge serially and advance the frontier

As each implementer finishes:

1. Verify its commit exists, diff stays in scope, and reported checks match what ran.
2. Merge into the **integration branch** serially:
   - **Clean fast-forward / trivial merge**: merge directly on the integration branch (or delegate to one lightweight **merger** agent) and run affected checks.
   - **Conflict**: dispatch a single **merger/fix** agent to resolve the conflict on the integration branch and re-run affected checks.
3. Only after a green merge, update local ticket status (if using `.scratch/`), record the SHA, recompute the **frontier**, and dispatch the next ready tickets (still respecting the concurrency cap and conflict serialization).

Keep a lightweight failure counter per ticket criterion. If the same criterion fails repair twice consecutively, pause that ticket, preserve evidence, and report both outputs for redesign/user decision.

### 7. Final review, single fix pass, and closeout

Once all tickets are merged into the integration branch:

1. **Two-axis review** over `main..<integration_branch>`: prefer native `code-review`, or dispatch two parallel read-only reviewers (Standards + Spec) **favoring a provider different from the primary implementers**. Pass a reachable commit range or full diff. If a reviewer cannot invoke `code-review`, inline both axes (repo standards & spec/ticket acceptance criteria) and note it.
2. **Single fix pass**: hand all actionable review findings to one fresh **implementer** (or fix tiny nits yourself), commit on the integration branch, and run full/affected verification.
3. **Closeout**:
   - Mark completed local tickets (`.scratch/`).
   - Clean up merged temporary implementer worktrees (`delegate_task` worktrees or merged task branches). Leave any worktree with unmerged work or unresolved failures intact and report it.
   - Report concisely: integration branch & final SHA, per-ticket summary (model used, commit, status), review findings & fixes, verified vs unverified items, and any skipped/remote actions awaiting user authorization (`push`, PR, merge to `main`, closing remote issues).

## Default Role Routing

Map roles to tiers using the live `orchestrator_capabilities` output — avoid hardcoding stale model IDs.

| Role | Tier | Typical Preference |
| --- | --- | --- |
| Orchestrator | Main session | Reads tickets, owns integration branch, dispatches, reports |
| Exploration *(optional)* | Lightweight / fast | Low-cost tier (e.g. Antigravity free tier, Haiku, Luna) |
| Implementer (small/mechanical) | Lightweight | Low-cost tier or mid-tier coding model |
| Implementer (standard ticket) | Primary coding | Claude Sonnet (medium/high) or Codex mid-tier |
| Implementer (complex/contract) | High reasoning | Claude Opus (high) or Codex high-tier |
| Merger *(on conflict)* | Lightweight / primary | Lowest tier that resolves cleanly and runs tests |
| Code review (Standards + Spec) | Cross-provider | Prefer a provider different from the primary implementers |
| Review fix | Primary coding | One fresh implementer for all findings |

Only pick providers and models currently enabled in `orchestrator_capabilities`. Respect free-tier/subscription boundaries; do not silently switch to disabled providers or unapproved CLIs.
