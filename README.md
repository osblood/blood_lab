# blood_lab (`hlab`)

`blood_lab` (`hlab`) is the ground-up recreation of the Hero workstation tool (`lab`) in **Blood `0.0.26`**, including a single-binary CLI, a 4-domain `rpc_bin.sock` server (`--server`), and a native GPU window `hlab_ui` built with **PoraUI (`poraui.*`)**. Two programs: `hlab` (server and CLI, no window code) and `hlab_ui` (window only).

## Quick Install (One-Liner)

Bootstrap the Blood `0.0.26` toolchain, clone/update `blood_lab`, compile `hlab` into `~/hero/bin/hlab`, and install all known Blood Hero binaries:

```bash
curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash
```

Install only `hlab`, or a specific subset of apps:

```bash
# Only Blood + hlab
curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash -s -- --only-hlab

# Specific apps (supports --dry-run, --branch <name>, --pull, --continue-on-error)
curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash -s -- --apps "hnav hoffice hbiz"
```

It can be run again at any time. At the end it takes away what is left of old names: programs such as `blood_whiteboard`, and their entries in hero_proc. An old program only goes when the new one is there and hero_proc uses it; data stays. `--no-clean` leaves them, `--restart` lets the services that run use the new programs, `--force` puts local work aside (in `git stash`, or on a branch) and takes the state of the Forge.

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
| `hlab service NAME[,NAME] <status\|start\|stop\|restart\|kill\|logs>` | One service of `hero_proc`; also `--VERB` and `VERB NAME`. `logs` takes `--lines N` and `--follow` |
| `hlab services [--running\|--failed] [--json]` | All services |
| `hlab repo <list\|status\|path\|coderoot\|pull\|commit\|push\|branch\|branches\|clone\|find\|info\|user\|new\|delete>` | Checkouts and the Forge. `branch BRANCH [NAME]` goes to a branch, `push --all` pushes every Blood repo, `blood_lib` first |
| `hlab secrets <status\|list\|get\|show\|set\|delete\|exists\|unlock>` | The encrypted secrets of `hero_router` |
| `hlab skills <sync\|check\|validate\|list\|get\|show\|find\|search-*>` | Skills of `hero_skills` and `blood_skills` |
| `hlab keep <list\|set\|clear>` | What `lab` must not update by itself: `$PATH_VAR/lab/keeps.toml`, the same file and format as `lab keep` |
| `hlab proc <alive\|status\|list>` | Does `hero_proc` answer, and what does it keep |
| `hlab tools infocheck [NAME\|PATH] [--json]` | Is the repo declared as it should be |
| `hlab agent [--claude\|--kimi\|--agy] [--repo NAME\|--dir DIR] [ARGS...]` | Start an AI coding CLI |
| `hlab init [--dry-run]`, `hlab path`, `hlab cd [QUERY]` | Set up this machine, exports for the shell, find a checkout |
| `hlab apps <list\|names\|clean> [--dry-run]` | The Blood apps here, and what is left of old names |
| `hlab --server` / `--start` / `--status` / `--meta` | The standard commands of a Hero program |
| `hlab_ui` | Open the native PoraUI window (never starts the server) |

On purpose not as in `lab`:

| `hlab` | `lab` | Why |
| :--- | :--- | :--- |
| `build --check` checks types, lint and tests | a dry run | `--dry-run` is the dry run |
| `service NAME` shows the status | installs and starts it | looking changes nothing |
| `repo new` makes a private repo | visible, unless `-p` | public is asked for with `--public` |
| `repo pull` is fast-forward only | commits local work and merges | nothing is committed unasked |
| `repo branch B` takes local work along | commits and pushes it first | same |
| `repo push` with changes needs `-m` | makes a message with a model | who changes something says why |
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
