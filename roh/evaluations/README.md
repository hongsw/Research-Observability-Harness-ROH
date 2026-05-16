# Evaluations

Benchmarks that score the harness itself — ROH measures its own reliability.

| Directory | Measures |
| --- | --- |
| [`citation-validity/`](citation-validity/) | Rate of real vs. fabricated citations |
| [`novelty-detection/`](novelty-detection/) | Quality of novelty-gap extraction |
| [`reproducibility/`](reproducibility/) | Whether reported results reproduce |
| [`reviewer-simulation/`](reviewer-simulation/) | Reviewer-agent attack coverage |

Evaluation outcomes feed the [`evolution`](../harness/evolution/) layer, which
mutates the harness toward better scores.
