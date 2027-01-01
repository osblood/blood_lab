#!/usr/bin/env bash
# `hlab repo push` and conflicts, with real git repos and the real agent (claude). HLAB=target/hlab tests a build that is not installed.
set -euo pipefail
hlab=${HLAB:-$HOME/hero/bin/hlab}
root="$HOME/hero/var/test_hlab_push_$$"
mkdir -p "$root"
trap 'rm -rf "$root"' EXIT
bad() { echo "✗ $*" >&2; exit 1; }

# A checkout `mine` whose commit and that of the Forge changed the same line.
make_repo() {
    local d="$root/$1"; mkdir -p "$d"
    git init -q --bare -b development "$d/forge.git"
    git clone -q "$d/forge.git" "$d/mine" 2>/dev/null
    git -C "$d/mine" config user.name test; git -C "$d/mine" config user.email test@localhost
    git -C "$d/mine" checkout -q -b development
    printf '# Ports the program listens on\nports = [80]\n' > "$d/mine/conf.toml"
    git -C "$d/mine" add -A; git -C "$d/mine" commit -qm base; git -C "$d/mine" push -q origin development
    git clone -q "$d/forge.git" "$d/other"
    printf '# Ports the program listens on\nports = [80, 443]\n' > "$d/other/conf.toml"
    git -C "$d/other" -c user.name=test -c user.email=test@localhost commit -qam 'also listen on 443'
    git -C "$d/other" push -q origin development
    printf '# Ports the program listens on\nports = [80, 8080]\n' > "$d/mine/conf.toml"
    git -C "$d/mine" commit -qam 'also listen on 8080'
}
open_merge() { git -C "$1" fetch -q; ! git -C "$1" merge -q origin/development >/dev/null 2>&1 || bad "no conflict in $1"; }
solved() {
    [ ! -e "$1/.git/MERGE_HEAD" ] || bad "$2: the merge is still open: $3"
    grep -q 443 "$1/conf.toml" && grep -q 8080 "$1/conf.toml" || bad "$2: a side is lost: $(cat "$1/conf.toml")"
    ! grep -q '<<<<<<<' "$1/conf.toml" || bad "$2: markers are left"
    [ "$(git -C "$1" rev-list --parents -n1 HEAD | wc -w | tr -d ' ')" = 3 ] || bad "$2: HEAD is no merge"
    [ -z "$(git -C "$1" status --porcelain)" ] || bad "$2: the checkout is not clean"
}

no_agent() {
    make_repo undone; local d="$root/undone/mine" out was; was=$(git -C "$d" rev-parse HEAD)
    ! out=$("$hlab" repo push "$d" --no-agent 2>&1) || bad "no agent: it pushed"
    [ ! -e "$d/.git/MERGE_HEAD" ] && [ "$(git -C "$d" rev-parse HEAD)" = "$was" ] || bad "no agent: not undone: $out"
    echo "✓ --no-agent undoes the merge"
}
recent() {
    make_repo recent; local d="$root/recent/mine" out was; open_merge "$d"; was=$(cat "$d/conf.toml")
    ! out=$("$hlab" repo push "$d" 2>&1) || bad "recent: it pushed"
    [[ "$out" == *"maybe by another session"* ]] || bad "recent: $out"
    [ -e "$d/.git/MERGE_HEAD" ] && [ "$(cat "$d/conf.toml")" = "$was" ] || bad "recent: it was touched"
    echo "✓ a merge that somebody may be at work on is left alone"
}
fresh() {
    make_repo fresh; local d="$root/fresh/mine" out
    ! out=$("$hlab" repo push "$d" 2>&1) || bad "fresh: it pushed a merge that nobody built"
    solved "$d" fresh "$out"
    out=$("$hlab" repo push "$d" 2>&1) || bad "fresh, second push: $out"
    [ "$(git -C "$root/fresh/forge.git" rev-parse development)" = "$(git -C "$d" rev-parse HEAD)" ] || bad "fresh: not on the Forge"
    echo "✓ an agent solves a conflict, and the next push brings it to the Forge"
}
left_behind() {
    make_repo left; local d="$root/left/mine" out; open_merge "$d"
    touch -t 202601010000 "$d/.git/MERGE_HEAD" "$d/conf.toml"
    ! out=$("$hlab" repo push "$d" 2>&1) || bad "left behind: it pushed"
    solved "$d" "left behind" "$out"
    echo "✓ a merge that was left behind is solved"
}

pids=()
for t in no_agent recent fresh left_behind; do "$t" & pids+=($!); done
rc=0; for p in "${pids[@]}"; do wait "$p" || rc=1; done
exit $rc
