#!/usr/bin/env bash
#
# Bootstrap Blood, build `hlab` (blood_lab) from source, and install all known
# Blood Hero binaries into ~/hero/bin.
#
#   curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash
#   bash <blood_lab>/scripts/hlab_build.sh [OPTIONS]
#
# Sibling to hero_lab/scripts/lab_build.sh for the Blood ecosystem.
# -E so the ERR trap is inherited by every function, not just the top level.
set -Eeuo pipefail

# Default branch to clone/update. Keep as one line, one assignment.
HLAB_REF="${HLAB_REF:-development}"

FORGE_URL="${FORGE_URL:-https://forge.ourworld.tf}"
FORGE_URL="${FORGE_URL%/}"
FORGE_ORG="${FORGE_ORG:-blood_code}"

PATH_ROOT="${PATH_ROOT:-$HOME/hero}"
PATH_BIN="${PATH_BIN:-$PATH_ROOT/bin}"
PATH_CODE="${PATH_CODE:-$PATH_ROOT/code}"
BLOOD_LINK="${BLOOD_LINK:-$HOME/.local/blood}"
NET_TIMEOUT="${NET_TIMEOUT:-30}"

# Default ordered list of known Blood apps to install via `hlab build <app> --install`
# (hoschema & hfoundry first, since other services use them; hlab is already installed in step 4).
DEFAULT_APPS=(
    hoschema
    hfoundry
    hnav
    hoffice
    hbiz
    hcommunicator
    hplanner
    hcode
    hboard
    hpub
)

ONLY_HLAB=0
DRY_RUN=0
FORCE=0
PULL_APPS=0
CONTINUE_ON_ERROR=0
CUSTOM_APPS=""
STEP="starting up"
DIED=0

# ---------------------------------------------------------------------------
# Logging & error handling
# ---------------------------------------------------------------------------

say()  { printf '[hlab_build] %s\n' "$*"; }
ok()   { printf '[hlab_build] ok: %s\n' "$*"; }
warn() { printf '[hlab_build] WARN: %s\n' "$*" >&2; }
die()  { DIED=1; printf '[hlab_build] ERROR (%s): %s\n' "$STEP" "$*" >&2; exit 1; }

on_err() {
    local code=$? line=${1:-?}
    if [ "$DIED" -eq 0 ]; then
        printf '[hlab_build] ERROR: failed at line %s during "%s" (exit %s)\n' "$line" "$STEP" "$code" >&2
    fi
    exit "$code"
}
trap 'on_err $LINENO' ERR

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Defensively bootstrap the Blood toolchain, clone/update blood_lab, compile hlab,
and use hlab to build & install all known Blood Hero binaries into \$PATH_BIN.

Options:
  --branch <NAME>       Git branch to use (default: $HLAB_REF)
  --only-hlab           Stop after building and installing hlab
  --apps "<A B ...>"    Space-separated list of apps to install (default: all known Blood apps)
  --pull                Fast-forward existing app repos before building
  --force               Reset dirty local checkouts of blood_lab/blood_lib/blood_oschema
  --continue-on-error   Keep building remaining apps if one fails
  --dry-run             Print planned actions without modifying anything
  -h, --help            Show this help

Environment:
  FORGE_URL   Forge base URL (default: https://forge.ourworld.tf)
  HLAB_REF    Default git branch (default: development)
  PATH_ROOT   Hero root directory (default: \$HOME/hero)
  PATH_CODE   Code checkout directory (default: \$PATH_ROOT/code)
  PATH_BIN    Installed binaries directory (default: \$PATH_ROOT/bin)
  BLOOD_LINK  Blood toolchain symlink (default: \$HOME/.local/blood)
EOF
}

parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            --branch)
                [ $# -ge 2 ] || die "--branch requires a value"
                HLAB_REF="$2"; shift 2 ;;
            --only-hlab)
                ONLY_HLAB=1; shift ;;
            --apps)
                [ $# -ge 2 ] || die "--apps requires a space-separated list"
                CUSTOM_APPS="$2"; shift 2 ;;
            --pull)
                PULL_APPS=1; shift ;;
            --force)
                FORCE=1; shift ;;
            --continue-on-error)
                CONTINUE_ON_ERROR=1; shift ;;
            --dry-run)
                DRY_RUN=1; shift ;;
            -h|--help)
                usage; exit 0 ;;
            *)
                die "unknown argument: $1 (use --help)" ;;
        esac
    done
}

# ---------------------------------------------------------------------------
# Step 1: Pre-flight host checks
# ---------------------------------------------------------------------------

has_cmd() { command -v "$1" >/dev/null 2>&1; }

preflight() {
    STEP="pre-flight host checks"
    local os arch
    os=$(uname -s)
    arch=$(uname -m)
    say "Host: $os ($arch), target branch: $HLAB_REF"

    for tool in git curl make python3; do
        has_cmd "$tool" || die "required tool '$tool' is not installed on PATH"
    done

    if [ "$os" = "Darwin" ]; then
        [ "$arch" = "arm64" ] || die "Blood requires Apple Silicon (arm64) on macOS (found $arch)"
        local mac_major clang_major
        mac_major=$(sw_vers -productVersion | cut -d. -f1)
        [ "${mac_major:-0}" -ge 15 ] || die "Blood requires macOS 15 or newer (found $(sw_vers -productVersion))"
        clang_major=$((xcode-select -p >/dev/null 2>&1 && xcrun clang --version 2>/dev/null) | sed -n 's/^Apple clang version \([0-9]*\).*/\1/p' || true)
        [ "${clang_major:-0}" -ge 17 ] || die "Apple Clang 17+ (Xcode CLT 16.3+) required (found ${clang_major:-none}); run: xcode-select --install"
        ok "macOS $(sw_vers -productVersion) arm64, Apple Clang $clang_major"
    elif [ "$os" = "Linux" ]; then
        ok "Linux ($arch) host tools present"
    else
        die "unsupported OS: $os (Blood supports macOS arm64 and Linux)"
    fi
}

# ---------------------------------------------------------------------------
# Step 2: Clone or update a repo defensively onto $HLAB_REF
# ---------------------------------------------------------------------------

run_git_net() {
    # Prevent git from hanging on interactive credential prompts or stalled TCP.
    GIT_TERMINAL_PROMPT=0 \
    git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime="$NET_TIMEOUT" "$@"
}

ensure_repo() {
    local repo="$1"
    local dir="$PATH_CODE/$repo"
    local url="$FORGE_URL/$FORGE_ORG/$repo.git"
    STEP="sync repo $FORGE_ORG/$repo ($HLAB_REF)"

    if [ "$DRY_RUN" -eq 1 ]; then
        if [ -d "$dir/.git" ]; then
            say "[dry-run] update existing $dir -> branch $HLAB_REF"
        else
            say "[dry-run] clone $url (branch $HLAB_REF) -> $dir"
        fi
        return 0
    fi

    mkdir -p "$PATH_CODE"

    if [ -d "$dir/.git" ]; then
        say "Updating existing $dir (branch $HLAB_REF)..."
        if ! run_git_net -C "$dir" fetch origin "$HLAB_REF"; then
            warn "fetch origin/$HLAB_REF failed for $repo; continuing with local checkout"
        fi

        local cur_branch dirty
        cur_branch=$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
        dirty=$(git -C "$dir" status --porcelain 2>/dev/null || true)

        if [ -n "$dirty" ]; then
            if [ "$FORCE" -eq 1 ]; then
                warn "$repo has local changes; --force specified, resetting to origin/$HLAB_REF"
                git -C "$dir" reset --hard "origin/$HLAB_REF"
                git -C "$dir" clean -fd
            else
                warn "$repo has uncommitted local changes; keeping local working tree (use --force to reset)"
                if [ "$cur_branch" != "$HLAB_REF" ]; then
                    die "$repo is on branch '$cur_branch' with uncommitted changes (expected '$HLAB_REF')"
                fi
                return 0
            fi
        fi

        if [ "$cur_branch" != "$HLAB_REF" ]; then
            say "Switching $repo from '$cur_branch' to '$HLAB_REF'..."
            if git -C "$dir" show-ref --verify --quiet "refs/heads/$HLAB_REF"; then
                git -C "$dir" checkout "$HLAB_REF"
            else
                git -C "$dir" checkout -b "$HLAB_REF" "origin/$HLAB_REF"
            fi
        fi

        if git -C "$dir" show-ref --verify --quiet "refs/remotes/origin/$HLAB_REF"; then
            if ! git -C "$dir" merge --ff-only "origin/$HLAB_REF" >/dev/null 2>&1; then
                if [ "$FORCE" -eq 1 ]; then
                    git -C "$dir" reset --hard "origin/$HLAB_REF"
                else
                    warn "$repo cannot fast-forward to origin/$HLAB_REF (local commits present); keeping local HEAD"
                fi
            fi
        fi
        ok "$repo at $(git -C "$dir" rev-parse --short HEAD) ($HLAB_REF)"
    else
        if [ -e "$dir" ]; then
            die "$dir exists but is not a git repository"
        fi
        say "Cloning $url (branch $HLAB_REF) into $dir..."
        run_git_net clone --branch "$HLAB_REF" "$url" "$dir"
        ok "cloned $repo at $(git -C "$dir" rev-parse --short HEAD)"
    fi
}

