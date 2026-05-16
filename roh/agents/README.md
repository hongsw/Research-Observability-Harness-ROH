# Agent Layer

Each agent owns a narrow research responsibility and runs in an isolated git
worktree on its own `agent/*` branch. Worktrees are created and managed by
[`roh-agents.sh`](../harness/orchestration/roh-agents.sh); see
[git-sync-worktrees.md](../docs/git-sync-worktrees.md).

| Agent | Branch | Responsibility |
| --- | --- | --- |
| [hypothesis-agent](hypothesis-agent/) | `agent/hypothesis` | Generate and refine research hypotheses |
| [literature-agent](literature-agent/) | `agent/literature` | Retrieve related work, build citation graphs |
| [citation-agent](citation-agent/) | `agent/citation` | Verify citations, bind claims to evidence |
| [benchmark-agent](benchmark-agent/) | `agent/benchmark` | Run benchmark experiments, collect metrics |
| [reviewer-agent](reviewer-agent/) | `agent/reviewer` | Adversarial reviewer simulation |
| [rebuttal-agent](rebuttal-agent/) | `agent/rebuttal` | Refine drafts from reviewer feedback |

The full ROH vision (see [CLAUDE.md](../../CLAUDE.md)) also names
novelty-gap, experiment, latex, figure, and methodology agents. Add any of
them by appending a row to
[`agents.conf`](../harness/orchestration/agents.conf) and creating its
directory here.
