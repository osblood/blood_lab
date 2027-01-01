# blood_lab (`hlab`)

`blood_lab` (`hlab`) is the ground-up recreation of the Hero workstation tool (`lab`) in **Blood `0.0.29`**, including a single-binary CLI, an `rpc_bin.sock` server with ten domains (`--server`), and a native GPU window `hlab_ui` built with **PoraUI (`poraui.*`)**. Two programs: `hlab` (server and CLI, no window code) and `hlab_ui` (window only).

## Quick Install

The script downloads `hlab` from the build master, and `hlab` downloads the rest and starts it: `hlab service workstation --download`. It needs `curl` and `screen`; no compiler, no code, no login.

```bash
curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash
```

With `| bash -s -- NAME...` it installs another deployment or some apps, with `--only-hlab` only `hlab`. Also: `--branch NAME`, `--no-start`, `--dry-run`.

**To change the code**, use `| bash -s -- --build`: it gets Blood `0.0.29` and the repos, builds `hlab` here, and ends with `hlab install`. It does so by itself where there is no built `hlab`: on Linux on arm64. A Mac with an Intel processor does not work: there is no Blood for it. `--pull` and `--force` imply it; `--force` puts local work aside (in `git stash`, or on a branch) and takes the state of the Forge. It can be run again at any time.

## Deployments

A deployment is a named set of apps, in `packages/build/deployments.blood`. Each has all of the one before it.

| Deployment | Has |
| :--- | :--- |
| `minimal` | `hrouter` |
| `core` | `hreflex`, `hfoundry`, `hcode`, `hdocs`, `hoffice`, `hagent`, `hnav` |
| `workstation`, the usual one | `hcommunicator`, `hplanner`, `hbiz`, `hboard`, `hpub` |
| `developer`, or `all` | `hoschema`, `hbuildmaster`, `ui_tools`, `skills`, `hproc`, `hsal`, `hindex`, `hembed`, `hproxy`, `hbuilder` |

`hrouter` is the router in Blood. A Hero that has the one in Rust keeps it until `make take-over` in `blood_router`. `hreflex` answers as the service `hero_reflex`; a Hero that still has a program of that name keeps it until `make take-over` in `blood_reflex`. `hproc`, `hsal`, `hindex`, `hembed`, `hproxy` and `hbuilder`, the Blood versions of services in Rust, are installed beside them and not started. The deployments of servers are in `lab`.

## Build & Install from a Local Checkout

```bash
make check          # libs, oschema gen-check, blood check, unit + PoraUI Harness tests
make install        # builds & installs ~/hero/bin/hlab and hlab_ui
```

## Command Surface

`hlab` has the words of `lab`, for Blood repos: the same word does the same thing, and each step has to be asked for. `hlab COMMAND --help` says all of a command and never does anything. An option that is not known is an error (exit code 2). What only `lab` has, `hlab` says so.

| Command | What it does |
| :--- | :--- |
| `hlab build [NAME...\|--all] [--install\|--start\|--restart [--fast]] [-u\|--pull] [--test] [--release] [--check] [--repair\|--fix] [--dry-run]` | Build Blood repos (`hnav`, `hboard`, a repo name, or `.`). Alone it only builds in `target/`. `--repair` lets an AI agent mend what does not build |
| `hlab deployments [NAME]` | The deployments; with a NAME: is all of it here, and well? |
| `hlab install [NAME...] [--pull] [--no-start] [--dry-run]` | Get, build, install and start a deployment or apps: only what is missing or old |
| `hlab update [NAME...] [--dry-run]` | Bring what is installed up to date, `hlab` first. Starts nothing that does not run |
| `hlab reset [NAME...] [--yes] [--dry-run]` | Take all apps away but `hlab`. Data, checkouts and Rust services stay. Without `--yes` it only shows |
| `hlab service NAME[,NAME] <--download\|--update> [--no-start]` | Get the built programs of a deployment or an app from the build master, and start them. Nothing is built here. `--update` waits for the build of the last commit |
| `hlab service NAME[,NAME] <status\|start\|stop\|restart\|kill\|logs>` | One service of `hero_proc`, or all of a deployment; also `--VERB` and `VERB NAME`. `logs` takes `--lines N` and `--follow` |
| `hlab services [--running\|--failed] [--json]` | All services |
| `hlab repo <list\|status\|path\|coderoot\|pull\|commit\|push\|branch\|branches\|clone\|find\|info\|user\|new\|delete>` | Checkouts and the Forge. `branch BRANCH [NAME]` goes to a branch, `push --all` pushes every checkout of our Forge, `blood_lib` first. Without `-m` a model writes the message, or else the list of files does |
| `hlab secrets <status\|list\|get\|show\|set\|delete\|exists\|unlock>` | The encrypted secrets of `hero_router` |
| `hlab skills <sync\|check\|validate\|list\|get\|show\|find\|search-*>` | Skills of `hero_skills` and `blood_skills` |
| `hlab keep <list\|set\|clear>` | What `lab` must not update by itself: `$PATH_VAR/lab/keeps.toml`, the same file and format as `lab keep` |
| `hlab proc <alive\|status\|list>` | Does `hero_proc` answer, and what does it keep |
| `hlab tools infocheck [NAME\|PATH] [--json]` | Is the repo declared as it should be |
| `hlab agent [--claude\|--kimi\|--agy] [--repo NAME\|--dir DIR] [ARGS...]` | Start an AI coding CLI |
| `hlab init [--dry-run]`, `hlab path`, `hlab cd [QUERY]` | Set up this machine, exports for the shell, find a checkout |
| `hlab connect 'hero://pair/v1/…'`, or `hlab 'hero://pair/v1/…'` | Use an invitation to another Hero. `hnav` does it, and takes the same words: `init`, `list`, `forget NAME`, `links` |
| `hlab apps <list\|names\|clean> [--dry-run]` | The Blood apps here, and what is left of old names |
| `hlab --server` / `--start` / `--status` / `--meta` | The standard commands of a Hero program |
| `hlab_ui` | Open the native PoraUI window (never starts the server) |

