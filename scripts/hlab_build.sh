#!/usr/bin/env bash
#
# Bootstrap Blood, build `hlab` (blood_lab) from source, and install all known
# Blood Hero binaries into ~/hero/bin. Then it takes away what is left of their old names: the
# programs (blood_whiteboard, bloodoffice, ...) and their entries in hero_proc.
#
# It can be run again at any time. It never throws work away, never removes an old program before
# the new one is there and hero_proc uses it, and never touches data.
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

# Which apps there are, and their order, only hlab knows: `hlab apps names`.

ONLY_HLAB=0
DRY_RUN=0
FORCE=0
PULL_APPS=0
CONTINUE_ON_ERROR=0
CLEAN=1
RESTART=0
LOCK=""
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

# One at a time. A lock of a run that is gone does not count.
take_lock() {
    STEP="look whether another run is busy"
    [ "$DRY_RUN" -eq 0 ] || return 0
    local dir="$PATH_ROOT/var/hlab_build.lock" other
    mkdir -p "$PATH_ROOT/var"
    if ! mkdir "$dir" 2>/dev/null; then
        other=$(cat "$dir/pid" 2>/dev/null || true)
        if [ -n "$other" ] && kill -0 "$other" 2>/dev/null; then die "another run is busy (process $other)"; fi
        warn "a run before this one did not end well; taking over its lock"
    fi
    echo $$ > "$dir/pid"
    LOCK="$dir"
    trap 'rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null || true' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM HUP
}

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Defensively bootstrap the Blood toolchain, clone/update blood_lab, compile hlab,
use hlab to build & install all known Blood Hero binaries into \$PATH_BIN, and take
away what is left of their old names.

