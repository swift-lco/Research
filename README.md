# Research

Findings, the reasoning built on them, and the review that keeps both honest.

- **Finding** (evidence): one thing a source says, with its locator and, where possible, the verbatim quote. Nothing beyond the source.
- **Statement** (reasoning): an interpretation, conjecture, hypothesis, correction, review or critique, resting on findings or other statements, each ground marked supports, contradicts, qualifies or context.
- **Analysis**: a person's published work, citing findings and statements.
- **Provenance and review**: who made an item (a person, a person assisted by a model, or an agent; the model by provider, name, generation, variant and identifier) and its review events (checked, agreed, corrected, disputed, retracted, superseded), from which its `Standing` follows.

`Notebook.diagnostics(sources:)` enforces the rules: ids unique, grounds resolve without cycles, an agent's finding quotes its source and passes `QuoteCheck` before anything rests on it, and an analysis cites an agent's statement only after a person has reviewed it. Notebooks decode from JSON through the same invariants.

Tests: `sbm test` (TestFlows, `Tests/`).
