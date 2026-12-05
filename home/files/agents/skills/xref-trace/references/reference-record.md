# Reference records

A reference record describes one edge discovered between an artifact and
another artifact. The scanner emits records; the planner groups them by
canonical node and decides whether to expand them.

## Fields

| Field | Required | Meaning |
|---|---|---|
| `kind` | yes | Artifact type: `git-repo`, `go-module`, `terraform-provider`, `terraform-module`, `npm-package`, `helm-chart`, `container-image`, `archive`, `url`, `path` |
| `identifier` | yes | Canonical artifact identity within its kind |
| `constraint` | no | Requested version, tag, digest, branch, or selector |
| `resolved` | no | Concrete version or commit after resolution |
| `source` | yes | `{ "path": "<root-relative>", "line": <number> }` or a reproducible command location |
| `parent` | yes | Canonical node key of the referrer, or `root` |
| `metadata` | no | Kind-specific evidence: manifest section, submodule path, resolver output, `localPath`, `status` |
| `status` | no | `unclassified`, `expand`, `terminal`, `needs-resolution`, `blocked` |
| `reason` | no | Why the planner chose the status |

`status` is assigned by the planner, not the scanner. The scanner must not
decide that a reference is irrelevant.

## Canonical identity

The planner uses two keys:

- **node key**: `<kind>|<identifier>` — the artifact being explained;
- **edge key**: `<kind>|<identifier>|<constraint or empty>` — one requested
  version of that artifact.

Two different constraints for the same node remain separate edges but become
one analysis target unless the profile asks for per-version analysis.

Normalization rules:

- Git URLs: strip `git+`, convert `git@host:owner/repo` to `host/owner/repo`,
  strip a trailing `.git`, and strip `/tree/<ref>/<path>` into metadata.
- Terraform providers: a source without a registry host becomes
  `registry.terraform.io/<source>`.
- Go modules: keep the module path as written; a `replace` to a local path
  becomes `kind: "path"`.
- Container images: keep the registry and repository; keep the tag or digest in
  `constraint`.
- Helm charts: use `<repository>/<name>` when a repository is present;
  otherwise use `<name>`.

## Status meanings

| Status | Meaning | Next action |
|---|---|---|
| `unclassified` | Scanner output before policy | Planner classifies |
| `expand` | Analyze this artifact and discover its references | Create an analysis node |
| `terminal` | Boundary of the trace | Record and include in synthesis |
| `needs-resolution` | Expandable but no local artifact | Resolve separately, then re-plan |
| `blocked` | Authorization, secret, or network prevents resolution | Record the command and error; do not infer |

`terminal` is a successful outcome. `blocked` and `needs-resolution` are
coverage facts, not failures to hide.

## Evidence

Every edge must be reproducible. A record is invalid when its `source` cannot
be reopened and checked. For generated or dynamic references, put the command
and its output path in `metadata.evidence` and quote the relevant line in the
analysis report.

## Secrets

Do not include tokens, credentials, private keys, or `.env` values in a
record. If a URL carries a token, replace the token with `<redacted>` and record
the fact in `metadata.redacted`.
