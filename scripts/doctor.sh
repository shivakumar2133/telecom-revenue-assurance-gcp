#!/usr/bin/env bash
# Checks that this machine has what the project needs.
# Exit code 0 = ready, 1 = something is missing.
set -uo pipefail

# cron starts with a very short PATH, so add the folder uv installs into
export PATH="$HOME/.local/bin:$PATH"

failures=0

check() {
  local label="$1"
  shift
  if "$@" >/dev/null 2>&1; then
    echo "PASS  $label"
  else
    echo "FAIL  $label"
    failures=$((failures + 1))
  fi
}

echo "Doctor run at $(date -u '+%Y-%m-%d %H:%M:%S') UTC"
check "git is installed"          git --version
check "git name is set"           git config --global user.name
check "git email is set"          git config --global user.email
check "make is installed"         make --version
check "uv is installed"           uv --version
check "Python 3.12 is available"  uv python find 3.12
check "Docker engine is running"  docker info

if [ "$failures" -gt 0 ]; then
  echo "$failures check(s) failed"
  exit 1
fi
echo "All checks passed"