Options:
  --branch <NAME>       Git branch to use (default: $HLAB_REF)
  --only-hlab           Stop after building and installing hlab
  --apps "<A B ...>"    Space-separated list of apps to install (default: all known Blood apps)
  --pull                Fast-forward existing app repos before building
  --force               Take the state of the Forge for blood_lab/blood_lib/blood_oschema/poraui. Local work
                        there is kept: changes in \`git stash\`, commits on a branch hlab_build_kept_<time>
  --restart             Restart the services that run, so that they use the new programs
  --no-clean            Leave old programs and old names in hero_proc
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
            --restart)
                RESTART=1; shift ;;
            --no-clean)
                CLEAN=0; shift ;;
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

# hlab always works in $HOME/hero, so other folders would give two halves.
check_folders() {
    STEP="check the folders"
    [ -n "${HOME:-}" ] && [ "$HOME" != / ] && [ -d "$HOME" ] || die "HOME is not a home folder: '${HOME:-}'"
    local v
    for v in PATH_ROOT PATH_BIN PATH_CODE BLOOD_LINK; do
        case "${!v}" in /*) ;; *) die "$v must be a full path, not '${!v}'" ;; esac
        case "${!v}" in *[[:space:]]*) die "$v has a space in it, and make can not work with that: '${!v}'" ;; esac
    done
    [ "$PATH_ROOT" = "$HOME/hero" ] && [ "$PATH_BIN" = "$HOME/hero/bin" ] && [ "$PATH_CODE" = "$HOME/hero/code" ] ||
        die "hlab works in $HOME/hero only: PATH_ROOT, PATH_BIN and PATH_CODE can not be elsewhere"
    [[ "$HLAB_REF" =~ ^[A-Za-z0-9][A-Za-z0-9._/-]*$ ]] || die "this is no branch name: '$HLAB_REF'"
    [[ "$FORGE_URL" =~ ^https?:// ]] || die "FORGE_URL must begin with https://: '$FORGE_URL'"
    [[ "$NET_TIMEOUT" =~ ^[1-9][0-9]*$ ]] || die "NET_TIMEOUT is a number of seconds, not '$NET_TIMEOUT'"
    [ "$(id -u)" -ne 0 ] || [ "$HOME" = /root ] || [ "$HOME" = /var/root ] || die "do not run this with sudo: files in $HOME would belong to root"
    local at="$HOME" free
    free=$(df -Pk "$at" | awk 'NR == 2 {print int($4 / 1048576)}')
    [ "${free:-0}" -ge 5 ] || die "only ${free:-0} GB is free on the disk of $at, and 5 GB is needed"
    if [ "$DRY_RUN" -eq 0 ]; then
        mkdir -p "$PATH_BIN" "$PATH_CODE"
        [ -w "$PATH_BIN" ] && [ -w "$PATH_CODE" ] || die "cannot write in $PATH_BIN or $PATH_CODE"
    fi
}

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

        local cur_branch dirty kept
        if [ -e "$dir/.git/MERGE_HEAD" ] || [ -d "$dir/.git/rebase-merge" ] || [ -d "$dir/.git/rebase-apply" ]; then
            die "$dir is in the middle of a merge or rebase: finish that first"
        fi
        cur_branch=$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "")
        dirty=$(git -C "$dir" status --porcelain 2>/dev/null || true)

        if [ -n "$dirty" ]; then
            if [ "$FORCE" -eq 1 ]; then
                warn "$repo has local changes; --force: they are kept in 'git -C $dir stash list'"
                git -C "$dir" stash push --include-untracked -m "hlab_build --force $(date +%Y%m%d_%H%M%S)" ||
                    die "cannot put the changes of $repo aside, so nothing is reset"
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
                    kept="hlab_build_kept_$(date +%Y%m%d_%H%M%S)"
                    git -C "$dir" branch "$kept" || die "cannot keep the commits of $repo, so nothing is reset"
                    warn "$repo: local commits are kept on branch $kept"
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
        # In a folder beside it first: a clone that breaks off leaves no half repo behind.
        local part="$dir.hlab_build_$$"
        local clone_args=(clone --branch "$HLAB_REF")
        if [ "$repo" = "poraui" ]; then
            clone_args+=(--depth 1)
        fi
        if ! run_git_net "${clone_args[@]}" "$url" "$part"; then
            rm -rf "${part:?}"
            die "cannot clone $url (branch $HLAB_REF)"
        fi
        mv "$part" "$dir"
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
    if ! has_cmd clang && [ -x "${BLOOD_UI_HOME:-$HOME/.local/blood-ui}/bin/ui-clang" ]; then
        export BLOOD_CC="${BLOOD_CC:-${BLOOD_UI_HOME:-$HOME/.local/blood-ui}/bin/ui-clang}"
    fi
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

    say "Building and installing hlab into $PATH_BIN/hlab..."
    # The one that works now comes back when the new one does not.
    local before="$PATH_BIN/.hlab.before"
    rm -f "$before"
    [ ! -f "$PATH_BIN/hlab" ] || cp -p "$PATH_BIN/hlab" "$before"
    if ! make --no-print-directory -C "$lab_dir" install PATH_BIN="$PATH_BIN" BLOOD="$BLOOD_LINK/blood" ||
       ! [ -x "$PATH_BIN/hlab" ] || [ -z "$("$PATH_BIN/hlab" apps names 2>/dev/null)" ]; then
        if [ -f "$before" ]; then mv -f "$before" "$PATH_BIN/hlab"; warn "the hlab of before is back"; fi
        die "hlab cannot be built, or does not work"
    fi
    rm -f "$before"
    export PATH="$PATH_BIN:$PATH"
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
        # hlab itself is there already. In a dry run on a new machine there is no hlab to ask.
        local names
        names=$("$PATH_BIN/hlab" apps names 2>/dev/null || true)
        if [ -z "$names" ]; then
            [ "$DRY_RUN" -eq 1 ] || die "hlab does not say which apps there are"
            say "[dry-run] build and install all apps that hlab knows"
            return 0
        fi
        # shellcheck disable=SC2206
        apps=($(printf '%s\n' "$names" | grep -vx hlab))
    fi

    local extra_flags=(--install)
    if [ "$PULL_APPS" -eq 1 ]; then extra_flags+=(--pull); else extra_flags+=(--no-pull); fi

    local passed=()
    local failed=()
    local app
    # A wrong name is said before an hour of building, not after it.
    if [ -n "$CUSTOM_APPS" ] && "$PATH_BIN/hlab" apps names >/dev/null 2>&1; then
        "$PATH_BIN/hlab" apps list "${apps[@]}" >/dev/null || die "not all of these are Blood apps: $CUSTOM_APPS"
    fi
    for app in "${apps[@]}"; do
        STEP="hlab build $app --install"
        # Only what runs is restarted: nothing is started that was not wanted here.
        local again=()
        if [ "$RESTART" -eq 1 ] && "$PATH_BIN/hlab" service status "$app" >/dev/null 2>&1; then again=(--restart); fi
        if [ "$DRY_RUN" -eq 1 ]; then
            say "[dry-run] $PATH_BIN/hlab build $app ${extra_flags[*]} ${again[*]:-}"
            passed+=("$app")
            continue
        fi
        say "Building & installing $app via hlab..."
        if "$PATH_BIN/hlab" build "$app" "${extra_flags[@]}" ${again[@]+"${again[@]}"}; then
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

# ---------------------------------------------------------------------------
# Step 6: take away the old names
# ---------------------------------------------------------------------------

clean_old() {
    STEP="take away old programs and old names in hero_proc"
    [ "$CLEAN" -eq 1 ] || { say "--no-clean set; old names stay"; return 0; }
    if [ "$DRY_RUN" -eq 1 ]; then
        if [ -x "$PATH_BIN/hlab" ] && "$PATH_BIN/hlab" apps names >/dev/null 2>&1; then
            "$PATH_BIN/hlab" apps clean --dry-run || true
        else
            say "[dry-run] $PATH_BIN/hlab apps clean"
        fi
        return 0
    fi
    # hlab looks at each one: is the new one there, does hero_proc use it, does the old one still run?
    if "$PATH_BIN/hlab" apps clean; then ok "nothing is left of the old names of what is installed"
    else warn "some old names stay, for the reasons above. Again later: hlab apps clean"; fi
}

advise_path() {
    case ":$PATH:" in
        *":$PATH_BIN:"*) ;;
        *) say "Add to your shell profile: export PATH=\"$PATH_BIN:$BLOOD_LINK:\$PATH\"" ;;
    esac
}

main() {
    parse_args "$@"
    check_folders
    preflight
    take_lock
    ensure_repo "blood_lib"
    ensure_repo "poraui"
    ensure_repo "blood_oschema"
    ensure_repo "blood_lab"
    ensure_blood_toolchain
    build_and_install_hlab
    local code=0
    install_known_apps || code=1
    clean_old
    advise_path
    [ "$code" -eq 0 ] || { DIED=1; STEP="summary"; warn "not all apps are installed, see above"; exit 1; }
    ok "Blood workstation bootstrap complete."
}

# Nothing here asks anything, and with `curl | bash` the input is this script.
main "$@" </dev/null
