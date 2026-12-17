#!/usr/bin/env bash
# Run WeKan's own browser tests against WeLite's HTML5 view - locally only.
#
#   bash tests/wkui/run.sh [playwright args...]
#   WEKAN_PLAYWRIGHT_PROJECT=webkit bash tests/wkui/run.sh [playwright args...]
#   WELITE_WKUI_BACKEND=cli bash tests/wkui/run.sh [playwright args...]
#   bash tests/wkui/run.sh --rollover-restart
#   WELITE_TEST_EMBEDDED=1 bash tests/wkui/run.sh office-attachment.e2e.js
#     Embedded builds also need fpcres (FPCRES).

# Keep the default single worker for scrum-snapshot-limits.e2e.js. The
# 10,001-card case timed out during initial navigation when run concurrently
# with the other large fixtures, then passed with one worker.
#
# Builds WeLite (linked SQLite by default), starts FerretDB on a fresh data directory -
# the local tenant's files/db, where WeLite in shared mode reads the same
# SQLite store - and runs Playwright with tests/wkui/pwconf.js. WeKan's
# helpers/db.js seeds users and boards through FerretDB, and Weddy's
# helpers/auth.js signs in with the meteor_login_token cookie.
#
# Tools (WeKan's .tools, two levels above this checkout): node-*/bin,
# ms-playwright, a SQLite-enabled FerretDB (FERRETDB), and Weddy's prepared
# tests/wekan (WEDDY_WEKAN_TESTS). FPC defaults to the sandbox compiler on
# Linux when installed, or fpc on PATH.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TOOLS="${TOOLS:-$(cd "$ROOT/../.." && pwd)}"
export TMPDIR="${TMPDIR:-$TOOLS/tmp}"; mkdir -p "$TMPDIR"
for n in "$TOOLS"/node-v*/bin; do [ -x "$n/node" ] && PATH="$n:$PATH"; done
export PATH
command -v node >/dev/null || { echo "run.sh: Node.js is needed to run the tests" >&2; exit 1; }
export WEDDY_WEKAN_TESTS="${WEDDY_WEKAN_TESTS:-$TOOLS/w/weddy/tests/wekan}"
[ -d "$WEDDY_WEKAN_TESTS/node_modules/@playwright/test" ] || {
  echo "run.sh: $WEDDY_WEKAN_TESTS has no node_modules: run Weddy's tests/wekan/run.sh once" >&2; exit 1; }
if [ -z "${FERRETDB:-}" ]; then
  FERRETDB="$TOOLS/ferretdb-test/ferretdb"
  for candidate in "$FERRETDB" "$TOOLS/w/FerretDB/bin/ferretdb-sqlite" "$TOOLS/w/FerretDB/bin/ferretdb"; do
    if [ -x "$candidate" ]; then FERRETDB="$candidate"; break; fi
  done
fi
[ -x "$FERRETDB" ] || { echo "run.sh: no FerretDB at $FERRETDB (FERRETDB)" >&2; exit 1; }
export WEKAN_PLAYWRIGHT_TARGET=welite-html5
export WEKAN_EXPECT_CANONICAL_PRESETS=1
export PLAYWRIGHT_BROWSERS_PATH="${PLAYWRIGHT_BROWSERS_PATH:-$TOOLS/ms-playwright}"

WORK="$(mktemp -d "$TMPDIR/welite-wkui.XXXXXX")"
FPID=
WPID=
WEDDY_PID=
cleanup() {
  if [ -z "$WEDDY_PID" ] && [ -f "$WORK/weddy.pid" ]; then WEDDY_PID="$(cat "$WORK/weddy.pid")"; fi
  for pid in ${AZURE_PID:-} ${GCS_PID:-} ${S3_PID:-} ${DAV_PID:-} "$WPID" "$FPID" "$WEDDY_PID"; do
    [ -n "$pid" ] || continue
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  done
  rm -rf "$WORK"
}
trap cleanup EXIT
LOG_DIR="${LOG_DIR:-$TOOLS/log/welite-wkui/$(date +%Y-%m-%d_%H-%M-%S)}"; mkdir -p "$LOG_DIR"

# Build.
if [ -z "${FPC:-}" ]; then
  FPC=fpc
  cfg="$TOOLS/bin/fpcupdeluxe/fpc/bin/$(uname -m)-linux/fpc.cfg"
  if [ "$(uname -s)" = Linux ] &&
     [ -r "$cfg" ] && [ -x "${cfg%/fpc.cfg}/fpc" ]; then
    FPC="$WORK/fpc"
    orig="$(sed -n 's#^-FM\(.*\)/fpc/share/unicode/$#\1#p' "$cfg" | head -n 1)"
    sed "s#$orig#$TOOLS/bin/fpcupdeluxe#g" "$cfg" > "$WORK/fpc.cfg"
    printf '#!/bin/sh\nexec "%s" -n "@%s" "$@"\n' "${cfg%/fpc.cfg}/fpc" "$WORK/fpc.cfg" > "$FPC"; chmod +x "$FPC"
  fi
