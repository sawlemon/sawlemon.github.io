#!/bin/sh
# Monthly BookOrbit -> portfolio books sync (OpenCode automation, this Mac).
#
# Invoked by the OpenCode automation "Monthly BookOrbit portfolio sync"
# (cron: 1st monthly, 09:15 Asia/Kolkata; shell action). Reads read/reading
# books from BookOrbit on hplaptop over SSH, merges them into
# src/data/books.json (BookOrbit upserts; existing entries absent from
# BookOrbit are kept as history, never deleted), and opens a PR to main
# with auto-merge enabled (merges itself once CI passes). Signals the owner
# via hplaptop's signal-owner-send.py with the PR link. No deploy key, no
# PAT: uses this Mac's existing gh/SSH auth (git@github.com via
# ~/.ssh/id_ed25519_sawlemon).
#
# Pass --quiet to suppress all Signal notifications (success and failure);
# the PR, logs and exit status are unchanged. Used by the scheduled OpenCode
# job so it runs without any proactive notification.
#
# Set BOOKS_SYNC_DRY_RUN=1 to only fetch + merge in memory and report;
# nothing is written, committed, or pushed.
set -u

QUIET=0
if [ "$#" -gt 1 ]; then
    echo "usage: $0 [--quiet]" >&2
    exit 2
fi
case "${1:-}" in
    --quiet) QUIET=1 ;;
    "") ;;
    *) echo "usage: $0 [--quiet]" >&2; exit 2 ;;
esac

REPO="/Users/sala/Downloads/Personal/Projects/sawlemon.github.io"
LOG_DIR="$HOME/Library/Logs/sawlemon-books-sync"
LOCK_DIR="$LOG_DIR/.lock"
GH_REPO="sawlemon/sawlemon.github.io"

mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/sync-$(date +%Y%m%d-%H%M%S).log"
exec >>"$LOG_FILE" 2>&1
ln -sf "$LOG_FILE" "$LOG_DIR/latest.log"

echo "=== $(date '+%Y-%m-%d %H:%M:%S %z') monthly books sync ==="

notify() {
    # Best-effort Signal via hplaptop; never fail the run over it.
    if [ "$QUIET" = "1" ]; then
        return 0
    fi
    printf '%s\n' "$1" | ssh -o BatchMode=yes -o ConnectTimeout=10 hplaptop \
        '$HOME/scripts/signal-owner-send.py' >/dev/null 2>&1 || true
}

fail() {
    echo "FAILED: $*"
    notify "Portfolio books sync failed: $* (see ~/Library/Logs/sawlemon-books-sync/latest.log on this Mac)"
    exit 1
}

export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

cd "$REPO" || fail "cannot cd to $REPO"
command -v gh >/dev/null || fail "gh not found on PATH=$PATH"
command -v python3 >/dev/null || fail "python3 not found on PATH=$PATH"

# Single-instance lock (atomic mkdir). Steal locks older than 2 hours.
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

[ "$(git branch --show-current)" = "main" ] || fail "not on main (refusing to switch branches unattended)"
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

# Fetch BookOrbit read/reading books from hplaptop (export-only query; the
# read-only key on hplaptop is untouched).
EXPORT=$(mktemp "${TMPDIR:-/tmp}/bookorbit-export.XXXXXX.json") || fail "mktemp failed"
trap 'rm -f "$EXPORT"; rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT INT TERM

