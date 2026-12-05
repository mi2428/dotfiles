# Traversal

The trace is a breadth-first traversal of a directed graph. The graph is
discovered as it is analyzed, so the number of waves is not known in advance.

## Phases

1. **Scan.** Read the root and emit `references.json`. Do not clone, download,
   or install anything.
2. **Classify.** Apply the profile's `expand`, `terminal`, `maxDepth`, and
   `maxReferences` rules. The result is a plan, not a run.
3. **Resolve.** For each `needs-resolution` reference, resolve the canonical
   target once. Record `resolved`, `metadata.localPath`, or `blocked`.
4. **Analyze wave.** One node per expandable target, or one node per batch when
   the wave exceeds `maxNodesPerWave`. Each node writes a bounded report and
   lists the outward references it found.
5. **Merge.** Add the reports' outward references to the graph. Deduplicate by
   node key and edge key. The same target reached by two parents is analyzed
   once; both edges remain.
6. **Repeat** from step 2 until a stop rule fires.
7. **Synthesize and verify.** One synthesis node reads all reports; one
   verification node checks the graph against the report.

## Stop rules

Stop when any condition holds:

- `maxDepth` is reached;
- `maxReferences` is reached;
- the latest wave added no new canonical references;
- every remaining reference is `terminal` or `blocked`;
- the user explicitly limited the scope.

When a limit is hit, record it in the report. A trace that stops because of a
limit is not the same as a trace that found no more references.

## Deduplication and cycles

- Deduplicate by canonical node key and edge key.
- Keep every distinct edge; a node can have multiple parents.
- A reference back to a node already on the current path is a cycle. Record it
  as an edge with `metadata.cycle: true` and do not recurse.
- A reference to a node analyzed in an earlier wave reuses the existing report.

## Parallelism

- Independent references in one wave run in parallel.
- The synthesis node is a barrier: it starts only after every wave that feeds it
  has settled.
- Resolution is also parallelizable, but a canonical target must be resolved
  once. Use a per-target claim or a main-session resolution pass.
- Respect per-kind limits: registry rate limits, clone concurrency, and the
  mass-ulw slot limit. Width costs queue time, not correctness.
- A wave that exceeds `maxNodesPerWave` is batched, not truncated. Batching
  reduces parallelism; it does not reduce coverage.

## Reports

Each analysis node writes one bounded report. The report must contain:

- identity and resolved version;
- the local path or URL actually inspected;
- entrypoints and major components;
- outward references in a table with kind, identifier, constraint, and
  evidence;
- unknowns and surfaces not inspected;
- the exact verification command and its result.

A report that only restates the prompt is not a result. A report that claims an
outward reference without a file location or command output is a FAIL.

## Failure and recovery

- A failed node blocks only its dependents.
- Retry a failed node in place; amend the plan when the classification or prompt
  was wrong.
- A `blocked` reference stays in the graph even when its subtree is unknown.
- A missing or empty report fails verification; do not synthesize around it.
