## Keep tracked files free of host-specific and environment-specific state

Files written into a repository outlive this machine and this environment.
Never mention or encode environment-specific state in a tracked file.
That includes machine facts (home-directory paths, checkout locations, external drives, hostnames, usernames, device names, the layout of the machine an agent happens to be on) and organization or project facts (private GitHub organizations, private repositories, customers, employers, internal product names, internal project names, internal endpoints, ticket identifiers).

- Refer to another project by its name and by the interface it installs (a command on `PATH`, an environment variable the operator sets, a flake input), never by the path it was cloned to.
- Add no sample value, default, comment, example, or test that reveals the author's machine or environment: no checkout paths, mount points, usernames, LAN addresses, private organization names, or private repository names. Use neutral placeholders or read the value from the environment.
- Never name a private GitHub organization, private repository, customer, employer, or internal project in a tracked file. This covers prose, comments, docstrings, `--help` output, tests, fixtures, and commit messages.
- Every command and SKILL example MUST be generalized. Usage blocks, `--help` epilogues, README snippets, and `SKILL.md` examples use neutral placeholders such as `acme`, `example-org`, `owner/name`, `<project>`, and `<host>`, never a real organization, repository, project, host, or path from a private environment.
- When a real internal name is needed to explain a behavior, state the class of thing (a private organization, an internal service) and show the placeholder form. A value that must stay real is read from the environment at runtime, never written into the file.
- Endpoints the project must actually contact stay in one configuration location; never copy them into comments, documentation, or tests.
- Secrets and machine-specific settings belong in untracked local files.
- Treat a real private name in a tracked file as a defect, not as documentation. A clearer example never justifies exposing one.