SQL_FILE=$(mktemp "${TMPDIR:-/tmp}/bookorbit-query.XXXXXX.sql") || fail "mktemp failed"
trap 'rm -f "$EXPORT" "$SQL_FILE"; rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT INT TERM
cat > "$SQL_FILE" <<'SQL'
SELECT json_agg(row_to_json(t)) FROM (
  SELECT b.id::text AS id,
         coalesce(nullif(m.title, ''), b.folder_path) AS title,
         coalesce(array_to_string(a.authors, ', '), '') AS author,
         CASE WHEN u.status = 'read' THEN 'read' ELSE 'currently-reading' END AS status,
         CASE WHEN u.finished_at IS NULL THEN NULL
              ELSE to_char(u.finished_at AT TIME ZONE 'Asia/Kolkata', 'YYYY-MM-DD') END AS "readDate",
         to_char(coalesce(u.started_at, b.added_at) AT TIME ZONE 'Asia/Kolkata', 'YYYY-MM-DD') AS "dateAdded",
         m.published_year AS "publishedYear",
         m.page_count AS pages,
         coalesce(f.format, '') AS format,
         CASE WHEN u.status = 'reading' THEN 1 ELSE NULL END AS "currentPosition"
  FROM user_book_status u
  JOIN books b ON b.id = u.book_id AND b.status = 'present'
  LEFT JOIN book_metadata m ON m.book_id = b.id
  LEFT JOIN LATERAL (
    SELECT array_agg(a.name ORDER BY ba.display_order, a.id) AS authors
    FROM book_authors ba JOIN authors a ON a.id = ba.author_id WHERE ba.book_id = u.book_id
  ) a ON true
  LEFT JOIN LATERAL (
    SELECT bf.format FROM book_files bf
    WHERE bf.book_id = b.id AND bf.role = 'content' ORDER BY bf.sort_order, bf.id LIMIT 1
  ) f ON true
  WHERE u.status IN ('read', 'reading')
) t;
SQL
ssh -o BatchMode=yes -o ConnectTimeout=15 hplaptop \
    'docker exec -i bookorbit-postgres-1 psql -U bookorbit -d bookorbit -At' \
    < "$SQL_FILE" > "$EXPORT" || fail "BookOrbit export from hplaptop failed"
[ -s "$EXPORT" ] || fail "BookOrbit export was empty"

BOOK_COUNT=$(python3 -c "import json,sys; d=json.load(open(sys.argv[1])); print(len(d) if isinstance(d, list) else 0)" "$EXPORT") \
    || fail "BookOrbit export is not valid JSON"
[ "$BOOK_COUNT" != "0" ] || fail "BookOrbit returned 0 read/reading books; leaving books.json untouched"

if [ "${BOOKS_SYNC_DRY_RUN:-}" = "1" ]; then
    echo "DRY RUN: $BOOK_COUNT BookOrbit books fetched; would merge into src/data/books.json and open a PR"
    echo "=== dry run passed $(date '+%Y-%m-%d %H:%M:%S %z') ==="
    exit 0
fi

python3 scripts/build-books-data.py "$EXPORT" || fail "books merge failed"

git diff --quiet -- src/data/books.json && { echo "no change; nothing to PR"; echo "=== no-op $(date '+%Y-%m-%d %H:%M:%S %z') ==="; exit 0; }

READING=$(python3 -c "import json; d=json.load(open('src/data/books.json')); print(sum(1 for b in d['books'] if b['status']=='currently-reading'))")
TOTAL=$(python3 -c "import json; print(len(json.load(open('src/data/books.json'))['books']))")
TODAY=$(date +%Y-%m-%d)
BRANCH="books/monthly-sync-$TODAY"

git checkout -b "$BRANCH" || fail "creating branch $BRANCH failed"
git add src/data/books.json || fail "staging books.json failed"
git commit -m "books: monthly sync from BookOrbit ($TODAY)" || fail "commit failed"
git push -u origin "$BRANCH" >/dev/null 2>&1 || fail "pushing $BRANCH failed"

PR_URL=$(gh pr create --repo "$GH_REPO" --base main --head "$BRANCH" \
    --title "Monthly books sync from BookOrbit ($TODAY)" \
    --body "Automated monthly sync: BookOrbit read/reading books merged into \`src/data/books.json\` ($TOTAL books, $READING currently reading). Existing books absent from BookOrbit are kept as history. Auto-merge is enabled; merges once CI passes." 2>&1) \
    || fail "gh pr create failed"
PR_URL=$(printf '%s\n' "$PR_URL" | tail -1)
echo "PR created: $PR_URL"

gh pr merge --auto --merge --repo "$GH_REPO" "$BRANCH" >/dev/null 2>&1 \
    || echo "WARNING: could not enable auto-merge on $BRANCH (PR left for manual merge)"

git checkout main >/dev/null 2>&1 || true
git branch -D "$BRANCH" >/dev/null 2>&1 || true

notify "Portfolio books sync · $TODAY
$TOTAL books ($READING currently reading) from BookOrbit.
PR (auto-merge after CI): $PR_URL"

echo "done: $PR_URL"
echo "=== success $(date '+%Y-%m-%d %H:%M:%S %z') ==="
