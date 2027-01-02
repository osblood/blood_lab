# CLI Reference

Every `hlab` subcommand supports `--help` (`hlab COMMAND --help`) and never mutates state when help is requested. Unknown flags exit immediately with status code `2`. Most inspection commands accept `--json` for scripting.

## Standard Hero Service Flags

`hlab` implements the full Hero one-binary lifecycle contract:

<!-- mdbooklet:avoid-break-start -->
| Flag | Description |
|---|---|
| `hlab --server` | Run the 10-domain binary RPC daemon in the foreground. |
| `hlab --start [--screen]` | Start `hlab` under `hero_proc` (or in `screen` when `--screen` is set or `hero_proc` is absent). |
| `hlab --stop` | Stop the running `hlab` daemon cleanly. |
| `hlab --restart` | Stop and start the `hlab` daemon. |
| `hlab --status [--json]` | Check whether `hlab` is running (`0` = running, `3` = stopped). |
| `hlab --health [--json]` | Query the running daemon's health endpoint. |
| `hlab --logs [-n N] [-f]` | Show the last `N` lines (default `200`) of daemon logs, or follow live (`-f`). |
| `hlab --register` | Register `hlab` in `hero_proc` without starting it. |
| `hlab --delete` | Stop `hlab` and remove it from `hero_proc` (binary and data remain). |
| `hlab --list [--json]` | List all running instances of `hlab`. |
| `hlab --version`, `-V` | Print version and commit identity (`--json` supported). |
| `hlab --info [--json]` | Print Hero service metadata. |
| `hlab --meta` | Print carried OSchemas, `happs`, `happs2`, and flows as JSON. |
<!-- mdbooklet:avoid-break-end -->

## Deployments and Lifecycle

<!-- mdbooklet:avoid-break-start -->
| Command | Purpose and Key Options |
|---|---|
| `hlab deployments [NAME]` | List all deployments; with `NAME`, verify every member is installed and healthy (`0` = all well, `3` = issues). |
| `hlab install [NAME...]` | Clone missing repos, build outdated apps, install binaries, start services, and run health checks. Defaults to `workstation`. Options: `-u`/`--pull`, `--no-start`, `--dry-run`. |
| `hlab update [NAME...]` | Pull `poraui` and `blood_lib`, update `hlab` first, then rebuild installed apps with changes. Restarts running services only. Options: `--no-self`, `--dry-run`. |
| `hlab reset [NAME...]` | Remove Blood app binaries and `hero_proc` entries while preserving `hlab`, data, checkouts, skills, and Rust services. Options: `--yes` (required to apply), `--dry-run`. |
<!-- mdbooklet:avoid-break-end -->

<!-- mdbooklet:page-break -->

## Building and Managing Blood Apps

<!-- mdbooklet:avoid-break-start -->
| Command | Purpose and Key Options |
|---|---|
| `hlab build [NAME...\|--all]` | Build Blood repos locally into `target/` (defaults to `.`). `NAME` may be an app, repo, path, or deployment. Options: `--install`, `--start`, `--restart`, `--fast`, `-u`/`--pull`, `--test`, `--release`, `--check`, `--repair` (max 5 AI retries), `--fix` (max 20 AI retries), `--dry-run`, `--list` (`--json`). |
| `hlab make [WORD...] [-k TEXT] [--guard] [--dry-run]` | In a repo with `hlab.toml`: what its Makefile did, by the rules in hlab (`test`, `lint`, `check`, `web`, `pictures`, `install`, ... and its own tasks). Without a word: the list. |
| `hlab apps list [NAME...] [--json]` | Show canonical Blood apps, repos, `hero_proc` states, installed/missing binaries, and legacy names. |
| `hlab apps names` | Print canonical app names, one per line. |
| `hlab apps clean [NAME...] [--dry-run]` | Migrate legacy `hero_proc` names and delete superseded binaries after replacements are installed. |
<!-- mdbooklet:avoid-break-end -->

## Services, Supervisor, and Version Pins

