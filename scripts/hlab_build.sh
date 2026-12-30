#!/usr/bin/env bash
#
# Brings a machine to `hlab`, in ~/hero/bin. All the rest is done by hlab, and this script ends with it.
#
# It downloads hlab from the build master, and hlab downloads the others: `hlab service NAME --download`. That needs no
# compiler, no code and no login. With --build, or where there is no built hlab (a Mac, Linux on arm64), it gets the
# language Blood and the repos that hlab is built from, builds it here, and ends with `hlab install`.
#
# It can be run again at any time. It never throws work away and never touches data.
#
#   curl -sSfL "https://forge.ourworld.tf/api/v1/repos/blood_code/blood_lab/raw/scripts/hlab_build.sh?ref=development" | bash
#   ... | bash -s -- core                       # another deployment, or some apps
#   bash <blood_lab>/scripts/hlab_build.sh [OPTIONS] [DEPLOYMENT | APP...]
#
# Where the Forge asks for a login, it takes the first of: FORGE_KEY=<token>, the token that `lab` has here, and
# the login of git.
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

# Which apps and deployments there are, only hlab knows: `hlab deployments`.

BUILDS_URL="${HERO_BUILD_FARM_URL:-https://herobuilds.gent02.grid.tf}"
BUILDS_URL="${BUILDS_URL%/}"
# What hlab installs when nobody says what. The same as USUAL in packages/build/deployments.blood.
USUAL=workstation

BUILD=0
ONLY_HLAB=0
DRY_RUN=0
FORCE=0
LOCK=""
WANTED=()
FOR_HLAB=()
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
Usage: $(basename "$0") [OPTIONS] [DEPLOYMENT | APP...]

Brings this machine to hlab, and hlab brings the rest. All of it comes built from the build master.
With --build, or where there is no built hlab, it is built here: hlab install [DEPLOYMENT | APP...]
Without a name that is the usual deployment. Which there are: hlab deployments