fi
command -v "$FPC" >/dev/null || { echo "run.sh: Free Pascal compiler not found: $FPC (FPC)" >&2; exit 1; }
backend="${WELITE_WKUI_BACKEND:-linked}"
case "$backend" in
  linked|cli) ;;
  *) echo "run.sh: WELITE_WKUI_BACKEND must be linked or cli" >&2; exit 1 ;;
esac
mkdir -p "$WORK/build"
source="$ROOT/src/wlhttp.lpr"
flags=()
if [ "${WELITE_TEST_EMBEDDED:-0}" = 1 ]; then
  (
    cd "$ROOT"
    python3 releases/genasset.py "$WORK/build/wlassets.pas" "$WORK/build/wlpublic.rc"
    cd "$WORK/build"
    "${FPCRES:-fpcres}" wlpublic.rc -o wlpublic.res -of res
    cp "$source" .
  )
  source="$WORK/build/wlhttp.lpr"
  flags=(-dWLEMBED "-Fu$ROOT/src")
  export WELITE_TEST_OFFICE=1
fi
if [ "$backend" = cli ]; then
  if ! sqlite3 -batch -noheader :memory: "SELECT sqlite_compileoption_used('OMIT_LOAD_EXTENSION');" | grep -qx 0; then
    echo "run.sh: CLI mode requires sqlite3 with extension loading on PATH" >&2
    exit 1
  fi
  mkdir "$WORK/ext"
  "$FPC" -B -Cg -dWLSQLEXT "-Fu$ROOT/src" "-FU$WORK/ext" "-o$WORK/ext/wlfunc.so" "$ROOT/src/wlfunc.lpr" > "$LOG_DIR/welite-extension.log" 2>&1 || {
    tail -n 20 "$LOG_DIR/welite-extension.log" >&2; exit 1; }
  export WELITE_SQLITE_EXT="$WORK/ext/wlfunc.so"
  flags+=(-dWLDB_CLI)
fi
"$FPC" -B ${flags[@]+"${flags[@]}"} -FU"$WORK/build" -FE"$WORK/build" "$source" > "$LOG_DIR/welite-build.log" 2>&1 || {
  tail -n 20 "$LOG_DIR/welite-build.log" >&2; exit 1; }

free_port() { node -e 'const s=require("net").createServer().listen(0,"127.0.0.1",()=>{console.log(s.address().port);s.close()})'; }
PORT="$(free_port)"; DBPORT="$(free_port)"; DEBUGPORT="$(free_port)"
DB="$WORK/data/local/files/db"; mkdir -p "$DB" "$WORK/state"
"$FERRETDB" --handler=sqlite --sqlite-url="file://$DB/" --state-dir="$WORK/state" \
  --listen-addr="127.0.0.1:$DBPORT" --debug-addr="127.0.0.1:$DEBUGPORT" --log-level=ERROR --telemetry=disable \
  > "$LOG_DIR/ferretdb.log" 2>&1 &
FPID=$!
# FerretDB first, and its collections (the same as tests/shrhttp.py creates):
# FerretDB makes the store, and WeLite installs its projections on it.
node -e '
const { MongoClient } = require(process.argv[1]);
(async () => {
  const c = new MongoClient(process.argv[2], { serverSelectionTimeoutMS: 20000 });
  for (let i = 0; ; i++) { try { await c.connect(); break; } catch (e) { if (i > 100) throw e; await new Promise(r => setTimeout(r, 100)); } }
  const db = c.db("wekan");
  for (const name of ["boards","swimlanes","lists","cards","card_comments","checklists","checklistItems","customFields","users","activities","attachments",
                      "rules","triggers","actions","integrations","eventlog","savedCardFilters","scrumSnapshotRows","org","team","settings",
                      "changeHistory","shortPasswordLogins","recoveryEvents","scrumSprints","scrumReleases","scrumEvents",
                      "scrumDailySnapshots","scrumImportSteps"])
    await db.createCollection(name).catch(e => { if (!/already exists/i.test(e.message)) throw e; });
  // WeKan collectionBootstrap.js, as WeKan (and Weddy) run it when they make
  // the store WeLite shares: the Admin Panel account switches, off.
  for (const [i, id] of ["accounts-allowEmailChange", "accounts-allowUserNameChange", "accounts-allowUserDelete"].entries())
    await db.collection("accountSettings").updateOne({ _id: id }, { $setOnInsert: { booleanValue: false, sort: i === 1 ? 1 : 0 } }, { upsert: true });
  // ...and the site settings document WeKan makes at startup (server/models/settings.js).
  if (!(await db.collection("settings").findOne({})))
    await db.collection("settings").insertOne({ _id: "wkui-settings", disableRegistration: false, createdAt: new Date(), modifiedAt: new Date(),
      displayAuthenticationMethod: true, defaultAuthenticationMethod: "password" });
  await c.close();
})().catch(e => { console.error(e.message); process.exit(1); });
' "$WEDDY_WEKAN_TESTS/node_modules/mongodb" "mongodb://127.0.0.1:$DBPORT/wekan" >> "$LOG_DIR/ferretdb.log" 2>&1 || {
  echo "run.sh: FerretDB did not create the collections:" >&2; tail -n 20 "$LOG_DIR/ferretdb.log" >&2; exit 1; }
