# Harness Layer

The runtime that orchestrates agents and enforces ROH's verification-first
discipline.

| Directory | Purpose |
| --- | --- |
| [`runtime/`](runtime/) | Research harness runtime — the execution loop |
| [`middleware/`](middleware/) | Cross-cutting hooks (tracing, evidence capture) |
| [`orchestration/`](orchestration/) | Agent coordination + **git-sync worktree layer** |
| [`observability/`](observability/) | Trajectory tracing, reasoning capture, lineage |
| [`verification/`](verification/) | Claim / citation / reproducibility checkers |
| [`evolution/`](evolution/) | Workflow optimization and harness mutation |

## orchestration/ — start here

`orchestration/` is the only directory with working code today. It holds the
**agent workspace coordination layer**: each agent runs in an isolated git
worktree on its own branch.

- [`roh-agents.sh`](orchestration/roh-agents.sh) — worktree coordinator CLI
- [`agents.conf`](orchestration/agents.conf) — agent registry
- See [`../docs/git-sync-worktrees.md`](../docs/git-sync-worktrees.md) for the design

```sh
cd orchestration && ./roh-agents.sh init && ./roh-agents.sh status
```