<!-- mdbooklet:avoid-break-start -->
| Command | Purpose and Key Options |
|---|---|
| `hlab services [list]` | List all `hero_proc` services. Options: `--running`, `--failed`, `--json`. |
| `hlab service NAME[,NAME] VERB` | Control one service, a comma-separated list, or a deployment. Verbs (also accepted as `--VERB` or `VERB NAME`): `status` (`--json`), `start`, `stop`, `restart`, `kill`, `logs` (`-n`/`--lines N`, `-f`/`--follow`), `download` (`--no-start`), `update` (`--no-start`). |
| `hlab proc <alive\|status\|list>` | Check `hero_proc` availability (`0` = alive, `3` = stopped), summary counts, or service list (`--json`). |
| `hlab keep list [--json]` | List pinned repositories from `$PATH_VAR/lab/keeps.toml`. |
| `hlab keep set REPO TAG [--note TEXT]` | Pin a repository to a build tag (`build-<12hex>`) or commit SHA. Also accepts `--repo` / `--tag` replacement form. |
| `hlab keep clear REPO` | Remove a version pin by repo or Blood app name. |
<!-- mdbooklet:avoid-break-end -->

## Other Heroes

<!-- mdbooklet:avoid-break-start -->
| Command | Purpose and Key Options |
|---|---|
| `hlab connect 'hero://pair/v1/KEY/SECRET?name=NAME'` | Use an invitation: you become a full admin of that Hero. `hlab LINK` alone does the same. Quote the link, because of the `?`. |
| `hlab connect KEY SECRET` | The same with the key and the secret apart. |
| `hlab connect <init\|list\|forget NAME\|links>` | Make an invitation, list the Heroes you can reach, take one off the list, or let a click on a link open `hnav`. |
<!-- mdbooklet:avoid-break-end -->

`hnav` does the work and takes the same words, so it has to be installed: `hlab service hnav --download`. Afterwards `hnav NAME:SERVICE/HAPP` opens a happ of that Hero.

## Repositories and Forgejo

<!-- mdbooklet:avoid-break-start -->
| Command | Purpose and Key Options |
|---|---|
| `hlab repo list [TEXT] [--json]` | List local checkouts under `$PATH_CODE` (alias `--filter TEXT`). |
| `hlab repo status [NAME] [--json]` | Show branch and dirty marker (`*`) for one or all local checkouts. |
| `hlab repo path NAME [--allow-missing]` | Print the resolved path of a local checkout. |
| `hlab repo coderoot [--json]` | Print `$PATH_CODE`. |
| `hlab repo pull [NAME\|--all]` | Fast-forward pull (`--ff-only`); clones automatically when `ORG/NAME`, Blood app, or unique Forge repo is missing locally. |
| `hlab repo commit [NAME] [MSG] [-m MSG]` | Commit all changes; generates a commit message automatically when omitted. |
| `hlab repo push [NAME\|--all]` | Commit and push (`--all` pushes dirty Forge repos with `poraui` and `blood_lib` first). Options: `-m`/`--message`, `--branch`, `--dry-run`, `--hotfix`, `--force`, `--no-agent`, `--json`. When the Forge has other changes in the same places, an agent (`claude`) solves the conflicts and the merge is committed here, not pushed: look at it, build and test, then push again. It also takes over a merge that was left open and that nobody touched for 10 minutes; a newer one is left alone. |
| `hlab repo branch [BRANCH [NAME]]` | List branches (when omitted) or switch to `BRANCH` carrying local edits (`--force` creates a new branch). |
| `hlab repo branches [NAME] [--json]` | List branches of a repository. |
| `hlab repo clone ORG/NAME \| URL` | Clone a repository into `$PATH_CODE`. |
| `hlab repo find [TEXT]` | Search repositories on Forgejo. Options: `--search TEXT`, `--org ORG`, `--limit N`, `--json`. |
| `hlab repo info [ORG/NAME\|NAME] [--json]` | Show remote Forgejo metadata for a repository. |
| `hlab repo user [--json]` | Show the authenticated Forgejo user (`whoami`). |
| `hlab repo new ORG/NAME` | Create a **private** Forgejo repo and clone it locally. Options: `--public`, `-d`/`--description TEXT`, `--branch NAME`, `--json`. |
| `hlab repo visibility ORG/NAME` | Change visibility with `--private` or `--public --yes` (`--json`). |
| `hlab repo delete ORG/NAME --remote --yes` | Permanently delete a repository on Forgejo. |
<!-- mdbooklet:avoid-break-end -->

## Secrets and Skills

