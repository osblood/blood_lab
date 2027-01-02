# Implementation Roadmap and Migration Strategy

`blood_lab` is built in five vertical milestones so every milestone ships a usable binary that coexists safely beside Rust `lab` until full daily parity is proven.

## Delivery Board

```kanban
# blood_lab Implementation Milestones

## M0: Foundation & Toolchain (Week 1)
- Align blood_lib & blood_oschema to Blood 0.0.26 @blood #toolchain ~2d
- Scaffold workspace.blood, Makefile, lib.mk, hero_repo.toml @core #setup ~1d
- Implement packages/core (paths, Reporter, --json, TOML) @core #cli ~1d
- Implement packages/secrets (hero_router rpc_bin.sock client) @core #rpc ~2d

## M1: Daily Core CLI (Week 2)
- Implement packages/skills (multi-repo sync + autosync + tests) @skills #cli ~2d
- Implement packages/forge (Forgejo REST client on pkg/http) @git #api ~2d
- Implement packages/git (repo pull/push/commit/new/list/cd) @git #cli ~3d
- Implement path and simplified init commands @core #bootstrap ~2d

## M2: Services, Proc & Build (Week 3)
- Implement packages/services (hero_proc rpc_bin.sock, keep, registry) @ops #rpc ~3d
- Implement packages/build (Blood native build + Rust/farm handoff) @build #cli ~3d
- Implement packages/farm (hero_build_orchestration rpc_bin.sock) @build #rpc ~2d
- Implement self (check, update, rollback) and install (core tools) @ops #cli ~2d

## M3: Server, Tools & Native UI (Week 4)
- Define services/blood_lab/oschemas & generate --server RPC @rpc #one-binary ~2d
- Implement tools (infocheck, schemadoc, foundrycheck, blueprint) @tools #cli ~2d
- Implement agent (thin Claude/Kimi/AGY launcher) @agent #cli ~1d
- Build packages/ui with BloodHeroUI (poraui.*) + Harness tests @ui #poraui ~3d

## M4: Cutover & Retirement
- Side-by-side parity test suite against Rust lab @qa #testing ~2d
- Publish blood_lab builds on build farm @ops #release ~1d
- Switch ~/.local/bin/lab symlink & deprecate Rust hero_lab @ops #cutover ~1d
```

## Coexistence with Rust `lab`

1. **Zero disruption during M0–M3:** `blood_lab` installs as `~/.local/bin/blood_lab` and binds `$PATH_SOCKETS/local/blood_lab/rpc_bin.sock`. Rust `lab` stays untouched at `~/.local/bin/lab`.
2. **Shared on-disk state contracts:** Both binaries read/write the exact same locations and formats (`~/.claude/skills/.lab-stamp`, `$PATH_VAR/lab/keeps.toml`, `hero_router` secrets, `hero_proc` service registrations), so developers can switch freely command-by-command during testing.
3. **Gradual alias cutover:** Once M2 passes parity checks on `skills`, `repo`, `secrets`, `service`, and `build`, early adopters can run `blood_lab` as their daily driver while keeping `lab` available as fallback for any dropped legacy commands (`lab user`, `lab check`, `lab tools intent`).

## The rules of a build move into hlab

Today `hlab build` and the build farm both call `make`, and about 8,000 lines of Makefiles in 39 repositories carry the rules. The proposal: each repository says in `hlab.toml` which programs it has, hlab has every rule once, and the Makefile only calls hlab. The counts, the file, the commands and the five steps are in the book *hprovider Specifications*, chapter *Building with hlab* (`blood_os_provider/docs/hprovider_specs/16b_building_with_hlab.md`). The first two steps are built: hlab does all of it for a repository with `hlab.toml` (`packages/build`: `recipe`, `steps`, `take`), and `blood_photo`, `blood_navigator` and `blood_system_sal` have one. Next is the build farm; until then these three keep their Makefile.

## Verification Gates

Every milestone must pass four gates before landing on `development`:

1. `blood --all-errors check` and `blood lint` — zero errors, zero warnings.
2. `blood test --guard` — pure unit tests under `provide { std.sys.MemFs }` plus `poraui.scene.Harness` UI workflow tests.
3. `make build` — single binary with embedded `META`, verified `--version`, `--meta`, and `--help`.
4. Live integration smoke tests against running `hero_router` and `hero_proc` sockets (and `blood_ui` MCP layout check for `--ui`).
