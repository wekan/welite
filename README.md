# WeKan-Lite — FreePascal code + design

NOTE: This WeKan-Lite version has retro-look. Modern-look original WeKan is at
https://wekan.fi and https://github.com/wekan/wekan .

Uses DOS filenames 8 characters, with extension 3 characters, like FILENAME.TXT

WeKan-Lite is a FreePascal HTTP server with an HTML board interface and a subset of the
WeKan REST API. Its architecture draws on two companion prototypes:

- [`wami/wekan.pas`](https://github.com/wekan/wami/blob/main/wekan.pas) — single-file WeKan web prototype (routing + retro HTML surface).
- [`omi/public/server.pas`](https://github.com/wekan/omi/blob/main/public/server.pas) — mature server (no-cookie/no-JS auth, SQLite-via-CLI, i18n).
- `docs/contract.md`, `src/schema.sql`, `docs/goals.md`, `docs/webstack.md`,
  `docs/schema.md` — the portable contract these target.

## Board calendars

Choose **Year** beside **Month** for one row per month. Shading marks weekends
and today. Calendar and Multi Board Calendar show daily event counts. Calendar
Mode and the HTML4 calendar count cards by due date. Select a month to open
it. In the modern interface, select a day to see its events or, in Calendar
Mode, its week of due cards.

## Source and build conventions

Keep shipped path components DOS 8.3-safe: names of at most eight characters,
extensions of at most three, letters/digits/hyphen/underscore, and one extension dot.
Host-only VCS/editor dotfiles are exceptions. Runtime paths, strict SQLite auxiliary names and offline migration are documented in [docs/runtime.md](docs/runtime.md). Build intermediates belong under
`build/arch/<code>/` and collected binaries under `build/bin/w<code>.exe`, with platform
codes of at most seven characters. See `TODO.md` for implementation status.

The native embedded build includes public/i18n assets and private tenant/Designer
SQL defaults. Fresh initialization and HTTP workflows are verified from a copied
executable on linked/CLI SQLite without source or asset directories. Disk builds
also need the SQL files or explicit path overrides. See [embedded builds](docs/static.md#build)
and [SQL bootstrap](docs/static.md#private-bootstrap-sql); cross-target acceptance remains in TODO.

## Shared WeKan Core

See the [compatibility API tests](docs/api.md#compatibility-api-tests) for
the GitHub, Gitea, Jira and Trello adapter mapping.

WeLite builds from checked-in Pascal tables. To refresh them, install WeKan's
development dependencies in the WeKan checkout and run these commands from
WeLite. Replace `../../..` with the path to WeKan for a standalone checkout.

```sh
python3 -I releases/gencardst.py ../../..
node releases/boardset.cjs ../../..
python3 -I releases/genprefs.py ../../..
python3 -IB tests/corecmp.py ../../..
```

Each generator accepts `--check` to report drift without rewriting files.
The first also accepts the JSON output of WeKan's `releases/core/card-settings.cjs`.
The last command checks all three generators, compiles the Pascal test programs
with range and overflow checks and compares their output to WeKan's JavaScript.
Set `FPC` and `NODE` to select the tools. The comparison covers stored card and
minicard order, display positions, visibility, date preferences, transfer dates,
input validation, rule presets, action IDs and notification groups.

## Lazarus Desktop

Set `LAZARUS_DIR` to a Lazarus source tree and use options 8 and 9 of
`./build.sh` to build and run. The controller starts a local SQLite server,
waits for its own database health response and enables Open in the window
and tray. Close hides the window or minimizes it on GTK2. Exit stops the
child and quits. Stop → Start restarts it. Path opens the data directory.

Use **View → Kanban** for the native read-only board viewer. Sign in
with a local username, password and optional 2FA code. Choose a board
from the list and use Refresh to reload its columns and card titles.
The viewer calls the local REST API. It keeps its token in memory and
signs out on stop, restart or exit. For editing, open the web interface.

Choose **View → WeKan Desktop · Settings** to return to the server
controls without interrupting the server. To change the port, click
**Stop**, enter a decimal port from 1 to 65535 beside the loopback
address and click **Start**. The new port lasts for this Desktop session.
Use `WELITE_PORT` to set the startup port on subsequent launches.

The build needs Python 3, FPC with the server units listed below, `fpcres`,
and Cocoa, Win32 or GTK2 development libraries. Set `DESKTOP_FPC` if the
LCL needs a different compiler. The macOS arm64 test used Lazarus 4.4,
FPC 3.2.2 for Cocoa and FPC 3.3.1 for HTTP. With custom compiler wrappers,
search LCL before the FPC unit directories and univint before fv to resolve
the different Menus units. Pass `--language fi` for Finnish controls
(default English), or set `DESKTOP_LANGUAGE=fi` for the build menu.

```sh
python3 -IB releases/desktop.py --language fi
# Include the test driver in a separate build
python3 -IB releases/desktop.py --tests --output build/desktest
python3 -IB tests/desk.py build/desktest --ui
```

Open `build/desktop/WeLite.app` on macOS or run `build/desktop/wdesk.exe`
elsewhere. Keep the two executables together. The server `wcurrent.exe`
contains the assets, catalogs and SQL defaults and can also run alone.
The Desktop child listens only on 127.0.0.1, port 5500 by default.
Set `WELITE_PORT` and `WELITE_DATA` before launch to override the port and
data folder. The default is WeLite under macOS Application Support,
Windows LocalAppData or XDG_DATA_HOME (normally ~/.local/share). Existing
database selection settings apply. The test uses a temporary native SQLite
database. Omit `--ui` on hosts without a graphical session.

## Run with standalone SQLite

From the repository root, use Free Pascal with its FCL (including
`fpsha256`), its SQLite units, and the system SQLite library. Free Pascal
3.3.1 provides the required hash unit. To use the SQLite command-line tool
instead, add `-dWLDB_CLI` and make `sqlite3` available on `PATH`.

```sh
mkdir -p build/native
fpc -O3 -Xs -FUbuild/native -FEbuild/native -owelite src/wlhttp.lpr
WELITE_SHARED=0 WELITE_DATA="$PWD/build/data" WELITE_PORT=5500 ./build/native/welite
```

Open `http://localhost:5500/`. Run the disk build from the repository root
so it can load the SQL, assets, and catalogs. Plain HTTP is the default.
The [cross-build record](docs/cross.md) gives target-specific compiler and
SQLite requirements.

### Standalone password recovery and Shop confirmations

For password recovery, start standalone WeLite with `WELITE_RESET_MAIL=1`
and `ROOT_URL=https://boards.example.org` using the public origin of the
tenant. The proxy must preserve the matching Host and Origin headers.
For local tests only, `http://localhost` and `http://127.0.0.1` also work.
Schedule the mail worker below even if Shop confirmations are off.

Both sign-in views link to Forgot password. Administrators can turn off new
requests under Settings → Login while existing links remain usable. A link
expires after three days, a newer request replaces it after a one-minute
cooldown, and changing the password revokes sessions. Treat the tenant
database and its backups as sensitive. The separate `_wl_reset_mail` queue
contains the link until delivery, replacement or expiration cleanup. Omit
query strings from access logs for `/reset-password`.

For standalone SQLite, start WeLite with `WELITE_SHOP_MAIL=1` to queue
confirmations for orders whose shop has confirmation email enabled. Leave
this unset if no worker is scheduled. Shared databases use Weddy for delivery.

Run the following command every minute for each standalone tenant, from the
WeLite root. Use Python 3.9 or later and the tenant's actual SQLite path.
Set `MAIL_FROM` to a single bare sender address and `MAIL_URL` to the relay
URL in the worker's environment. Keep credentials out of command lines.

```sh
python3 -I releases/shopmail.py "$WELITE_DATA/local/files/db/wekan.db"
```

Use `smtps://host:465` for implicit TLS or `smtp://host:587` for STARTTLS.
Only unauthenticated loopback SMTP permits plaintext. For authentication
include URL-encoded credentials before the host as `user:password@`.

The worker processes up to 50 due messages per queue per run. It removes accepted
messages and retries failures after 1, 2, 4, 8, 16, 32 and 64 minutes. After
eight failures inspect rows with `due IS NULL` in `_wl_shop_mail`. After
correcting the cause, set `attempts=0,due=0` for the affected IDs. Protect
the database and backups as queued messages contain buyer and order data.
A worker crash after SMTP acceptance but before deletion can cause a repeat
delivery after the ten-minute lease expires.

Run `python3 -I tests/shopmail.py build/native/welite` to exercise checkout,
transaction rollback, disabled confirmations and a local SMTP retry.

### WebP attachment thumbnails

On Windows, place an architecture-matched `libwebp.dll` beside the WeLite
executable to enable WebP thumbnails. WeLite falls back to PNG for other
supported images when the library is unavailable.
On NetBSD, WeLite can load libwebp from the pkgsrc library directory. On
OpenBSD it also checks the ports WebP library in `/usr/local/lib`.
On Windows, set `WELITE_TEST_WEBP_DLL` to the DLL path when running
`python tests/view.py` to check thumbnail encoding and decoding over HTTP. Use matching
Python, FPC and WebP architectures and make `sqlite3.dll` and `sqlite3.exe`
available on PATH.
Set `WELITE_TEST_REQUIRE_WEBP=1` when verifying a target with its WebP
package installed. The HTTP test then requires WebP output instead of
accepting the PNG fallback. Set `WELITE_VIEW_BACKEND` to `linked` or `cli`
to run just that SQLite configuration. The default HTML5 browser suite
includes the upstream WebP thumbnail case and requires a working WebP
codec on the test host.
For a focused codec check, compile `tests/wpthumb.lpr` with `fpc -Fusrc`
and run it without arguments. The probe creates its own 1×1 WebP input
and checks a thumbnail round trip. On Windows, place the DLL beside the
probe executable. The Windows cross-build suite also compiles it. When using
`WELITE_WIN_RUNNER`, select one target and set `WELITE_TEST_WEBP_DLL` to
its matching DLL to run the probe.

### GIF and TIFF attachment previews

Linux and macOS use giflib 7 to create static first-frame GIF thumbnails and
Excel previews.

Linux and macOS can preview TIFF attachments in the gallery and in Excel
exports when libtiff 4.6.1 or later is available as a shared library. On macOS,
WeLite also searches the standard Homebrew prefixes. The original TIFF
remains downloadable if the library is unavailable or decoding fails.

### PDF attachment indexing

WeLite uses `pdftotext` from Poppler or Xpdf to make uploaded PDF text
searchable on Unix and Windows. It tries MuPDF’s `mutool` if `pdftotext`
is unavailable, fails, or returns no text. On macOS, the built-in PDFKit
fallback can index PDFs without either command on the server’s `PATH`.

Extraction reads up to 200 pages, with a 64 MiB input limit, a 2 MiB text
limit, and a 10-second timeout shared across extractors. The original
PDF stays downloadable if extraction fails.

## Import a board ZIP

In the HTML5 header, choose **Import board** and select the WeKan ZIP.
To add the archive to a board you can edit, choose **Import** in that board’s menu.
For API imports, send the archive as the request body to `POST /api/boards/import` with
`Content-Type: application/zip` and the usual API credentials. The import
creates a new board and returns its ID in `_id`. A metadata-only archive
restores the board without its attachment files. To append to an existing
board instead, send the ZIP to `POST /api/import/zip?boardId=<id>` with
credentials for a member who may edit that board.

## Excel and PDF dates

The HTML5 export menu sends the browser timezone, page language and
current date format to the document routes. A saved profile language
takes precedence over the requested language. A valid requested date
format takes precedence over the saved format. The defaults are English
and `YYYY-MM-DD` with hours and minutes.

For example, append `?lang=fi&dateFormat=DD-MM-YYYY&tz=Europe%2FHelsinki`
to a board's `exportExcel` or `exportPDF` URL. Append `-date-only` to a
date format to omit the time. A timestamp can move to another day in the
selected zone. A calendar date or daily chart bucket keeps its day.

WeLite reads zone rules from `/usr/share/zoneinfo` on the server. Missing
or unknown zones use UTC. Excel marks this fallback with a UTC suffix.
CSV, JSON and workbooks for import into other applications keep their
existing date representations.

## PDF export fonts

Builds use bundled GNU Unifont for PDF exports. The font is embedded in
resource builds and copied beside the executable by the build scripts
for disk builds. WeLite subsets the
font to the glyphs used in the document. Set `WELITE_PDF_TTF` to override
the bundled font with a TrueType file. Installations without the resource or the adjacent font file
use the standard PDF Courier fonts and WinAnsi encoding when no font is
configured. Embedded builds and disk builds also include Unifont Upper for the
supplementary Unicode characters it covers. The PDF preserves the original supplementary text in its ToUnicode map
and ActualText spans.

The bundled file is GNU Unifont 15.0.05 from the
[GNU release archive](https://mirrors.ibiblio.org/gnu/unifont/unifont-15.0.05/).
Its [license](src/fonts/UNIFONT-LICENSE.txt) is also bundled in the executable.
The uncompressed main font's SHA-256 is
`3caed31f928da7ff08935dbc5b0a612d6dd489589f8f89034a44757851a56898`.
The Upper font's upstream TrueType SHA-256 is
`4688ece732c07e8329d3646ece47126d131fae44e51bfd526f05924c84df65e4`.
`releases/genpdfont.py` remaps its character codes for Free Pascal and
packages the mapping and font in `src/fonts/unifont-upper.gz`.

## Read WeKan data folders

WeLite reads a WeKan's own folders read-only and shows them as HTML4 kanban
pages: the FerretDB SQLite database in `files/db/wekan.sqlite` and the
attachments in `files/attachments`, for Docker/bundle `WRITABLE_PATH` folders,
Snap `files` folders and Weddy's `domains/<domain>` folders. Set
`WELITE_WEKAN_ROOTS` to one or more folders separated by `;`, sign in as the
Global Admin on the reserved `admin` host and open **WeKan: Domains**. The pages
list the domains with their sizes, the boards of a domain, a board as swimlanes
by lists, a card with its checklists, comments, custom fields and attachments,
and an attachment viewer and download. Only the Global Admin sees them, because
WeKan's users and board members are not WeLite's. See [docs/wekandir.md](docs/wekandir.md).

## Verified behavior and current limits

- Native Linux linked and CLI SQLite builds run the [HTTP and Chromium suites](tests/README.md).
  Web sign-in and board navigation work with JavaScript disabled and first-party
  cookies blocked. Card titles open an HTML page with their descriptions and
  checklists, subtasks and attachment downloads. Board movement, selection actions and Designer use HTML forms.
- The [REST API](docs/api.md) supports bearer-token login and board-scoped
  custom-field operations. On Linux, all 114 upstream REST cases pass on linked
  and CLI SQLite in shared mode. The REST browser cases run without JavaScript
  or cookies. See the [upstream REST test runner](tests/README.md#run-the-upstream-wekan-rest-specs).
- The [FerretDB adapter](docs/ferret.md) opens existing shared SQLite stores and
  provisions new tenants in shared format when the SQLite backend supports it.
  Consult [TODO.md](TODO.md) for remaining interoperability gaps.
- The [cross-build record](docs/cross.md) distinguishes successful builds, emulated
  runtime checks and platform acceptance still to be tested. Chromium results
  cover Chromium. Amiga, MorphOS, and FreeDOS browser acceptance remains open.

### Authenticated repository previews

The HTML5 List Sync popup lets the board administrator who saved a token
preview issues on GitHub, GitLab.com, Codeberg or Gitea.com. The server
loads libcurl at runtime for this feature. Install a TLS-enabled libcurl
with a trusted CA store (libcurl.so.4 on Linux, the system libcurl on
macOS, or libcurl.dll on Windows). Set SSL_CERT_FILE to use a specific CA
bundle. A missing library or failed certificate
check makes the preview unavailable. The server refuses redirects and limits
each page to 4 MiB. Previewing does not write cards. Importing publishes the selected issue
details to board members. The administrator must own the saved credential.
When member mapping is enabled, the server checks assignee profiles using the saved credential and matches addresses to unique verified board members.