<!-- mdbooklet:avoid-break-start -->
| Command | Purpose and Key Options |
|---|---|
| `hlab secrets status [--json]` | Show `hero_router` secret store lock state and key counts. |
| `hlab secrets list [TEXT] [--json]` | List secret metadata (never values); supports `--filter TEXT`. |
| `hlab secrets show KEY [--json]` | Show scope, version, description, tags, and masked value state. |
| `hlab secrets get KEY` | Print the raw secret value to `stdout` (`FORGE_KEY` overrides `FORGE_TOKEN` for that call). |
| `hlab secrets set KEY [VAL\|-]` | Save a secret (reads from `stdin` when `VAL` is omitted or `-`). Options: `-d`/`--description TEXT`, `--new`. |
| `hlab secrets exists KEY` | Print `true`/`false` with exit code `0` or `1`. |
| `hlab secrets delete KEY` | Remove a secret from the store. |
| `hlab secrets unlock` | Request a one-time browser unlock code from `hero_router`. |
| `hlab skills sync [--dry-run\|--check]` | Install skills from `hero_skills` and `blood_skills` into local Claude and AGY folders (`--json`). |
| `hlab skills check \| validate [--json]` | Validate skill frontmatter and metadata without writing files. |
| `hlab skills list [--json]` | List all discovered skills and descriptions. |
| `hlab skills get NAME [--json] \| show NAME` | Show skill metadata (`get`) or full expanded Markdown body (`show`). |
| `hlab skills find\|search-tag\|search-tech\|search-purpose QUERY` | Search skills by text, tag, technology, or purpose (`--json`). |
<!-- mdbooklet:avoid-break-end -->

## Environment, Audits, and Agents

<!-- mdbooklet:avoid-break-start -->
| Command | Purpose and Key Options |
|---|---|
| `hlab init [--dry-run]` | Create Hero directories, check `hero_proc` and `hero_router`, sync skills, and clean legacy app names. |
| `hlab path [--shell bash\|zsh\|sh\|json]` | Emit canonical Hero path exports for shell `eval`. |
| `hlab cd [QUERY]` | Print the best matching checkout directory under `$PATH_CODE` (or `$PATH_CODE` when omitted). |
| `hlab tools infocheck [NAME\|PATH\|.] [--json]` | Audit repository manifest (`hero_repo.toml`) and structure compliance. |
| `hlab agent --claude\|--kimi\|--agy` | Show the numbered models of that agent, the same numbers as in `lab`. |
| `hlab agent --claude\|--kimi\|--agy --model NUMBER` | Start that model (`--mcp forge,browser`, `--repo NAME`, `--dir DIR`, `'TASK'`, `[ARGS...]`). In your shell: `a NUMBER`, `k NUMBER`, `g NUMBER`. `--profile` is only in `lab`. |
| `hlab agent [--claude\|--kimi\|--agy] [ARGS...]` | Launch an AI coding CLI as it starts by itself (`--repo NAME`, `--dir DIR`, `-- [ARGS...]`). |
| `hlab agent --kimi --sync` | Write the configs of the numbers of `kimi` again. Each start does that too. |
<!-- mdbooklet:avoid-break-end -->

## Exit Codes and Environment Variables

<!-- mdbooklet:avoid-break-start -->
| Exit Code | Meaning |
|---|---|
| `0` | Success (or service running / secret exists / deployment all well). |
| `1` | Runtime failure, build error, validation issue, or missing item (`secrets exists`, `cd`). |
| `2` | Usage error (unknown command or flag, missing required argument, or missing `--yes` on `reset`). |
| `3` | Service stopped, `hero_proc` unreachable, or deployment member not well. |
<!-- mdbooklet:avoid-break-end -->

Key environment variables respected and exported by `hlab path`:

- `PATH_ROOT` (default `~/hero`) — root of all Hero folders.
- `PATH_CODE` (default `$PATH_ROOT/code`) — local Git checkouts.
- `PATH_BUILD` (default `$PATH_ROOT/build`) — build cache and temporary artifacts.
- `PATH_VAR` (default `$PATH_ROOT/var`) — persistent service state, `keeps.toml`, and install stamps.
- `PATH_SOCKETS` (default `$PATH_VAR/sockets`) — Unix domain sockets for `hero_proc`, `hero_router`, and services.
- `PATH_BIN` (default `$PATH_ROOT/bin`) — installed Hero and Blood binaries.
- `PATH_CFG` (default `$PATH_ROOT/cfg`) — workstation configuration files.
- `FORGE_KEY` — optional one-call environment override for `FORGE_TOKEN`.