# ---------------------------------------------------------------------------
# Step 3: Defensively verify & install the exact Blood toolchain version
# ---------------------------------------------------------------------------

blood_version_installed() {
    "$BLOOD_LINK/blood" --version 2>/dev/null | awk 'NR == 1 {print $2}' || true
}

ensure_blood_toolchain() {
    STEP="verify and install Blood toolchain"
    local lab_dir="$PATH_CODE/blood_lab"
    local lib_dir="$PATH_CODE/blood_lib"
    local want_version="0.0.26"

    if [ -f "$lab_dir/workspace.blood" ]; then
        local parsed
        parsed=$(sed -n 's/.*toolchain: *"\([^"]*\)".*/\1/p' "$lab_dir/workspace.blood" | head -1)
        if [ -n "$parsed" ]; then
            want_version="$parsed"
        fi
    fi

    local have_version
    have_version=$(blood_version_installed)
    say "Blood toolchain: required=$want_version installed=${have_version:-none} ($BLOOD_LINK)"

    if [ "$DRY_RUN" -eq 1 ]; then
        if [ "$have_version" = "$want_version" ]; then
            say "[dry-run] Blood $want_version already installed"
        else
            say "[dry-run] would install Blood $want_version via $lib_dir/scripts/setup.sh"
        fi
        return 0
    fi

    if [ -x "$lib_dir/scripts/setup.sh" ]; then
        # setup.sh verifies Blood version + SHA-256 of the official installer,
        # installs Linux UI libraries if needed, and checks host prerequisites.
        "$lib_dir/scripts/setup.sh" "$lab_dir"
    elif [ "$have_version" != "$want_version" ]; then
        local root="${BLOOD_HOME:-$HOME/.blood}"
        local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
        local installer="$cache_dir/blood-install-$want_version.sh"
        mkdir -p "$cache_dir" "$(dirname "$BLOOD_LINK")"
        say "Downloading official Blood installer for v$want_version..."
        curl -fsSL --max-time "$NET_TIMEOUT" -o "$installer" \
            "https://raw.githubusercontent.com/anomalyco/blood/v$want_version/tools/install/install.sh"
        sh "$installer" --version "$want_version" --root "$root"
        if [ -L "$BLOOD_LINK" ]; then
            rm -f "$BLOOD_LINK"
        elif [ -e "$BLOOD_LINK" ]; then
            mv "$BLOOD_LINK" "${BLOOD_LINK}.bak.$(date +%s)"
        fi
        ln -s "$root/toolchains/v$want_version" "$BLOOD_LINK"
    fi

    # Defensive post-install verification: must match exact version.
    export PATH="$BLOOD_LINK:$PATH"
    have_version=$(blood_version_installed)
    [ "$have_version" = "$want_version" ] || die "Blood version mismatch after setup: expected '$want_version', got '${have_version:-none}'"
    ok "Blood $have_version verified at $BLOOD_LINK/blood"
}