## Screens

Three screens on the same service, with the same ten tabs: Services, Deployments, Build, Apps, Repos, Skills, Secrets, Tools, System and Tasks. All that the command line does can be done there.

| Screen | Where it is |
| :--- | :--- |
| `hlab_ui`, a window of its own | `ui/` |
| the happ in the Blood Navigator, `hnav` | `services/blood_lab/happs2/lab/` |
| the happ in the Hero Navigator | `services/blood_lab/happs/lab/`, a copy: `make screens` makes it, `make check-screens` checks both |

- **They need `hlab --start`.** The screens ask the running service, and never start it.
- **What takes long is a task.** A build, install, update, download, reset, push or clone is started as a job of `hero_proc`, and the Tasks tab shows what it says. It goes on when the screen is closed, and when `hlab` itself is replaced.
- **What cannot be undone asks first.** To reset, to delete a repo on the Forge or to make one public, its name has to be typed again.
- **`hlab agent` needs a terminal**, so the System tab gives the line to copy.

A new command goes in the contract (`services/blood_lab/oschemas/`), and then in the happ and in `ui/`. A method that only reads is marked `@readonly` there: without it the Hero Navigator refuses to ask for it.

## In the place of the Rust `lab`

`~/.local/bin/lab` is then a link to `hlab`, and the Rust program is kept beside it as `lab_rust`. A call that only that one can do goes there with the same arguments: a build or push of a Rust repo, `lab builder`, `lab user`, `lab bf`, `lab repo merge` and so on (`server/hand_over.blood`). Without a `lab_rust`, `hlab` says that it does not have it. The Rust one sees the link and installs and updates itself as `lab_rust`.

```bash
mv ~/.local/bin/lab ~/.local/bin/lab_rust && ln -s ~/hero/bin/hlab ~/.local/bin/lab   # take the place
mv -f ~/.local/bin/lab_rust ~/.local/bin/lab                                            # and back
```

On purpose not as in `lab`:

| `hlab` | `lab` | Why |
| :--- | :--- | :--- |
| `build --check` checks types, lint and tests | a dry run | `--dry-run` is the dry run |
| `service NAME` shows the status | installs and starts it | looking changes nothing |
| `repo new` makes a private repo | visible, unless `-p` | public is asked for with `--public` |
| `repo visibility ORG/NAME --private`, or `--public --yes` | has no such command | what was public once cannot be taken back, so that asks for `--yes` |
| `repo pull` is fast-forward only | commits local work and merges | nothing is committed unasked |
| `repo branch B` takes local work along | commits and pushes it first | same |
| `repo list` shows the checkouts here | asks the Forge | `repo find` asks the Forge |
| `service NAME status` gives 3 when it does not run | gives 0 | a script can ask it |
| `secrets set FORGE_TOKEN` is refused | also sets login and email | lab does it |
| `agent` starts `claude` | `kimi` for one instruction | say `--kimi` |

## Specification Ebook

The full audit of Rust `hero_lab` and architecture specification live in [docs/blood_lab_specs/](docs/blood_lab_specs/):

```bash
hdocs check docs/blood_lab_specs
hdocs build docs/blood_lab_specs
```