PUBLIC_DIR="$ROOT/public"
if [ "${WELITE_TEST_EMBEDDED:-0}" = 1 ]; then
  PUBLIC_DIR="$WORK/absent-public"
elif [ -n "${WELITE_OFFICE_VIEWER_DIR:-}" ]; then
  PUBLIC_DIR="$WORK/public"
  mkdir -p "$PUBLIC_DIR"
  cp -R "$ROOT/public/." "$PUBLIC_DIR/"
  bash "$WEDDY_WEKAN_TESTS/../../releases/stage-office.sh" "$WELITE_OFFICE_VIEWER_DIR" "$PUBLIC_DIR/static"
fi

export WELITE_DATA="$WORK/data" WELITE_SHARED=1 WELITE_PORT="$PORT" \
  WELITE_SCHEMA="$ROOT/src/schema.sql" WELITE_DESIGNER="$ROOT/src/designer.sql" \
  WELITE_PUBLIC="$PUBLIC_DIR" WELITE_I18N="$ROOT/i18n"
# Keep object-storage mail fixtures local and isolated from configured remotes.
mkdir -p "$WORK/rule-object-bin"
cat > "$WORK/rule-object-bin/rclone" <<'RULE_OBJECT'
#!/bin/sh
[ "$#" -eq 13 ] && [ "$1" = cat ] && [ "$2" = --count ] && [ "$3" -le 8388609 ] || exit 1
for source do :; done
case "$source" in
  fixtures3:release.txt) printf 'object s3' ;;
  fixtures3:fixtures/release.txt) exec "$WELITE_RULE_REAL_RCLONE" "$@" ;;
  fixtureazure:release.txt) printf 'object azure' ;;
  fixtureazure:fixtures/release.txt) exec "$WELITE_RULE_REAL_RCLONE" "$@" ;;
  fixturegcs:release.txt) printf 'object gcs' ;;
  fixturegcs:fixtures/release.txt) exec "$WELITE_RULE_REAL_RCLONE" "$@" ;;
  fixturewebdav:release.txt)
    if [ -n "${WELITE_RULE_REAL_RCLONE:-}" ]; then exec "$WELITE_RULE_REAL_RCLONE" "$@"; fi
    printf 'object webdav' ;;
  *) exit 1 ;;
esac
RULE_OBJECT
chmod +x "$WORK/rule-object-bin/rclone"
export WELITE_RULE_OBJECT_FIXTURE=1
S3_REMOTE=fixtures3:
if [ "${WELITE_RULE_REAL_S3:-0}" = 1 ]; then
  : "${WELITE_RULE_REAL_RCLONE:?Set WELITE_RULE_REAL_RCLONE to an rclone executable with S3 support}"
  S3_PORT="$(free_port)"
  mkdir -p "$WORK/rule-object-s3/fixtures"
  printf 'object s3' > "$WORK/rule-object-s3/fixtures/release.txt"
  "$WELITE_RULE_REAL_RCLONE" serve s3 "$WORK/rule-object-s3" --read-only --addr "127.0.0.1:$S3_PORT" \
    --auth-key fixture,local-fixture-only > "$LOG_DIR/rule-object-s3.log" 2>&1 &
  S3_PID=$!
  export RCLONE_CONFIG_FIXTURES3_TYPE=s3 RCLONE_CONFIG_FIXTURES3_PROVIDER=Other
  export RCLONE_CONFIG_FIXTURES3_ENDPOINT="http://127.0.0.1:$S3_PORT"
  export RCLONE_CONFIG_FIXTURES3_ACCESS_KEY_ID=fixture RCLONE_CONFIG_FIXTURES3_SECRET_ACCESS_KEY=local-fixture-only
  export RCLONE_CONFIG_FIXTURES3_FORCE_PATH_STYLE=true
  S3_REMOTE=fixtures3:fixtures
  for _ in $(seq 1 50); do
    if curl -s -o /dev/null "$RCLONE_CONFIG_FIXTURES3_ENDPOINT"; then break; fi
    sleep 0.1
  done
