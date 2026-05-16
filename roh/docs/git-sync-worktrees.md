# Agent Worktrees — git-sync Coordination Layer

How ROH runs multiple AI agents in parallel without them stepping on each
other. Inspired by [`entireio/git-sync`](https://github.com/entireio/git-sync):
git worktrees treated as **agent runtimes**.

## The problem

AI coding agents (Claude Code, Codex, OpenCode) mutate the filesystem
directly. Run several of them against one working tree and you get:

- agents overwriting each other's files
- unstaged changes from one agent polluting another's context
- branch state thrashing as agents check out different branches
- failures that contaminate the shared tree

## The model

```text
Git           ->  repository state layer
git worktree  ->  parallel workspace isolation
roh-agents    ->  agent workspace coordination layer
```

Every ROH agent gets a dedicated **worktree** on its own **feature branch**.
All worktrees share one `.git` object store but have independent working
directories and `HEAD`s, so agents run concurrently in physical isolation:

```text
Research-Observability-Harness-ROH/   # main checkout (you are here)
└── .worktrees/                       # gitignored, managed by roh-agents
    ├── hypothesis-agent/   -> branch agent/hypothesis
    ├── literature-agent/   -> branch agent/literature
    ├── citation-agent/     -> branch agent/citation
    ├── benchmark-agent/    -> branch agent/benchmark
    ├── reviewer-agent/     -> branch agent/reviewer
    └── rebuttal-agent/     -> branch agent/rebuttal
```

A crashed or corrupted agent is disposable: remove its worktree and the
shared repository is untouched.

## The registry

Agents are declared in
[`roh/harness/orchestration/agents.conf`](../harness/orchestration/agents.conf):

```text
@base_branch   = main
@remote        = origin
@workspace_dir = .worktrees

hypothesis-agent | agent/hypothesis | Generate and refine research hypotheses
literature-agent | agent/literature | Retrieve related work and build citation graphs
...
```

`@` lines set config; the rest are `name | branch | role` rows. Add an agent
by adding a row — no code change needed.

## The CLI

`roh/harness/orchestration/roh-agents.sh` is the coordinator. It depends only
on `git` and `bash` — `git-sync` itself is optional and used here purely as
the conceptual model.

| Command | Effect |
| --- | --- |
| `roh-agents init` | create a worktree for every registered agent |
| `roh-agents up <agent\|all>` | create one (or all) agent worktree(s) |
| `roh-agents down <agent\|all>` | remove worktree(s); `--force` if dirty |
| `roh-agents sync [--rebase]` | fetch base; report (or rebase) each worktree |
| `roh-agents status` | table of every agent's worktree state |
| `roh-agents list` | print the registry |
| `roh-agents prune [--branches]` | drop stale worktrees (and merged branches) |

### Typical session

```sh
cd roh/harness/orchestration

./roh-agents.sh init        # spin up all six agent worktrees
./roh-agents.sh status      # check worktree / dirty / behind-ahead state

# ... point an agent at .worktrees/<agent>/ and let it work ...

./roh-agents.sh sync --rebase   # rebase clean worktrees onto origin/main
./roh-agents.sh down reviewer-agent   # tear down a single agent
./roh-agents.sh prune --branches      # clean up stale worktrees + merged branches
```

`sync` without `--rebase` is non-destructive: it only fetches and reports
divergence. `down` refuses to remove a dirty worktree unless `--force` is
given. Both guardrails exist so an agent's in-progress work is never silently
discarded.

## Observability hook

Because each agent has its own worktree, per-agent artifacts are naturally
separable — commits, diffs, logs, and metrics for `agent/benchmark` never mix
with `agent/reviewer`. This isolation is what makes ROH's
[trajectory](../trajectories/) and [evidence](../evidence/) layers able to
attribute every claim, citation, and figure to the agent run that produced it.
