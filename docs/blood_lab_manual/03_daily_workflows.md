# Daily Workstation Workflows

Each Blood Lab workflow can be performed either from the terminal with `hlab` or interactively in `hnav`. In the UI, quick read/write actions apply immediately, while long-running operations launch as background `hero_proc` jobs tracked on the **Tasks** tab.

## Managing Deployments and Upgrades

A deployment is a named, cumulative bundle of Hero services and Blood apps (`minimal` → `core` → `workstation` → `developer`). Open the **Deployments** tab to switch between sets, inspect member wellness (`well`, `not here`, or error details), and trigger installs, downloads, updates, or resets.

<!-- mdbooklet:image width="100%" align="center" caption="The Deployments tab in hnav displaying member wellness across the workstation deployment (13 cumulative members across minimal, core, and workstation)." -->
![Blood Lab Deployments tab in hnav](./img/02_deployments.png)

<!-- mdbooklet:keep-next -->
Common deployment commands:

```bash
# Check every member of a deployment (exit 0 when all are well, 3 otherwise)
hlab deployments workstation

# Download prebuilt binaries from the build master and start them (no local compile)
hlab service workstation --download

# Wait for the build master to finish the latest commits, then download and restart
hlab service core --update

# Pull and rebuild only installed Blood apps whose source or libs changed (hlab first)
hlab update

# Preview removing all Blood apps except hlab (data, checkouts, and Rust services stay)
hlab reset
hlab reset workstation --yes
```

> **Where the built apps come from:** `hlab` downloads from the build master at `https://builds.twin.tf`, without an account. `HERO_BUILDS_URL` in the environment names another one. To see or start builds, use `hbuildmaster` on the machine of the build master, or its app: `hnav NAME:blood_buildmaster/builds`.

> **Reset safety:** Running `hlab reset` without `--yes` performs a preview only and exits with code `2`. In the UI, resetting requires typing the deployment or confirmation name explicitly. Your data in `$PATH_VAR`, Git checkouts in `$PATH_CODE`, skills, `hlab`, and Rust services are never deleted.

## Supervising Services and Pinning Versions

The **Services** tab mirrors `hero_proc` in real time. Use the top filter pills (**All**, **Running**, **Stopped**, **Failed**) or the search box to locate any service, then click **Start**, **Restart**, **Stop**, **Kill**, **Log**, or **Keep**.

```bash
# List all services or filter by state
hlab services
hlab services --running
hlab services --failed

# Control a single service, comma-separated list, or an entire deployment
hlab service hdocs,hcode restart
hlab service core status
hlab service hdocs logs --lines 100 --follow

# Pin a repository in $PATH_VAR/lab/keeps.toml so updates skip it
hlab keep set blood_doc_generator build-a1b2c3d4e5f6 --note "Testing release candidate"
hlab keep list
hlab keep clear hdocs
```

Both `hlab` and Rust `lab` share the exact same `$PATH_VAR/lab/keeps.toml` file. Any pinned repository is skipped by `hlab install`, `hlab update`, `hlab service --download`, and `hlab build --install`.

## Building, Testing, and Repairing Blood Apps

Use the **Build** tab to compile one or more Blood applications locally on your machine. Select target apps from the checklist (or enter a deployment name such as `core`), choose the post-build action (**Build only**, **Install**, **Install and start**, or **Install and restart**), toggle switches for pulling, tests, optimization, or check-only validation, and click **Build**.

<!-- mdbooklet:image width="100%" align="center" caption="The Build tab in hnav showing build target selection, post-build actions, AI repair mode selector, option switches, and the Blood app targets. The picture is from a version that knew 19 apps." -->
![Blood Lab Build tab in hnav](./img/03_build.png)

Everyday build patterns from the CLI:

```bash
# Build the current checkout into target/ only (changes nothing in ~/hero/bin)
hlab build

# Run types, lint, and tests without producing a binary
hlab build hdocs --check

# Pull latest, run unit tests, install to ~/hero/bin, and restart if running
hlab build hcode --pull --test --restart

# Fast restart (kills the running daemon before starting the newly installed binary)
hlab build hcode --restart --fast

# Build all apps in a deployment or every known Blood app
hlab build core --install
hlab build --all --test

# Allow an AI agent to diagnose and repair a broken build automatically (nothing committed)
hlab build hboard --repair     # up to 5 automated repair attempts
hlab build hboard --fix        # up to 20 automated repair attempts
```

When `--repair` or `--fix` fixes a failing build or test, `hlab` leaves the edits uncommitted so you can review them with `git diff` before committing.

## A Repo With `hlab.toml`: No Rules in the Makefile