fi
AZURE_REMOTE=fixtureazure:
if [ -n "${WELITE_RULE_AZURITE_BLOB:-}" ]; then
  : "${WELITE_RULE_REAL_RCLONE:?Set WELITE_RULE_REAL_RCLONE to an rclone executable with Azure Blob support}"
  AZURE_PORT="$(free_port)"
  mkdir -p "$WORK/rule-object-azure" "$WORK/azurite"
  printf 'object azure' > "$WORK/rule-object-azure/release.txt"
  (unset AZURITE_ACCOUNTS; exec "$WELITE_RULE_AZURITE_BLOB" --blobHost 127.0.0.1 --blobPort "$AZURE_PORT" \
    --location "$WORK/azurite" --skipApiVersionCheck) > "$LOG_DIR/rule-object-azure.log" 2>&1 &
  AZURE_PID=$!
  export RCLONE_CONFIG_FIXTUREAZURE_TYPE=azureblob RCLONE_CONFIG_FIXTUREAZURE_USE_EMULATOR=true
  export RCLONE_CONFIG_FIXTUREAZURE_ENDPOINT="http://127.0.0.1:$AZURE_PORT/devstoreaccount1"
  AZURE_REMOTE=fixtureazure:fixtures
  for _ in $(seq 1 50); do
    if curl -s -o /dev/null "$RCLONE_CONFIG_FIXTUREAZURE_ENDPOINT"; then break; fi
    sleep 0.1
  done
  "$WELITE_RULE_REAL_RCLONE" copy "$WORK/rule-object-azure" "$AZURE_REMOTE"
fi
GCS_REMOTE=fixturegcs:
if [ -n "${WELITE_RULE_FAKE_GCS_SERVER:-}" ]; then
  : "${WELITE_RULE_REAL_RCLONE:?Set WELITE_RULE_REAL_RCLONE to an rclone executable with GCS support}"
  GCS_PORT="$(free_port)"
  mkdir -p "$WORK/rule-object-gcs/fixtures"
  printf 'object gcs' > "$WORK/rule-object-gcs/fixtures/release.txt"
  export RCLONE_CONFIG_FIXTUREGCS_TYPE='google cloud storage' RCLONE_CONFIG_FIXTUREGCS_ANONYMOUS=true
  export RCLONE_CONFIG_FIXTUREGCS_ENDPOINT="http://127.0.0.1:$GCS_PORT/storage/v1/"
  "$WELITE_RULE_FAKE_GCS_SERVER" -scheme http -host 127.0.0.1 -port "$GCS_PORT" -backend memory \
    -data "$WORK/rule-object-gcs" -external-url "http://127.0.0.1:$GCS_PORT" > "$LOG_DIR/rule-object-gcs.log" 2>&1 &
  GCS_PID=$!
  GCS_REMOTE=fixturegcs:fixtures
  for _ in $(seq 1 50); do
    if curl -fs -o /dev/null "${RCLONE_CONFIG_FIXTUREGCS_ENDPOINT}b/fixtures/o/release.txt"; then break; fi
    sleep 0.1
  done
fi
if [ -n "${WELITE_RULE_REAL_RCLONE:-}" ]; then
  DAV_PORT="$(free_port)"
  mkdir -p "$WORK/rule-object-webdav"
  printf 'object webdav' > "$WORK/rule-object-webdav/release.txt"
  "$WELITE_RULE_REAL_RCLONE" serve webdav "$WORK/rule-object-webdav" --read-only --addr "127.0.0.1:$DAV_PORT" > "$LOG_DIR/rule-object-webdav.log" 2>&1 &
  DAV_PID=$!
  export RCLONE_CONFIG_FIXTUREWEBDAV_TYPE=webdav
  export RCLONE_CONFIG_FIXTUREWEBDAV_URL="http://127.0.0.1:$DAV_PORT"
  export RCLONE_CONFIG_FIXTUREWEBDAV_VENDOR=other
  for _ in $(seq 1 50); do
    if curl -fs -o /dev/null "$RCLONE_CONFIG_FIXTUREWEBDAV_URL/release.txt"; then break; fi
    sleep 0.1
  done