# ---------------------------------------------------------------------------
# Step 4: Compile & install blood_lab -> hlab
# ---------------------------------------------------------------------------

build_and_install_hlab() {
    STEP="compile and install hlab"
    local lab_dir="$PATH_CODE/blood_lab"

    if [ "$DRY_RUN" -eq 1 ]; then
        say "[dry-run] make -C $lab_dir install BIN=$PATH_BIN"
        return 0
    fi

    mkdir -p "$PATH_BIN"
    say "Building and installing hlab into $PATH_BIN/hlab..."
    make --no-print-directory -C "$lab_dir" install BIN="$PATH_BIN" BLOOD="$BLOOD_LINK/blood"

    [ -x "$PATH_BIN/hlab" ] || die "expected $PATH_BIN/hlab to be executable after build"
    export PATH="$PATH_BIN:$PATH"

    # Smoke-test the newly compiled hlab binary.
    "$PATH_BIN/hlab" build --list >/dev/null || die "$PATH_BIN/hlab failed smoke check (hlab build --list)"
    ok "installed $PATH_BIN/hlab"
}

# ---------------------------------------------------------------------------
# Step 5: Use hlab to build & install all known Blood binaries
# ---------------------------------------------------------------------------

install_known_apps() {
    STEP="install known Blood binaries via hlab"
    if [ "$ONLY_HLAB" -eq 1 ]; then
        say "--only-hlab set; skipping remaining Blood apps"
        return 0
    fi

    local apps=()
    if [ -n "$CUSTOM_APPS" ]; then
        # shellcheck disable=SC2206
        apps=($CUSTOM_APPS)
    else
        apps=("${DEFAULT_APPS[@]}")
    fi

    local extra_flags=(--install)
    if [ "$PULL_APPS" -eq 1 ]; then
        extra_flags+=(--pull)
    fi

    local passed=()
    local failed=()
    local app
    for app in "${apps[@]}"; do
        STEP="hlab build $app --install"
        if [ "$DRY_RUN" -eq 1 ]; then
            say "[dry-run] $PATH_BIN/hlab build $app ${extra_flags[*]}"
            passed+=("$app")
            continue
        fi
        say "Building & installing $app via hlab..."
        if "$PATH_BIN/hlab" build "$app" "${extra_flags[@]}"; then
            ok "$app installed"
            passed+=("$app")
        else
            warn "failed to build/install $app"
            failed+=("$app")
            if [ "$CONTINUE_ON_ERROR" -eq 0 ]; then
                die "stopping on $app failure (re-run with --continue-on-error to build remaining apps)"
            fi
        fi
    done

    STEP="summary"
    say "------------------------------------------------------------"
    say "Summary: ${#passed[@]} succeeded, ${#failed[@]} failed"
    if [ ${#passed[@]} -gt 0 ]; then
        say "  installed: ${passed[*]}"
    fi
    if [ ${#failed[@]} -gt 0 ]; then
        warn "  failed:    ${failed[*]}"
        return 1
    fi
}

advise_path() {
    case ":$PATH:" in
        *":$PATH_BIN:"*) ;;
        *) say "Add to your shell profile: export PATH=\"$PATH_BIN:$BLOOD_LINK:\$PATH\"" ;;
    esac
}

main() {
    parse_args "$@"
    preflight
    ensure_repo "blood_lib"
    ensure_repo "blood_oschema"
    ensure_repo "blood_lab"
    ensure_blood_toolchain
    build_and_install_hlab
    install_known_apps
    advise_path
    ok "Blood workstation bootstrap complete."
}

main "$@"
