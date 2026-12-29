# Target Architecture in Blood 0.0.26

`blood_lab` is structured as a standard one-binary Hero Blood repository following `/skill:blood_one_binary`, `/skill:blood_makefile`, and `/skill:blood_lib`, with clean separation between pure domain logic, system/network adapters, CLI parsing, binary RPC server, and the optional BloodHeroUI (`poraui.*`) desktop console.

## Repository Layout

```text
blood_lab/
├── hero_repo.toml              # Repo manifest (1 binary: blood_lab, server_args = ["--server"])
├── workspace.blood             # toolchain: "0.0.26", workspace members
├── Makefile                    # Standard Blood Makefile (from blood_makefile)
├── repo.mk                     # Repo-specific targets (oschema gen, UI build)
├── lib.mk                      # Mirror sync from ../blood_lib (from blood_lib)
├── lib.rev                     # Pinned blood_lib commit
├── lib/                        # Git-ignored mirror of blood_lib packages used
├── services/
│   └── blood_lab/
│       ├── service.otoml       # Service declaration + run args ["--server"]
│       ├── oschemas/           # RPC contract domains (repo, skills, services, build, settings)
│       │   ├── repo/
│       │   ├── skills/
│       │   ├── services/
│       │   ├── build/
│       │   └── settings/
│       └── happs/              # Optional Navigator views (if needed)
├── packages/
│   ├── core/                   # Paths ($HOME/hero), Reporter/JSON output, TOML/config helpers
│   ├── secrets/                # hero_router binary RPC client (secrets + settings)
│   ├── forge/                  # Forgejo REST API client (pkg/http + pkg/tls + pkg/json)
│   ├── git/                    # Git operations (pkg/git + subprocess fallback for LFS/push)
│   ├── skills/                 # Multi-repo skills loader, validator, expander, syncer, autosync
│   ├── services/               # hero_proc binary RPC client, registry cache, keep pins, lifecycle
│   ├── build/                  # Blood native builder + Rust/farm delegation
│   ├── farm/                   # hero_build_orchestration binary RPC client
│   ├── install/                # Core toolchain installers (blood, rust, base, mbx, dioxus, ai, hdocs)
│   ├── tools/                  # infocheck, schemadoc, foundrycheck, blueprint scaffolder
│   ├── ui/                     # Optional BloodHeroUI (poraui.*) native GPU console (--ui)
│   └── cli/                    # Binary entry point: CLI dispatch + --server + --ui + standard flags
└── docs/
    ├── .collection_docs        # Contains "blood_lab"
    └── blood_lab_specs/        # This specification ebook
```

## Shared Libraries & Blood 0.0.26 Packages

`blood_lab` reuses Blood's standard packages and `blood_lib` instead of reimplementing infrastructure:

| Need | Provider | Notes |
|---|---|---|
| Binary RPC transport & server | `lib/rpcbin` (`blood_lib`) | Speaks native Hero `rpc_bin.sock` to `hero_router`, `hero_proc`, `hero_build_orchestration`, and `blood_foundry`. |
| Standard one-binary flags | `lib/command_line` (`blood_lib`) | Provides `--server`, `--start`, `--stop`, `--restart`, `--status`, `--logs`, `--health`, `--meta`, `--delete`, and `--debug`. |
| Schema-driven RPC types & dispatch | `blood_oschema` (`oschema gen`) | Generates Blood wire types, server traits, and typed clients from `services/blood_lab/oschemas/`. |
| HTTP / TLS / JSON / TOML | Blood `pkg/http`, `pkg/tls`, `std.json`, `pkg/toml` | Drives Forgejo REST API, release downloads, and manifest parsing (`hero_repo.toml`, skill `.toml`, `keeps.toml`). |
| Git operations | Blood `pkg/git` + `std.sys.Process` | Uses `pkg/git` for fast local inspection (HEAD, branch, status, diff, rev-parse) and clean process calls where remote auth/LFS/signing need system git. |
| Native Desktop UI | BloodHeroUI / PoraUI (`poraui.*`, `ui`, `ui.app`) | Optional `--ui` desktop console with 82 GPU components, themes, charts, and hostless `poraui.scene.Harness` tests. |
| Live UI debugging | `lib/ui_debug` (`blood_lib`) | Enables `--debug` inspection and automated workflow verification via `blood_ui` MCP. |

## Effect Boundaries & Testability

Every package in `packages/` (except `cli/main.blood`) follows Blood's strict capability discipline:

- **No `provide { std.sys.Host }` inside library packages.** Functions declare only the exact effects they need (`needs { std.sys.Fs }`, `needs { std.sys.Net }`, `needs { std.sys.Process }`, `needs { std.sys.Clock }`).
- **Pure core for high-risk logic:** Path derivation, skill validation, `!!include:` expansion, symlink migration planning, `hero_repo.toml` parsing, `schemadoc` linting, and branch/pin rule checks take plain data or `std.sys.Fs` so tests run under `provide { std.sys.MemFs }` in milliseconds.
- **Typed RPC clients behind traits:** `hero_router`, `hero_proc`, and `hero_build_orchestration` calls sit behind small Blood interfaces so lifecycle, update, and farm tests run against in-memory fakes as well as live sockets in integration tests.
- **Reporter abstraction:** All output flows through a structured `Reporter` (`text` or `--json` mode), never ad-hoc stdout prints, so both CLI and `--server` RPC log capture share the exact same engine.

## One-Binary Execution Flow

```text
blood_lab [args...]
  ├── no args              → print concise command help, exit 0
  ├── --server             → start binary RPC server on $PATH_SOCKETS/local/blood_lab/rpc_bin.sock
  ├── --start/--stop/...   → delegated to blood_lib/command_line (hero_proc registration & lifecycle)
  ├── --meta / --version   → print embedded service metadata or build commit, exit 0
  ├── --ui [--debug NAME]  → launch BloodHeroUI (poraui.*) native window (with optional debug hook)
  └── <subcommand> [flags] → execute CLI command directly via packages/*
```