fi
start_welite() {
  ( cd "$WORK" && PATH="$WORK/rule-object-bin:$PATH" \
    WELITE_WEKAN_OBJECT_REMOTES="{\"tenants\":{\"local\":{\"s3\":\"$S3_REMOTE\",\"azure\":\"$AZURE_REMOTE\",\"gcs\":\"$GCS_REMOTE\",\"webdav\":\"fixturewebdav:\"}}}" \
    exec "$WORK/build/wlhttp" ) >> "$LOG_DIR/welite-server.log" 2>&1 &
  WPID=$!
  for _ in $(seq 1 100); do
    curl -fsS -o /dev/null "http://127.0.0.1:$PORT/sign-in" 2>/dev/null && break
    kill -0 "$WPID" 2>/dev/null || { echo "run.sh: WeLite exited:" >&2; tail -n 20 "$LOG_DIR/welite-server.log" >&2; exit 1; }
    sleep 0.2
  done
}
start_welite

export WEKAN_BASE_URL="http://127.0.0.1:$PORT" WEKAN_MONGO_URL="mongodb://127.0.0.1:$DBPORT/wekan"
export WEKAN_FILES_PATH="$WORK/data/local/files"
export WELITE_ATTACHMENT_FIXTURE_DIR="$WORK/data/local/files/attachme"
export WELITE_TEST_RESULTS="$LOG_DIR/test-results"
if [ -n "${WEDDY_RECEIPT_BINARY:-}" ]; then
  WEDDY_PORT="$(free_port)"
  cat > "$WORK/Caddyfile" <<CADDY
{
  admin off
  persist_config off
  wekan {
    data $WORK/data/local
  }
}
http://127.0.0.1:$WEDDY_PORT {
  wekan
}
CADDY
  # Serve the shared queue through Weddy while Playwright uses WeLite's UI.
  export WEKAN_TEST_SMTP_PORT="$(free_port)"
  export WEDDY_RECEIPT_URL="http://127.0.0.1:$WEDDY_PORT"
  export WELITE_START_RECEIPT_WORKER="$WORK/start-receipt-worker"
  cat > "$WELITE_START_RECEIPT_WORKER" <<'START_WORKER'
#!/usr/bin/env bash
set -e
  MAIL_URL="smtp://127.0.0.1:$WEKAN_TEST_SMTP_PORT" "$WEDDY_RECEIPT_BINARY" run --config "$WORK/Caddyfile" --adapter caddyfile > "$LOG_DIR/weddy-receipt.log" 2>&1 &
  worker_pid=$!
  printf '%s\n' "$worker_pid" > "$WORK/weddy.pid"

  for _ in $(seq 1 100); do
    curl -fsS -o /dev/null "$WEDDY_RECEIPT_URL/sign-in" 2>/dev/null && break
    kill -0 "$worker_pid" 2>/dev/null || { tail -n 20 "$LOG_DIR/weddy-receipt.log" >&2; exit 1; }
    sleep 0.2
  done
  curl -fsS -o /dev/null "$WEDDY_RECEIPT_URL/sign-in" || exit 1
START_WORKER
  chmod +x "$WELITE_START_RECEIPT_WORKER"
  export WORK LOG_DIR WEDDY_RECEIPT_BINARY
  if [ "${WELITE_DELAY_RECEIPT_WORKER:-0}" != 1 ]; then
    "$WELITE_START_RECEIPT_WORKER"
    WEDDY_PID="$(cat "$WORK/weddy.pid")"
    unset WELITE_START_RECEIPT_WORKER
  fi
fi

if [ "${1:-}" = --rollover-restart ]; then
  kill "$WPID"
  wait "$WPID" || true
  WPID=
  node "$ROOT/tests/wkui/rollover-restart.cjs" seed
  start_welite
  node "$ROOT/tests/wkui/rollover-restart.cjs" verify
  exit
fi
cd "$WEDDY_WEKAN_TESTS"
set +e
if [ -z "${WEKAN_PLAYWRIGHT_PROJECT:-}" ] && [ "${WEKAN_PLAYWRIGHT_ALL:-}" != 1 ]; then
  set -- --project=chromium "$@"
fi
npx playwright test -c "$ROOT/tests/wkui/pwconf.js" "$@" 2>&1 | tee "$LOG_DIR/welite-wkui-playwright.log"
status=${PIPESTATUS[0]}
echo "===== WeKan tests against WeLite's HTML5 view finished: exit $status (logs in $LOG_DIR) ====="
exit "$status"
