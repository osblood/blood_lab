# blood_lab

`blood_lab` is the ground-up recreation of the Hero workstation tool (`lab`) in **Blood `0.0.26`**, including a single-binary CLI, a 4-domain `rpc_bin.sock` server (`--server`), and a native GPU desktop console built with **PoraUI (`poraui.*`)** (`--ui`).

## Build & Install

```bash
make check          # libs, oschema gen-check, blood check, unit + PoraUI Harness tests
make install        # builds & installs ~/hero/bin/blood_lab
make install-app    # builds & installs ~/hero/bin/blood_lab_app (used by blood_lab --ui)
```

## Command Surface

| Command | What it does |
| :--- | :--- |
| `blood_lab init [--dry-run]` | Verify `$HOME/hero` directories, check `hero_proc` & `hero_router`, and sync skills |
| `blood_lab path [--shell bash\|zsh\|sh\|json]` | Emit derived `$HOME/hero` shell exports |
| `blood_lab cd [QUERY]` | Best fuzzy local repo match under `$PATH_CODE` |
| `blood_lab secrets <status\|list\|get\|set\|delete\|exists\|unlock>` | Manage encrypted Hero secrets directly over `hero_router` `rpc.sock` |
| `blood_lab skills <sync\|check\|validate\|list\|get\|show\|find\|search-*>` | Multi-repo skills engine across `hero_skills` + `blood_skills` (Claude + AGY) |
| `blood_lab repo <list\|status\|path\|pull\|commit\|push\|branch\|clone\|user\|find\|info\|new\|delete>` | Local git workflow (safe protected-branch policy) + pure-Blood TLS 1.3 Forgejo REST client |
| `blood_lab build [NAME\|.] [--check\|--release\|--install\|--restart]` | Native Blood build orchestrator |
| `blood_lab service <list\|status\|start\|stop\|restart\|kill\|logs>` | Supervise Hero services directly over `hero_proc` `rpc.sock` |
| `blood_lab proc <alive\|status\|list>` | Inspect `hero_proc` supervisor health and counts |
| `blood_lab keep <list\|set\|clear>` | Pin service commits in `$PATH_VAR/lab/keeps.toml` |
| `blood_lab tools infocheck [NAME\|.] [--json]` | Audit Hero / Blood repository contracts (`hero_repo.toml`, `workspace.blood`, `services/`) |
| `blood_lab agent [--claude\|--kimi\|--agy] [ARGS...]` | Thin launcher for AI coding CLIs |
| `blood_lab --server` / `--start` / `--status` / `--meta` | Standard Hero one-binary RPC daemon (`system`, `skills`, `repo`, `services` domains) |
| `blood_lab --ui` | Launch the native PoraUI (`blood_lab_app`) desktop console |

## Specification Ebook

The full audit of Rust `hero_lab` and architecture specification live in [docs/blood_lab_specs/](docs/blood_lab_specs/):

```bash
hdocs check docs/blood_lab_specs
hdocs build docs/blood_lab_specs
```
