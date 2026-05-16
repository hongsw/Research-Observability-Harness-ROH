# Trajectories

Every research attempt is recorded as a replayable trajectory graph:

```text
research idea -> retrieval -> novelty gap -> hypothesis -> experiment
  -> benchmark -> figure -> draft -> reviewer -> rebuttal
```

| Directory | Contents |
| --- | --- |
| [`successful/`](successful/) | Trajectories that passed verification |
| [`failures/`](failures/) | Failed runs kept for failure learning |
| [`hallucinations/`](hallucinations/) | First-class hallucination events |
| [`reviewer-attacks/`](reviewer-attacks/) | reviewer-agent adversarial probes |

Because each agent runs in its own worktree, trajectory records attribute
every step to the agent run and branch that produced it.
