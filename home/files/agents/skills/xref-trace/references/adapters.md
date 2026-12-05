# Adapters

An adapter discovers references of one kind. `scan-references.mjs` implements
the static adapters below. The planner and the analysis nodes own resolution
and expansion; the scanner never clones or installs.

| Kind | Source adapter | Resolution | Default expansion |
|---|---|---|---|
| `git-repo` | `.gitmodules`, `flake.lock`, manifest URLs, Markdown links | `gh repo clone <id> <dir> -- --depth=1`, or `git clone --depth=1` | expand when the profile asks |
| `go-module` | `go.mod` `require` and `replace` | `go mod download <module>@<version>`; locate under `go env GOMODCACHE` | expand when source is needed |
| `terraform-provider` | `.tf` `required_providers` | registry metadata or `terraform providers schema -json` | usually terminal |
| `terraform-module` | `.tf` `module` blocks | registry, Git URL, or local path | expand when the profile asks |
| `npm-package` | `package.json` dependency sections | `npm pack <name>@<version>` if source is needed | usually terminal |
| `helm-chart` | `Chart.yaml` `dependencies` | `helm pull <repo>/<chart> --version <v> --untar` | expand when the profile asks |
| `container-image` | `Dockerfile` `FROM` and `COPY --from` | `docker buildx imagetools inspect` or registry API | usually terminal; source is a separate edge |
| `archive` | `flake.lock` tarball nodes, explicit URLs | download and unpack only when authorized | usually terminal |
| `url` | Markdown links when docs scanning is enabled | `curl -fsSL` only when authorized | usually terminal |
| `path` | local module or replace targets | read in place | terminal unless it leaves the root |

## Adapter rules

- An adapter emits raw references. It does not decide relevance.
- An adapter must attach a root-relative `source.path` and a line number.
- An adapter must not read excluded paths, secrets, or binary files.
- An adapter that cannot parse a file emits a warning; it does not fail the
  whole scan.
- A generated or computed reference gets `metadata.evidence` naming the command
  that produced it.

## Resolution commands are a separate phase

The scanner only reads text. Resolution may clone, download, unpack, or contact
a registry, so it needs explicit authorization. Resolve each canonical target
once, and record:

- the exact command;
- the resolved version or commit;
- the local path;
- the exit status;
- any credential or network limitation.

Do not run resolution inside parallel analysis nodes. That causes duplicate
downloads, competing writes, and repeated permission prompts.

## Adding an adapter

Add an adapter when a reference source is stable and its records can be
normalized into the schema in `reference-record.md`. Keep the adapter small:

1. Detect the file or manifest.
2. Extract references with line numbers.
3. Normalize the identifier.
4. Return records.
5. Add a fixture and a scanner check.

Do not add a package manager, a full language parser, or a network client to
the scanner. Those belong to resolution or analysis.