A repo can say in one small file, `hlab.toml`, which programs it has. Then `hlab` builds it itself, without `make`, with rules that stand once in `hlab` and are tested there. Repos without that file go on with their Makefile.

```toml
[[program]]
name = "hphoto"
dir  = "server"

[[program]]
name = "hphoto_ui"
dir  = "ui"
kind = "window"        # server (the usual one), window, or web

[pictures]
program = "hphoto_ui"
scenes  = ["menu", "blend", "editor"]

[[task]]               # what only this repo does
name  = "take-over"
line  = "Put it in the place of the Rust service"
after = ["release"]
run   = [["scripts/place.sh", "take"]]
```

`hlab build` and all its options work as before. What else a Makefile did is `hlab make WORD`:

```bash
hlab make                      # what this repo can do
hlab make check                # generated code, lint, tests and types
hlab make test lib/happ -k red # one package, and only tests with "red" in the name
hlab make web                  # the program for a browser
hlab make pictures             # each scene, light and dark, and whether they are good
hlab make install --dry-run    # the commands, in order, and nothing is done
```

| In `hlab.toml` | |
|---|---|
| `[[program]]` | `name` and `dir`, the folder of its package. `kind`. `root`: the package with `main`, when it is another. `contract`: its folder in `services/`, when there are more. `script`: for `web`, what makes `target/web/ui` |
| `[pictures]` | `program`, `scenes`, `size` (1280x820), and `strips`: scenes that move |
| `[[task]]` | `name`, `line`, `run`: programs with their arguments, and `after`: what of hlab comes first |
| `guard` | `true`: the tests are those of its own packages, with `blood test --guard`. Otherwise all tests, those of the shared libraries too |
| `lint` | `"errors"`: advice of the linter is counted and does not fail |

A word that `hlab.toml` cannot have is refused, so a typo does not make a program disappear. The schemas, the libraries in `lib.own`, the books in `docs/` and `integration_test/run.sh` are found by themselves. It is `hlab make check` and not `hlab check`, because `check`, `test` and `do` are commands of the Rust `lab`.

Three repos have it today: `blood_photo`, `blood_navigator` and `blood_system_sal`. Their Makefiles are still there, because the build farm calls `make`.

## Managing Installed Blood Apps and Legacy Cleanup

The **Apps** tab tracks all 22 canonical Blood applications (`hoschema`, `hlab`, `hfoundry`, `hnav`, `hoffice`, `hbiz`, `hcommunicator`, `hplanner`, `hcode`, `hboard`, `hpub`, `hdocs`, `hagent`, `hbuildmaster`, plus standby services `hreflex`, `hproc`, `hsal`, `hindex`, `hembed`, `hproxy`, `hrouter`, and `hbuilder`). Each row shows its repository, live `hero_proc` state, installed binaries, and one-click **Update**, **Download**, and **Start/Restart** buttons.

<!-- mdbooklet:image width="100%" align="center" caption="The Apps tab in hnav listing the Blood applications, their running states, installed binaries, and legacy cleanup controls. The picture is from a version that knew 19 apps." -->
![Blood Lab Apps tab in hnav](./img/04_apps.png)

When Blood applications graduate from legacy binary or service names (for example `hboard_server` → `hboard`, or `hdocs2` → `hdocs`), clean them up safely without touching user data:

```bash
hlab apps list                  # inspect installed, missing, and legacy binaries
hlab apps clean --dry-run       # preview what old binaries and hero_proc entries would go
hlab apps clean                 # remove obsolete names once canonical binaries are in place
```

`hlab apps clean` refuses to delete an old binary if its replacement is not installed yet or if the old binary is still actively executing.

## Working with Git Checkouts and Forge Repositories

The **Repos** tab gives you instant visibility over every Git checkout under `$PATH_CODE` and lets you switch to **On the Forge** to search remote Forgejo organizations and repositories. Filter checkouts by branch (`development`, `main`) or working-tree state (`changes`, `clean`), pull all repositories, or push every dirty Blood repository in dependency order.

<!-- mdbooklet:image width="100%" align="center" caption="The Repos tab in hnav scanning local checkouts in $PATH_CODE, showing branch names, clean/changes status badges, and Pull/Open actions." -->
![Blood Lab Repos tab in hnav](./img/05_repos.png)

Everyday repository workflows from the CLI:

```bash
# Inspect local checkouts and working-tree status
hlab repo list blood
hlab repo status

# Fast-forward pull one repo (or clone automatically if missing on disk)
hlab repo pull hdocs
hlab repo pull --all

# Commit and push (omitting -m generates a commit message automatically)
hlab repo commit . -m "Document daily workflows"
hlab repo push . -m "Update Blood Lab manual"

# Push all dirty Forge checkouts in safe build-farm order (poraui, then blood_lib, then apps)
hlab repo push --all --dry-run
hlab repo push --all

# Switch branches while carrying uncommitted local work cleanly
hlab repo branches
hlab repo branch feature/manual-update

# Search, inspect, create (private by default), or manage Forgejo repositories
hlab repo find blood --org blood_code
hlab repo info blood_code/blood_lab
hlab repo new blood_code/my_new_tool -d "Helper utility"
hlab repo visibility blood_code/my_new_tool --public --yes
hlab repo delete blood_code/my_new_tool --remote --yes
```

> **Dependency-aware `push --all`:** Because the build farm compiles Blood apps against the latest `poraui` and `blood_lib`, `hlab repo push --all` always pushes `poraui` and `blood_lib` first and halts downstream Blood pushes if either library fails to push.

## Syncing and Searching AI Skills

The **Skills** tab aggregates every skill from `$PATH_CODE/hero_skills` and `$PATH_CODE/blood_skills`, validates frontmatter and metadata, and installs them into your local Claude and Antigravity skill directories. Use the **Find by** filter (**Everything**, **Text**, **Tag**, **Technology**, **Purpose**) and click **Read** to inspect the full rendered skill document with includes expanded.

<!-- mdbooklet:image width="100%" align="center" caption="The Skills tab in hnav displaying 109 validated skills across blood_skills and hero_skills with multi-facet search and one-click sync." -->
![Blood Lab Skills tab in hnav](./img/06_skills.png)

From the CLI:

```bash
hlab skills check                 # validate all skills without writing files
hlab skills validate              # print every schema or metadata issue
hlab skills sync --dry-run        # preview sync into Claude and AGY directories
hlab skills sync                  # install skills and prune stale entries
hlab skills find oschema          # search by name or description
hlab skills search-tag build      # filter by exact tag
hlab skills search-tech blood     # filter by technology
hlab skills show blood_apps       # print full skill text with includes expanded
```

## Managing Encrypted Secrets

Blood Lab talks directly to `hero_router`'s encrypted secrets store over `rpc.sock`. The **Secrets** tab summarizes total keys, shared keys, and lock state, while displaying only metadata (`set` vs. `empty`, scope, description, tags) until you explicitly click **Show** on a single row.

<!-- mdbooklet:image width="100%" align="center" caption="The Secrets tab in hnav showing encrypted store status, key counts, and masked metadata rows without exposing secret values." -->
![Blood Lab Secrets tab in hnav](./img/07_secrets.png)

Best practices for managing secrets from the CLI:

```bash
# Inspect store status and search key names (never prints values)
hlab secrets status
hlab secrets list ANTHROPIC
hlab secrets show ANTHROPIC_API_KEY

# Always pipe secret values via stdin so they never enter shell history or ps output
printf %s "$NEW_API_KEY" | hlab secrets set MY_API_KEY --description "Staging key"

# Pass --new if creating a key whose name intentionally resembles an existing key
printf %s "$TOKEN" | hlab secrets set MY_API_KEY_V2 --new

# Retrieve a raw value for a script or check existence (exit 0 = exists, 1 = missing)
hlab secrets exists MY_API_KEY
TOKEN="$(hlab secrets get MY_API_KEY)"

# Generate a one-time unlock code for browser access to the secret store
hlab secrets unlock
```

Blood Lab also provides an internal `hlab git-credential get` helper that supplies `FORGE_TOKEN` over HTTPS solely to your configured Forgejo host, keeping tokens out of Git URLs and process arguments.

## Repository Audits, AI Agents, and Background Tasks

Three additional tabs complete the daily developer loop:

- **Tools (`hlab tools infocheck [NAME|PATH]`):** Audits a repository's `hero_repo.toml` manifest, service declarations, and layout compliance, printing passed checks or actionable issues (supports `--json` for CI).
- **System (`hlab init`, `hlab path`, `hlab cd`, `hlab agent`):** Displays the installed `hlab` version, Git commit, Blood compiler version, canonical folder paths, and copyable shell export snippets (`bash`, `zsh`, `sh`, `json`). Because AI coding agents require an interactive terminal, launch them directly via `hlab agent [--claude|--kimi|--agy] [--repo NAME|--dir DIR] [ARGS...]`, or copy the generated command from the System tab.
- **Tasks (`blood_lab.tasks`):** Every long-running operation triggered in the UI—builds, installs, updates, downloads, resets, clones, and pushes—runs as a supervised `hero_proc` job. You can close the window, restart Navigator, or even upgrade `hlab` itself while a task runs; reopening the **Tasks** tab reconnects to the live log stream and lets you stop running jobs or clear completed history.

<!-- mdbooklet:page-break -->
