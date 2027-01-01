# Getting Started

You can install Blood Lab in under a minute using prebuilt binaries from the Hero build master, or compile it locally from source with Blood `0.0.29`. Once `hlab --start` is running, both the CLI and the visual screens are immediately ready.

## Installing Blood Lab

### Fast Prebuilt Install (Linux x86_64, macOS on Apple silicon)

On Linux x86_64 and on a Mac with Apple silicon, the bootstrap script downloads `hlab` and uses `hlab service workstation --download` to fetch and start the full workstation stack without needing a compiler or repository checkout:

```bash
curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash
```

Pass script arguments after `bash -s --` to customize what gets installed:

- `| bash -s -- core` installs the `core` deployment instead of `workstation`.
- `| bash -s -- --only-hlab` installs only `hlab` without starting additional services.
- `| bash -s -- --no-start` downloads binaries without launching services.
- `| bash -s -- --dry-run` previews every action without making changes.

### Building from Source (Linux arm64, or Contributors)

On Linux arm64, or whenever you plan to edit Blood code locally, use `--build` (which installs Blood `0.0.29`, clones needed repos, compiles `hlab`, and runs `hlab install`):

```bash
curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash -s -- --build
```

If you already have a local checkout of `blood_lab` and Blood `0.0.29` installed:

```bash
cd ~/hero/code/blood_lab
make check     # verifies libs, oschema generation, types, lint, and unit + UI tests
make install   # builds and installs ~/hero/bin/hlab and ~/hero/bin/hlab_ui
```

## Initializing Your Workstation

Run `hlab init` to create the standard Hero directory tree (`~/hero/{code,build,var,var/sockets,bin,cfg}`), check that `hero_proc` and `hero_router` are reachable, sync local skills, and clean up obsolete binary names:

```bash
hlab init --dry-run    # preview changes first
hlab init              # create folders and sync local skills
eval "$(hlab path)"    # export PATH_ROOT, PATH_CODE, PATH_BIN, and PATH
```

Start the background RPC daemon under `hero_proc` (or `screen` if `hero_proc` is not active yet) and verify its health:

```bash
hlab --start
hlab --status
hlab --health
```

## 5-Minute Walkthrough

This walkthrough introduces the visual console and the five most common CLI workflows on a live workstation.

### Step 1: Open Blood Lab in `hnav` or `hlab_ui`

Launch the Blood Lab happ directly inside Blood Navigator (`hnav`), or open the standalone native desktop window (`hlab_ui`):

```bash
# Open the embedded happ from the running hlab service
hnav --app blood_lab/lab --light

# Or open the happ folder directly from a local checkout
hnav --app ~/hero/code/blood_lab/services/blood_lab/happs2/lab --light

# Or launch the standalone native PoraUI window
hlab_ui
```

Verify that the status badge in the top-right corner reports **hero_proc alive** (and **hlab running** in `hlab_ui`).

### Step 2: Check Your Deployment Health

Inspect the four layered deployments and verify that every member of your active workstation set is installed and healthy:

```bash
hlab deployments
hlab deployments workstation
```

If a workstation app is missing or out of date, install or update it cleanly:

```bash
hlab install workstation --dry-run   # preview what will be cloned, built, or started
hlab install workstation             # build/install only what is missing or outdated
```

### Step 3: Inspect Supervised Services and Logs

List all services managed by `hero_proc`, check a single service's exit status, and inspect its recent output:

```bash
hlab services
hlab services --failed
hlab service hdocs status
hlab service hdocs logs --lines 50
```

### Step 4: Check Repositories and Build a Blood App

Review the branch and clean/dirty state of every checkout in `$PATH_CODE`, fast-forward pull updates, and run a test-gated build of a Blood app:

```bash
hlab repo status
hlab repo pull blood_lab
hlab build hdocs --test --install
```

### Step 5: Verify Encrypted Secrets Without Exposing Values

Confirm that `hero_router`'s encrypted store is unlocked, list matching key metadata (values are never printed by `list` or `show`), and safely set a secret from `stdin`:

```bash
hlab secrets status
hlab secrets list API
printf %s "$MY_SERVICE_TOKEN" | hlab secrets set MY_SERVICE_TOKEN --description "Local API token"
```

Every action above has a direct visual equivalent in `hnav` and `hlab_ui`. Long-running operations triggered from the UI automatically switch to the **Tasks** tab so you can watch live output without blocking the window.

<!-- mdbooklet:page-break -->