Options:
  --branch <NAME>       Git branch to use for hlab (default: $HLAB_REF)
  --only-hlab           Stop when hlab is there
  --build               Build everything on this machine, to change the code. Gets Blood and the repos
  --pull                With --build, which it implies: also fast-forward the repos of the apps
  --no-start            Install the apps, and start nothing
  --force               Implies --build. Take the state of the Forge for blood_lab/blood_lib/blood_oschema/poraui. Local work
                        there is kept: changes in \`git stash\`, commits on a branch hlab_build_kept_<time>
  --dry-run             Print planned actions without modifying anything
  -h, --help            Show this help

Environment:
  HERO_BUILD_FARM_URL  The build master (default: https://herobuilds.gent02.grid.tf)
  FORGE_KEY   Token of the Forge, for when a repo is private (default: the login that is here)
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
            --build)
                BUILD=1; shift ;;
            --pull)
                BUILD=1; FOR_HLAB+=("$1"); shift ;;
            --no-start)
                FOR_HLAB+=("$1"); shift ;;
            --force)
                BUILD=1; FORCE=1; shift ;;
            --dry-run)
                DRY_RUN=1; shift ;;
            -h|--help)
                usage; exit 0 ;;
            # From when this script installed the apps itself.
            --apps)
                [ $# -ge 2 ] || die "--apps requires a space-separated list"
                # shellcheck disable=SC2206
                WANTED+=($2); shift 2 ;;
            --restart|--no-clean|--continue-on-error)
                warn "$1 is not needed any more: hlab install does this by itself"; shift ;;
            -*)
                die "unknown argument: $1 (use --help)" ;;
            *)
                WANTED+=("$1"); shift ;;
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
    [[ "$BUILDS_URL" =~ ^https?:// ]] || die "HERO_BUILD_FARM_URL must begin with https://: '$BUILDS_URL'"
    need_space 2
    if [ "$DRY_RUN" -eq 0 ]; then
        mkdir -p "$PATH_BIN" "$PATH_CODE"
        [ -w "$PATH_BIN" ] && [ -w "$PATH_CODE" ] || die "cannot write in $PATH_BIN or $PATH_CODE"
    fi
}

need_space() {
    local free
    free=$(df -Pk "$HOME" | awk 'NR == 2 {print int($4 / 1048576)}')
    [ "${free:-0}" -ge "$1" ] || die "only ${free:-0} GB is free on the disk of $HOME, and $1 GB is needed"
}

# ---------------------------------------------------------------------------
# The short way: hlab as the build master made it
# ---------------------------------------------------------------------------

sha256_of() { if has_cmd sha256sum; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1; }

# The programs are packed with zstd, and a new Ubuntu does not have it. Its package can be read without root.
# Says where zstd is, or nothing.
find_zstd() {
    if has_cmd zstd; then command -v zstd; return 0; fi
    local dir="${XDG_CACHE_HOME:-$HOME/.cache}/hlab_zstd"
    if [ ! -x "$dir/usr/bin/zstd" ] && has_cmd apt-get && has_cmd dpkg-deb; then
        rm -rf "$dir"; mkdir -p "$dir"
        (cd "$dir" && apt-get download zstd && dpkg-deb -x zstd_*.deb .) >/dev/null 2>&1 || true
    fi
    if "$dir/usr/bin/zstd" --version >/dev/null 2>&1; then echo "$dir/usr/bin/zstd"; fi
}

# get_program NAME ZSTD: puts it beside its place, checked and unpacked, as .NAME.hlab_build. Else 1, and says why.
get_program() {
    local name="$1" part="$PATH_BIN/.$1.hlab_build" code want
    # Without a finished build it waits until there is one.
    code=$(curl -sS --connect-timeout "$NET_TIMEOUT" --max-time 900 --retry 2 -D "$part.head" -o "$part.zst" -w '%{http_code}' \
        "$BUILDS_URL/packed/$FORGE_ORG/blood_lab/$HLAB_REF/intel/$name?timeout=600") || code="no answer"
    if [ "$code" != 200 ]; then
        warn "$name: the build master says $code$([ ! -s "$part.zst" ] || printf ': %s' "$(head -c 200 "$part.zst" | tr -cd '[:print:]')")"
        rm -f "$part".*; return 1
    fi
    want=$(tr -d '\r' < "$part.head" | sed -n 's/^x-hero-sha256: *//Ip' | tail -1)
    if [ -z "$want" ] || [ "$(sha256_of "$part.zst")" != "$want" ]; then
        rm -f "$part".*; die "$name: what came is not what the build master sent. Try again"
    fi
    if ! "$2" -dqf "$part.zst" -o "$part" || ! chmod 755 "$part"; then rm -f "$part" "$part".*; warn "$name: cannot be unpacked"; return 1; fi
    rm -f "$part".*
}

# 1: there is no built hlab for this machine, so it has to be built.
download_hlab() {
    STEP="download hlab"
    local host zstd
    host="$(uname -s) $(uname -m)"
    if [ "$host" != "Linux x86_64" ]; then say "There are no built programs for $host: everything is built here"; return 1; fi
    has_cmd curl || die "curl is not installed: sudo apt-get install curl ca-certificates"
    # hero_proc, under all services, is started in it.
    if [ "$ONLY_HLAB" -eq 0 ] && [[ " ${FOR_HLAB[*]-} " != *" --no-start "* ]] && ! has_cmd screen &&
       ! [ -S "$PATH_ROOT/var/sockets/local/hero_proc/rpc_bin.sock" ]; then
        die "screen is needed to start the services: sudo apt-get install screen"
    fi
    if [ "$DRY_RUN" -eq 1 ]; then say "[dry-run] download hlab and hlab_ui ($HLAB_REF) from $BUILDS_URL to $PATH_BIN"; return 0; fi
    zstd=$(find_zstd)
    [ -n "$zstd" ] || die "zstd is needed to unpack the programs: sudo apt-get install zstd (or build them here: --build)"
    say "Downloading hlab ($HLAB_REF) from $BUILDS_URL..."
    get_program hlab "$zstd" || { warn "hlab cannot be downloaded, so it is built here. That needs a compiler and some minutes"; return 1; }
    if [ -z "$("$PATH_BIN/.hlab.hlab_build" apps names 2>/dev/null)" ]; then
        rm -f "$PATH_BIN/.hlab.hlab_build"
        warn "the hlab of the build master does not run on this machine, so it is built here"
        return 1
    fi
    mv -f "$PATH_BIN/.hlab.hlab_build" "$PATH_BIN/hlab" || die "cannot write $PATH_BIN/hlab"
    # Its window: hlab does its work without.
    if get_program hlab_ui "$zstd"; then mv -f "$PATH_BIN/.hlab_ui.hlab_build" "$PATH_BIN/hlab_ui"; fi
    export PATH="$PATH_BIN:$PATH"
    ok "$("$PATH_BIN/hlab" --version) is in $PATH_BIN"
}

preflight() {
    STEP="pre-flight host checks"
    local os arch
    os=$(uname -s)
    arch=$(uname -m)
    say "Host: $os ($arch), target branch: $HLAB_REF"
    need_space 5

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
        # Said now, and not after ten minutes of downloads: these two are the only ones that need sudo.
        { [ -e /usr/include/stdio.h ] && compgen -G '/usr/lib/gcc/*/*/crtbegin.o' >/dev/null; } ||
            die "the files of the C library are not here: sudo apt-get install libc6-dev gcc"
        ok "Linux ($arch) host tools present"
    else
        die "unsupported OS: $os (Blood supports macOS arm64 and Linux)"
    fi
}

# ---------------------------------------------------------------------------
# Step 2: Clone or update a repo defensively onto $HLAB_REF
# ---------------------------------------------------------------------------

# The token for git, when there is one. It stays in the environment of this script and what it starts: never in an
# argument, an address or a file, where others could read it.
find_login() {
    STEP="look for a login of the Forge"
    [[ "$FORGE_URL" = https://* ]] || return 0
    if [ -z "${FORGE_KEY:-}" ] && [ -x "$HOME/.local/bin/lab" ]; then
        FORGE_KEY=$("$HOME/.local/bin/lab" secrets get FORGE_TOKEN 2>/dev/null </dev/null || true)
    fi
    case "${FORGE_KEY:-}" in
        *[[:space:]]*) die "FORGE_KEY is no token: it has a space or a line end in it" ;;
        "") say "No token (FORGE_KEY) found; git uses the login it has" ;;
        *)  export FORGE_KEY; ok "a token for $FORGE_URL is here" ;;
    esac
}

run_git_net() {
    local login=()
    # Only for our Forge: git asks this helper for no other address.
    if [ -n "${FORGE_KEY:-}" ]; then
        # shellcheck disable=SC2016
        login=(-c "credential.$FORGE_URL.helper=" -c "credential.$FORGE_URL.helper=!f() { [ \"\$1\" != get ] || printf 'username=oauth2\\npassword=%s\\n' \"\$FORGE_KEY\"; }; f")
    fi
    # Prevent git from hanging on interactive credential prompts or stalled TCP.
    GIT_TERMINAL_PROMPT=0 \
    git ${login[@]+"${login[@]}"} -c http.lowSpeedLimit=1000 -c http.lowSpeedTime="$NET_TIMEOUT" "$@"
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
            die "cannot clone $url (branch $HLAB_REF). Is it private? See FORGE_KEY in --help"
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
    local want_version="0.0.28"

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
# Step 5: the rest is for hlab
# ---------------------------------------------------------------------------

advise_path() {
    case ":$PATH:" in
        *":$PATH_BIN:"*) ;;
        *) say "Add to your shell profile: export PATH=\"$PATH_BIN:$BLOOD_LINK:\$PATH\"" ;;
    esac
}

main() {
    parse_args "$@"
    check_folders
    take_lock
    local ask names
    if [ "$BUILD" -eq 0 ] && download_hlab; then
        names=$(IFS=,; echo "${WANTED[*]-}")
        ask=(service "${names:-$USUAL}" --download ${FOR_HLAB[@]+"${FOR_HLAB[@]}"})
    else
        BUILD=1
        preflight
        find_login
        ensure_repo "blood_lib"
        ensure_repo "poraui"
        ensure_repo "blood_oschema"
        ensure_repo "blood_lab"
        ensure_blood_toolchain
        build_and_install_hlab
        ask=(install ${WANTED[@]+"${WANTED[@]}"} ${FOR_HLAB[@]+"${FOR_HLAB[@]}"})
    fi
    advise_path
    if [ "$ONLY_HLAB" -eq 1 ]; then ok "hlab is there. The rest: hlab ${ask[*]}"; return 0; fi

    STEP="hlab ${ask[0]}"
    if [ "$DRY_RUN" -eq 1 ]; then
        if [ "$BUILD" -eq 0 ]; then say "[dry-run] $PATH_BIN/hlab ${ask[*]}"; return 0; fi
        # On a new machine there is no hlab to ask yet, and an old one does not know `install`.
        if [ -x "$PATH_BIN/hlab" ] && "$PATH_BIN/hlab" help install >/dev/null 2>&1; then "$PATH_BIN/hlab" "${ask[@]}" --dry-run
        else say "[dry-run] $PATH_BIN/hlab ${ask[*]}"; fi
        return 0
    fi
    say "hlab does the rest: hlab ${ask[*]}"
    local code=0
    "$PATH_BIN/hlab" "${ask[@]}" || code=$?
    [ "$code" -eq 0 ] || { DIED=1; warn "not all is well, see above. Again: hlab ${ask[*]}"; exit "$code"; }
    ok "All is there."
    if [ "$BUILD" -eq 0 ]; then say "What is new later: hlab service ${ask[1]} --update"; fi
}

# Nothing here asks anything, and with `curl | bash` the input is this script.
main "$@" </dev/null
