# Research-Observability-Harness-ROH

**Research Observability Harness (ROH)** — Observability-Native Preprint
Generation with Self-Evolving Agent Harnesses.

ROH treats scientific writing as an observable systems-engineering problem:
every hypothesis, citation, experiment, and review is traceable, replayable,
and verifiable. See [`CLAUDE.md`](CLAUDE.md) for the full vision.

## Repository layout

```text
roh/
├── agents/        # research agents — one isolated git worktree each
├── harness/       # runtime, orchestration, observability, verification, evolution
├── trajectories/  # replayable research-attempt records
├── evidence/      # provenance store: papers, datasets, benchmarks, figures
├── outputs/       # generated preprints, slides, posters
├── evaluations/   # benchmarks that score the harness itself
├── memory/        # long-term research memory and knowledge graph
└── docs/          # design docs
```

Each directory has a `README.md` describing its role.

## Parallel agents via git worktrees

ROH runs multiple AI agents concurrently. To stop them from clobbering each
other's files, every agent gets an **isolated git worktree on its own
feature branch** — git worktrees used as agent runtimes, inspired by
[`entireio/git-sync`](https://github.com/entireio/git-sync).

```text
Git           ->  repository state layer
git worktree  ->  parallel workspace isolation
roh-agents    ->  agent workspace coordination layer
```

### Quickstart

```sh
cd roh/harness/orchestration

./roh-agents.sh init        # create a worktree for every registered agent
./roh-agents.sh status      # show worktree / dirty / behind-ahead state
./roh-agents.sh sync        # fetch base, report divergence (--rebase to rebase)
./roh-agents.sh down all    # tear worktrees down
./roh-agents.sh prune       # clean up stale worktree metadata
```

Agents are declared in
[`roh/harness/orchestration/agents.conf`](roh/harness/orchestration/agents.conf);
the coordinator depends only on `git` and `bash`. Full design:
[`roh/docs/git-sync-worktrees.md`](roh/docs/git-sync-worktrees.md).
