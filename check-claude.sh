#!/bin/bash
# Checks that the Claude container is built, firewalled and signed in.
#
#   ./check.sh                 tests the firewall against your router
#   ./check.sh 10.1.2.3        tests it against an internal address
#   ./check.sh 10.1.2.3:8080   the same, on another port
#
# Keep this next to your compose file. Exits with 0 only if every check passes.
set -u
cd "$(dirname "$0")" || exit 1

failed=0
pass() { printf 'PASS  %s\n' "$1"; }
fail() { printf 'FAIL  %s\n      %s\n' "$1" "$2"; failed=1; }
finish() {
    echo
    if [ "$failed" -eq 0 ]; then echo "All checks passed."; else echo "Some checks did not pass."; fi
    exit "$failed"
}

# --- Docker and the image -------------------------------------------------
if ! docker info >/dev/null 2>&1; then
    fail "Docker is running" "Start Docker Desktop and try again."
    finish
fi
pass "Docker is running"

image=$(docker compose config --images | head -n 1)
entrypoint=$(docker image inspect "$image" --format '{{.Config.Entrypoint}}' 2>/dev/null)
if [ "$entrypoint" = "[/usr/local/sbin/entrypoint.sh]" ]; then
    pass "Image has the firewall startup script"
else
    fail "Image has the firewall startup script" "Run: docker compose build"
    finish
fi

# --- Pick an internal address and make sure this computer can reach it ----
target=${1:-}
if [ -z "$target" ]; then
    target=$(route -n get default 2>/dev/null | awk '/gateway:/ {print $2}')
fi

# Prints a connection time above zero if a connection was made, whatever the reply.
probe='curl -sk -o /dev/null -m 5 --noproxy "*" -w "%{time_connect}"'
connected() { case "$1" in ''|*[!0-9.,]*) return 1 ;; *[1-9]*) return 0 ;; *) return 1 ;; esac; }

host_result=""
if [ -n "$target" ]; then
    host_result=$(eval "$probe" '"http://$target"')
fi

# --- Run everything else in one container ---------------------------------
errors=$(mktemp)
trap 'rm -f "$errors"' EXIT
output=$(docker compose run --rm -T claude bash -c '
    probe() { '"$probe"' "$1"; }
    echo "internal=$(probe "http://$1")"
    echo "internet=$(probe https://github.com)"
    claude auth status >/dev/null 2>&1; echo "claude=$?"
    gh auth status >/dev/null 2>&1; echo "gh=$?"
    echo "done=yes"
' check "${target:-127.0.0.1:1}" </dev/null 2>"$errors")
value() { printf '%s\n' "$output" | tr -d '\r' | sed -n "s/^$1=//p"; }

if [ "$(value done)" != "yes" ]; then
    fail "Container starts" "Docker said:"
    tail -n 10 "$errors" | sed 's/^/      /'
    finish
fi
pass "Container starts"

# --- Results --------------------------------------------------------------
name="Internal network is blocked"
if connected "$(value internal)"; then
    fail "$name" "The container reached $target. Don't use it until this is fixed."
elif connected "$host_result"; then
    pass "$name ($target)"
else
    fail "$name" "Not tested: this computer can't reach ${target:-an internal address} either. Try: ./check.sh <internal-ip>:<port>"
fi

if connected "$(value internet)"; then
    pass "Internet is reachable"
else
    fail "Internet is reachable" "The container can't reach github.com. Check the dns: lines in your compose file."
fi

if [ "$(value claude)" = "0" ]; then
    pass "Claude is signed in"
else
    fail "Claude is signed in" "Run: docker compose run --rm claude"
fi

if [ "$(value gh)" = "0" ]; then
    pass "GitHub CLI is signed in"
else
    fail "GitHub CLI is signed in" "Run: docker compose run --rm claude gh auth login --hostname github.com --git-protocol ssh --skip-ssh-key"
fi

finish
