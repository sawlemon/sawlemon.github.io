#!/bin/sh
# Monthly unattended Apple Music Replay refresh.
#
# Invoked by the OpenCode automation "Monthly Apple Music portfolio refresh"
# (cron: 5th monthly, 10:00; shell action). A launchd job cannot run this:
# the repo lives under ~/Downloads, which TCC denies to launchd-spawned
# processes ("Operation not permitted" on any repo access). Aligns local
# main with origin/main,
# then runs the pipeline's default auto-publish path (fetch, validate,
# canonicalize, commit only src/data/music.json, push main). Refuses — with a
# log line and a notification — on a dirty tree, wrong branch, or diverged
# main, matching the pipeline's own preflight guards.
#
# Set MUSIC_REFRESH_MONTHLY_DRY_RUN=1 to run only the preflight/alignment
# checks without touching Apple Music or Git history.
set -u

REPO="/Users/sala/Downloads/Personal/Projects/sawlemon.github.io"
LOG_DIR="$HOME/Library/Logs/sawlemon-music-refresh"
LOCK_DIR="$LOG_DIR/.lock"

mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/refresh-$(date +%Y%m%d-%H%M%S).log"
exec >>"$LOG_FILE" 2>&1
ln -sf "$LOG_FILE" "$LOG_DIR/latest.log"

echo "=== $(date '+%Y-%m-%d %H:%M:%S %z') monthly music refresh ==="

notify() {
    # Best-effort macOS notification; never fail the run over it.
    /usr/bin/osascript -e "display notification \"$1\" with title \"Monthly music refresh\"" >/dev/null 2>&1 || true
}

fail() {
    echo "FAILED: $*"
    notify "Failed: $* (see ~/Library/Logs/sawlemon-music-refresh/latest.log)"
    exit 1
}

# launchd provides a minimal PATH; node/npm live in Homebrew here.
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

cd "$REPO" || fail "cannot cd to $REPO"
command -v npm >/dev/null || fail "npm not found on PATH=$PATH"

# Single-instance lock (atomic mkdir). Steal locks older than 2 hours so a
# hard-killed run cannot wedge every future run.
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    if [ -n "$(find "$LOCK_DIR" -maxdepth 0 -mmin +120 2>/dev/null)" ]; then
        echo "removing stale lock older than 2 hours"
        rmdir "$LOCK_DIR" 2>/dev/null || true
        mkdir "$LOCK_DIR" 2>/dev/null || { echo "another run holds the lock; exiting"; exit 0; }
    else
        echo "another run holds the lock; exiting"
        exit 0
    fi
fi
trap 'rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT INT TERM

[ "$(git branch --show-current)" = "main" ] || fail "not on main (refusing to auto-align another branch)"
[ -z "$(git status --porcelain)" ] || fail "working tree not clean: $(git status --porcelain | tr '\n' '; ')"

git fetch origin main || fail "git fetch origin main failed"

LOCAL=$(git rev-parse HEAD)
REMOTE=$(git rev-parse origin/main)
if [ "$LOCAL" != "$REMOTE" ]; then
    if git merge-base --is-ancestor HEAD origin/main; then
        echo "local main behind origin/main; fast-forwarding"
        git merge --ff-only origin/main || fail "fast-forward to origin/main failed"
    else
        fail "local main (${LOCAL}) diverged from origin/main (${REMOTE}); resolve manually"
    fi
fi

if [ "${MUSIC_REFRESH_MONTHLY_DRY_RUN:-}" = "1" ]; then
    echo "DRY RUN: preflight/alignment OK on $(git rev-parse --short HEAD); would run: npm run music:refresh"
    echo "=== dry run passed $(date '+%Y-%m-%d %H:%M:%S %z') ==="
    exit 0
fi

# Default pipeline path: strict preflight, fetch, validate, publish,
# commit only src/data/music.json, push main, verify remote head.
npm run music:refresh || fail "npm run music:refresh failed (see log above)"

echo "done: $(git log -1 --format='%h %s')"
notify "Portfolio music data refreshed and pushed."
echo "=== success $(date '+%Y-%m-%d %H:%M:%S %z') ==="
