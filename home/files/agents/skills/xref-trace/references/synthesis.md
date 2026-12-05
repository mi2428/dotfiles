# Synthesis and verification

The synthesis node turns the reference graph into an explanation. It reads the
bounded reports and `references.json`, never the raw source of every artifact.

## Report sections

Use these sections unless the profile replaces them:

1. **Scope** — root identity, revision, profile, depth, and date.
2. **Reference graph** — nodes, edges, evidence, and a compact topology.
3. **Runtime and deployment** — how the system is built, deployed, and reached.
4. **Control and data flows** — request paths, state, and ownership boundaries.
5. **Trust boundaries and identity** — who authenticates to what, and where
   privilege changes.
6. **Failure domains and version skew** — shared dependencies, single points,
   and incompatible versions.
7. **Terminal, blocked, and unresolved** — every boundary and every gap, with
   the reason.
8. **Unknowns and coverage limits** — what was not inspected, sampled, or
   intentionally excluded.

A profile may add domain lenses, but it must not remove the evidence and
coverage sections.

## Evidence rules

- Every architectural claim cites a report path or a file location.
- Every node and edge in `references.json` is represented in the report or
  listed in the exclusions with a reason.
- A claim that cannot be traced to an observation is marked as an inference or
  removed.
- Version numbers are the resolved values, not the requested constraints.
- Do not quote secrets or credential material.

## Verification

The verification node is a separate child with fresh context. It checks:

1. `xref-graph.md` exists and is non-empty.
2. Every node and edge in `references.json` appears in the graph section or in
   the explicit exclusions.
3. Every architectural claim has a citation that resolves to an existing
   report/file location.
4. Terminal and blocked references have reasons.
5. No secret-looking value appears in the report.
6. The report states its coverage limits and does not claim completeness beyond
   the observed depth.

A failed check is a FAIL, not a warning. Return the failed item and the exact
location so the synthesis node can be retried or amended.

## Presentation handoff

After verification, return:

- the report path;
- the graph counts (nodes, edges, terminal, blocked, unresolved);
- the three most consequential findings;
- the main unknowns.

The main session may then invoke `showme` or another presentation surface. Do
not add presentation to the synthesis DAG.
