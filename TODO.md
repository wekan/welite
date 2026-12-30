# WeLite — FreePascal code + design

## Delivery plan and estimates (2026-12-29)

Budget 91–193 person-days for the current scope, roughly 4–9 months for
one full-time developer using coding assistance. These are planning ranges,
including regression tests, with target machines and toolchains available.
They exclude waiting for hardware and new upstream features. Re-estimate
after the first permission and database milestones using actual test results.

| Order | Work and acceptance target | Days |
| --- | --- | ---: |
| 1 | Security Core, advisory regressions and route checks | 10–20 |
| 2 | FerretDB SQLite interoperability and migration tests | 10–20 |
| 3 | Lazarus Desktop, tray icon and server controls | 2–4 |
| 3 | Single executable, assets, startup and memory measurements | 3–6 |
| 4 | Shared WeKan Core catalogs and behavior checks | 4–8 |
| 5 | REST API and permission parity | 5–12 |
| 5 | WebSocket and DDP methods and publications | 8–15 |
| 5 | MongoDB import with attachments and permissions | 4–8 |
| 6 | Modern interface alongside the retro interface | 10–25 |
| 7 | Remaining HTML5 and Weddy feature parity | 20–40 |
| 7 | Translations and RTL verification | 4–8 |
| 7 | HTML4 and retro browser acceptance | 3–7 |
| 7 | Windows, BSD, ARM, Amiga and AROS builds and runtime tests | 8–20 |

Approximate milestones from the start, assuming overlapping work where
possible. An isolated Lazarus tray prototype on the existing SQLite server
takes 2–4 days if started separately. Allow 1–3 weeks of desktop work for
a lightweight standalone build. Aim for daily use in 1–2 months, broad
Meteor 3 compatibility in 3–6 months and the current checklist in 4–9
months. A prototype does not establish platform or permission parity.

### Reuse work across stages

- Follow WeKan’s `models/lib/listChangeAccess.js` and `securityCore.js`.
  Derive trusted facts once in `src/wlguard.pas`. Reuse the SQL guard
  inside the transaction for HTML and REST writes in `src/wlapi.pas`.
  Keep source, destination and card scope checks specific to each operation.
  Test the shared decisions with both backends in `tests/access.py`.
- Use the same typed FerretDB fixtures for SQLite views, migration and REST
  reads. Compare attachments and permissions before reusing the importer.
- Reuse the WeKan Lazarus controller with a WeLite server adapter. Keep
  start, stop and readiness checks independent of the UI and package them
  with the same asset build used by the standalone server.
- Extend `releases/gencardst.py`'s generation and drift-check approach to
  WeKan's `models/lib/core/` date, validation and activity catalogs. Compare
  native outputs first, especially `wlapi.pas` notification groups and
  `activity-groups.json`. Share data while keeping runtime checks native.
- Reuse domain operations across HTTP and DDP. Match the same upstream spec
  identifiers in `tests/wkui/specs.txt` and Weddy's `tests/wekan/wekan-specs.txt`.
  Run both implementations before counting a feature as complete.

## WeKan Security Core

- [x] Turn the [Hall of Fame](https://wekan.fi/hall-of-fame/) into
  [structured records](security/hof.json). Track the name, GHSA and CVE
  identifiers, category, operation, required checks and policy regression
  status. Reconcile the snapshot with the site in CI.
- [x] Compare the [FreePascal, SPARK Ada and Python models](comparisons/security-core/README.md)
  for membership, roles, assigned cards, list changes, exports, visibility
  and verified domain grants. Prove the SPARK permission postcondition.
- [x] Use the FreePascal decisions for board reads and writes, planned card
  moves and list soft deletion. Recheck both lists inside move transactions.
- [x] Compare CreateBleed, CloneBleed, VisibilityBleed and
  TemplatePointerBleed across FreePascal, SPARK Ada, JavaScript and
  Python. Check all 20,480 board decisions, including forced privacy.
  Require a pair of named examples for each fact that affects the result.
  Prove the three outcomes and exercise the server on both SQLite drivers.
- [x] Compare public and legacy avatar access and inline file types across
  FreePascal, SPARK Ada, JavaScript and Python. Exercise all 48 access
  decisions and 18 MIME values. Prove the SPARK postconditions and
  check archived boards through both SQLite drivers.
- [ ] Review each proposed mapping, split reports covering several findings,
  and add a regression for every advisory. The snapshot has 36 named policy
  examples. 91 GHSA records still need portable policy tests. Track these
  with `python3 tests/hof.py --strict`. Advance the site revision with each update.
- [x] Run 49 named HTTP checks for 43 Hall of Fame reports against both
  linked and CLI SQLite with `python3 tests/hofhttp.py`. Check each named
  finding against its requirements and test in the catalog.
- [x] Check RuleBleed separately for the rule creator and the person who
  triggers the action. Test cross-board moves, link targets, list locks,
  sorting and legacy actions with `WELITE_SHARED_RULE_DESTINATIONS=1`
  on both FerretDB SQLite drivers.
- [x] Check RuleLinkBleed on both REST reads, the rules page, Blockly and
  rule exports. Check scheduled trigger ownership and typed references in
  tests/rules.py. Check RuleButtonBleed for board and card buttons, including
  loss of assignment during a sequence of actions. Run the [shared rule
  tests](comparisons/security-core/README.md#shared-rule-tests) on both drivers.
- [x] Check LinkedWriteBleed against independent source and destination
  roles. Exercise assignment removal during insertion and typed FerretDB
  references with `WELITE_SHARED_RELATION_SCOPE=1 python3 tests/shrhttp.py`.
- [x] Check checklist editing and comment creation independently for
  RoleBleed. Verify list locks on checklist writes and card deletion with
  `WELITE_SHARED_LIST_LOCKS=1 python3 tests/shrhttp.py` against FerretDB.
- [x] Cover PortraitBleed, RelicAvatarBleed, AvatarMimeBleed and
  LegacyAttachBleed. Check the named public board, active membership
  and ownerless avatar rows. Verify download headers on both avatar
  URL formats and the legacy attachment route.
- [x] Cover CreateBleed, VisibilityBleed and CloneBleed. Persist the
  administrator-only creation and private-only visibility settings in
  native SQLite and FerretDB. Verify new boards before commit, including
  copies, imports, templates and card conversions. Check source access
  again when copying and recheck administration on visibility changes.
- [x] Cover InactiveBleed. Exercise inactive account creation, People
  and REST status changes, session revocation and reactivation. Share
  account updates between HTML4 and HTML5 and test skipped writes.
- [x] Cover TemplatePointerBleed in template creation, listing and
  `saveCardAsTemplate` and `saveBoardAsTemplate`. Check the live owner,
  destination lane, list and source permissions during each save.
  Verify rollback and test typed FerretDB references on both backends
  with `WELITE_SHARED_TEMPLATES=1 python3 tests/shrhttp.py`.
- [x] Cover PeopleBleed in the fixed site directory. Recheck the
  administrator in the query that reads accounts. Confirm unsupported
  filters cannot change the directory, count or API list.
- [x] Test GroupGrantBleed during team and organization removals in
  `tests/shrhttp.py`. Preserve direct members, administrators and other
  grants. Deactivate the last group membership and reactivate it on
  rejoining. Check live access twice with the same non-admin session.
- [x] Repair stale group grants from earlier versions during shared
  store activation. Run the GroupGrantBleed migration regression with
  `WELITE_SHARED_GROUP_GRANTS=1 python3 tests/shrhttp.py`. Check direct
  and unresolved members, BSON types, skipped writes, rollback and
  idempotence on linked and CLI SQLite with a live FerretDB server.
- [x] Cover LoginMetadataBleed in board membership, search, HTML and
  exports. Read only text values for names, initials and avatar URLs.
  Keep the imported placeholder marker available to Jira export.
- [x] Cover ImportAvatarBleed for existing accounts with and without a
  picture. Confirm a successful board import maps the requested member
  while leaving the stored profile and avatar records unchanged.
- [x] Cover BoardStyleBleed and DependencyBleed. Restrict board backgrounds
  to live attachments on the board. Compare dependency icons and colors
  with WeKan in 350 cases, including SVG and VML output. Check generated
  defaults with `node releases/depgen.mjs ../../.. --check`.
- [x] Cover ImportPlacementBleed on scoped and ZIP imports. Recheck
  destination rows and list permissions before and after writes. Verify
  rollback on a changed anchor and test both allowed and denied FerretDB
  destinations as the same board member.
- [x] Check anonymous board and scoped imports, single-card Excel and PDF
  access, subtask isolation across six export paths, scoped checklist
  ownership and CSV/TSV export restrictions and anonymization. Split
  CrossBoardExportBleed into two individually tested findings.
- [x] Restrict user search to public result fields and literal terms. Share
  the 20 searches per 10 seconds limit between board and method requests
  for each authenticated account. Recheck live board administration during
  selection. Recheck and consume invitations in the activation transaction.
- [x] Exercise logout on export links for all 116 API routes in
  security/exports.json. Check that the other session can still export.
- [x] Apply private caching to stored files, thumbnails, raw and JSON
  attachment downloads. Test conditional requests after membership loss.
- [x] Read account details by ID or username for site administrators. Check
  account field allowlists on GET and PUT and typed memberships on shared
  SQLite. Never return credentials or session data.
- [x] Recheck parent visibility and destination list permissions on single,
  bulk and linked card creation. Bind checklist and item writes to the
  stored card and board. Test rollback and legacy shared rows without a
  board ID on linked and CLI SQLite.
- [ ] Extend the HTTP suite beyond comments, ownership, cross-board list
  moves, membership, attribution, protected values, assignment, shared
  field removal, card votes and Planning Poker.
  `python3 tests/hof.py --pending` lists the 60 GHSA records with neither a
  named portable example nor a named HTTP test.
- [x] Inventory explicit HTTP registrations and link list PUT, archive,
  unarchive and soft deletion to [policy requirements](security/routes.json).
  List edits, archive and restore now recheck list rules in the transaction.
- [x] Inventory [downloads](security/exports.json), [attachments](security/attachments.json)
  and [imports](security/imports.json). Test anonymous import refusals and
  authenticated form selection for each registered format.
- [x] Require a policy for every explicitly registered HTTP method and path.
  All 362 registrations, including the fallback, pass
  `python3 tests/routepol.py --strict`. CI checks the inventory and adapters.
- [x] Map the session boundary for 171 [HTML5 methods](security/methods.json).
  Test the single public method, refusals without a session and the response
  to an unknown method with a session.
- [ ] Review each method's resource checks and the remaining HTML5 form
  dispatch before route rewriting. Compare REST, HTML, DDP methods and
  publications. Test field redaction, revoked group grants, identity
  verification and concurrent changes. Require full advisory coverage in CI
  once all reports have regressions.
- [x] Check card PUT, archive, restore and deletion, checklist and item
  writes, attachment upload, rename and removal, board exports and
  membership and domain changes against current grants.
- [x] Recheck card participants, comment edits and removals, bulk labels
  and membership, and selected lists in structural moves. Verify rollback
  if a list changes during a batch and reject a locked second list.
- [x] Check each revisioned bulk edit and both ends of new dependencies.
  Test locked descendants, reused destination lists, selection editing,
  cloning and deletion, and moves of checklists and individual items.
- [x] Use the comment grant for REST posting. Check the list comment flag
  separately from writing. Test CommentWriteBleed with card and checklist
  creation requests from a comment-only account on an unrestricted list.
- [x] Recheck card and list grants for comment and checklist lifecycle,
  child field, checklist text and item position replay. Test rollback and
  retry when a card changes lists during item undo.
- [x] Honor restrictCommentEditing for moderation, HTML controls and
  history replay. Test own comments, live policy changes, read-only and
  assigned roles, and rollback on assignment revocation during insertion.
- [x] Recheck assignment, question and deadline during votes and Planning
  Poker writes. Test rollback after changes inside the transaction. Preserve
  other boards' values when unlinking a shared field through REST.
- [x] Recheck card permissions during field, archive, cover, vote, poker
  and attachment replay. Recheck board administration for backgrounds.
  Exercise rollback and retry with both SQLite drivers in tests/histcard.py.
- [x] Commit undo and redo flags with their mutations. Check the selected
  history entry again inside the transaction. Test ignored writes, errors,
  list changes and retries in tests/histcard.py and shared tests/rules.py.
- [x] Recheck current permissions when replaying list and swimlane titles
  and colors, list WIP limits and card custom fields. Commit each restore
  with its history record. Test skipped writes, permission changes and
  retries in tests/histcard.py and shared list exceptions in tests/rules.py.
- [x] Align shared whole-list changes with Meteor listChangeAccess.js and
  boardRoleCapabilities.js. Resolve customRoleId, write and seesAllCards
  from live roles. Test deleted roles, assignment limits, list exceptions,
  first edits on open boards and revocation during updates in tests/listrole.py.
- [x] Cover ListDeleteBleed on both SQLite drivers in tests/hofhttp.py.
  Check assignment limits on deletion and restore. Recheck signed HTML
  forms against current permissions, including shared list exceptions.
- [x] Restore card positions within and between boards in the same
  transaction as the checkpoint. Recheck both lists, card and attachment
  placement and sort order. Exercise cross-board cleanup and rollback.
- [x] Commit list and swimlane archive batches with their history rows.
  Verify child locations, timestamps and current list grants. Restore only
  the cards deleted with a list and keep the original deletion batch.
  Exercise skipped writes and retries in tests/histcard.py and tests/rules.py.
- [x] Compare typed history reservations with WeKan using BSON 8 Timestamp
  fields. Cover zero, high-bit and mixed seconds and increments in tests/chhash.py.
- [x] Commit restores of card fields, assignments, dependencies, comments,
  checklists and items, rules, covers, attachments and votes with their
  history records. Exercise skipped writes, changed permissions and retries
  in tests/histcard.py, tests/rules.py and tests/view.py.
- [x] Link both authors for explicit field restores when a different user
  restores an edit. Test failure of either insert during bulk checklist
  restore and verify the shared history chain on a list title restore.
- [x] Commit Scrum restores with their history records. Exercise planning,
  card and list metadata, card batches and sprint closure in tests/histscrum.py.
  Fail the final part after 1000 card records and verify rollback and retry
  with both SQLite drivers in tests/scrumclose.lpr. Check the coordinated
  FerretDB history head on failure and success in tests/rules.py.
- [x] Compare comment reaction imports with WeKan. Preserve mapped authors
  in Jira and OpenProject on both stores. Exclude mismatched card references
  and typed lookalikes. Check anonymization and omitted People fields.
- [x] Support session-owned reactions in HTML4 and HTML5. Exercise
  ReactionBleed and ListReactionBleed on both SQLite drivers. Test
  concurrent list moves, assignments, custom role exceptions and stored
  invalid markup. Preserve other users' reactions in shared documents.
- [x] Keep linked SQLite transactions on one handle during list sync and
  credential cleanup. Verify rollback and handle reuse with tests/dbsnap.py.

## Shared WeKan Core

- [x] Generate Card Fields and Settings from WeKan's portable catalog.
  Check both layouts, legacy aliases, pinned fields and drag settings with
  `python3 -I releases/gencardst.py --check` and `tests/cardcore.lpr`.
- [x] Compare stored Board and UI settings with Meteor. Check the 128 REST
  settings and 104 layout and visibility cases with `python3 -IB tests/corecmp.py`.
  Preserve legacy display positions and store only draggable field IDs.
- [x] Compare the transfer date and input validation helpers against the
  shared Core fixtures. Verify the 512 date preference combinations and
  generate the date formats from WeKan.
- [x] Compare XML and HTML entities, export preferences, timezone length
  and rule part limits against WeKan. Use the same HTML decoder for Azure
  DevOps and Vikunja. Keep isolated surrogate references literal in UTF-8.
  Generate validation limits and check workflow imports, copies and replay.
- [x] Apply export preferences to localized Excel and PDF documents.
  Check board, card, multi-board and chart output with both SQLite drivers
  in `python3 -Bu tests/exploc.py`. Cover spring and autumn transitions,
  fractional offsets, calendar days and stable CSV and JSON timestamps.
  Verify browser link parameters with `node tests/exploc.cjs`.
- [x] Generate 54 reaction names with `node releases/reactgen.mjs`.
  Check the code points, author mappings, merging and loss counts with
  `python3 -IB tests/corecmp.py` and the HTTP adapters in tests/reacthttp.py.
- [x] Generate the Rules palette, Blockly fields and Activity groups from
  WeKan. Compare notification grouping and unique rule action ordering.
- [x] Map 57 GitHub, Gitea, Jira and Trello handler routes to 20 WeLite
  REST operations and exercise the upstream adapters in tests/compat.py.
- [ ] Register optional compatibility routes in WeLite. Keep them disabled
  by default and verify each opt-in against the adapter fixtures.

## WeKan integration

- [x] Switch between an authenticated native Kanban viewer and local
  server settings. Verify a selected HTTP port, login, lists and card
  titles in the Cocoa smoke test. Editing remains in the browser.
- [x] Connect Lazarus Desktop, its tray icon and local server controls.
  [Build and test](README.md#lazarus-desktop) the Cocoa app. GTK2 and
  Windows runtime acceptance remain open under platform testing.
- [ ] Offer the modern WeKan interface alongside the retro interface.
- [ ] Extend the FreePascal HTTP server with WebSocket and DDP support.
- [ ] Keep direct SQLite access and test the same data across interfaces.
- [ ] Complete WeKan REST API compatibility and permission parity.
- [ ] Import MongoDB and FerretDB data including attachments and permissions.
- [ ] Ship one executable with the interface, translations and SQL defaults.
  Verify startup, data migration, memory use and updates on each platform.
  macOS arm64 local build 2962011bd ships two executables in one app.
  The embedded server is 105,498,336 bytes and the GUI 12,824,744 bytes.
  With WELITE_SHARED=0 and fresh directories, launch to HEAD /healthz 200
  took 2.66 s on the first Desktop run, 138–163 ms on three repeats and
  25–38 ms on three server-only runs (10 ms polling). Darwin getrusage
  RUSAGE_CHILDREN peak RSS was 113–118 MiB for Desktop smoke runs with
  restart and 13–14 MiB for server-only probes. These are separate runs,
  not steady-state or combined concurrent memory. No browser was opened.

NOTE: This WeKan-Lite version has retro-look. Modern-look original WeKan is at
https://wekan.fi and https://github.com/wekan/wekan .

Uses DOS filenames 8 characters, with extension 3 characters, like FILENAME.TXT

FreePascal-specific design docs and reference code for WeKan-Lite, **distilled from the two
working prototypes in this tree** and aligned to the portable contract:

- [`.tools/w/wami/wekan.pas`](https://github.com/wekan/wami/blob/main/wekan.pas) — single-file WeKan web prototype (routing + retro HTML surface).
- [`.tools/w/omi/public/server.pas`](https://github.com/wekan/omi/blob/main/public/server.pas) — mature server (no-cookie/no-JS auth, SQLite-via-CLI, i18n).
- `docs/contract.md`, `schema.sql`, `docs/goals.md`, `docs/webstack.md`,
  `docs/schema.md` — the portable contract these target.

## Testing

- The upstream REST suite and browser checks with JavaScript and cookies
  disabled are recorded in [CHANGES.md](CHANGES.md). Platform-specific
  browser acceptance remains in the implementation checklist.

## Design

- HTML4 needs to be usable at all screen sizes, like FreeDOS Dillo running at VirtualBox,
  AmigaOS 3.x and 4.x, MorphOS, smartphones, tablets, 55" touch screen, etc.
- Moving swimlanes, lists, cards etc is with checkbox selection and arrow buttons,
  like at .tools/w/tcl-tk-kanban/screenshot-go-fyne.png and
  .tools/w/tcl-tk-kanban/kanban.go where is also SQLite examples what happens when moving
  swimlanes, lists, etc.
- If there is javascript drag drop available, make possible drag drop and multidrag like at .tools/w/weddy/
- Directory structure is same like at .tools/w/weddy , so at multitenancy each domain has it's
  own directory where is files/db/wekan.db , files/attachme/ , files/avatars/ etc according to
  8.3 DOS limit structure, with longer domain names, settings etc at sqlite databases.
- Database structure at WeLite is same like at WeKan FerretDB SQLite .tools/w/FerretDB/ ,
  WeLite is drop-in replacement, but using SQL queries directly, not Javascript queries.
- Moving to other areas of kanban board is done with minimap (like game minimap),
  that is at right top corner of screen, there color highlighted is current position in map.
  Clicking other position at minimap changes that position content to be visible below
  arrows navigation and minimap. There is also visible position coordinates of minimap,
  at left side of minimap, like "X 4 Y 2".
  At minimap is shown is there some data at other positions of map, or is it empty.
- Order of swimlanes, lists, cards etc is similar like at wekan/clients/components/ .jade and .css
  files, with same colors, but with below HTML4 calendar type code that is visible at all browsers
- HTML4 needs to be like this calendar example at wami/wekan.pas,
  so that colors are seen correctly at browsers like Dillo, Amiga IBrowse and Netsurf:

```
procedure calendarEndpoint(aRequest: TRequest; aResponse: TResponse);
begin
  // This calendar has been tested to be visible at: Amiga IBrowse, FreeDOS Dillo, Linux Dillo/Netsurf/Chrome
  //
  // For accessibility, use only one table. Not nested table. Avoid merged or split cells.
  // Consider Alternative Views: For calendars, offer a "list view" or other simplified
  // representations that are inherently more linear and accessible for assistive technology users.
  //

  // background-color: #d1e7dd; Light green to highlight today

  aResponse.Content := '<!DOCTYPE HTML PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">' + LineEnding +
                      '<html lang="en">' + LineEnding +
                      '<head>' + LineEnding +
                      '  <meta http-equiv="Content-Type" content="text/html; charset=UTF-8">' + LineEnding +
                      '  <title>July 2025 Calendar</title>' + LineEnding +
                      '  <style type="text/css">' + LineEnding +
                      '    table      { width: 100%; border-collapse: collapse; margin-bottom: 20px; }' + LineEnding +
                      '    th, td     { border: 1px solid #ccc; padding: 8px; text-align: center; }' + LineEnding +
                      '    th         { background-color: #f2f2f2; }' + LineEnding +
                      '    .empty-day { background-color: #eee; color: #999; }' + LineEnding +
                      '    .today     { background-color: #d1e7dd; font-weight: bold; border: 2px solid #007bff; }' + LineEnding +
                      '    caption    { font-size: 1.5em; margin-bottom: 10px; font-weight: bold; text-align: left; }' + LineEnding +
                      '  </style>' + LineEnding +
                      '</head>' + LineEnding +
                      '<body bgcolor="#FFFFFF">' + LineEnding +
                      '<p><a href="../">All Pages</a></p>' + LineEnding +
                      '<h1><font face="arial">July 2025</font></h1>' + LineEnding +
                      '<table summary="This table displays the calendar. Days of the week are column headers, and dates are listed under them." width="100%" border-collapse="collapse" margin-bottom="20" border="1" cellpadding="5" cellspacing="0" id="calendartable">' + LineEnding +
                      '  <caption><font size="4" face="arial">July 2025</font></caption>' + LineEnding +
                      '  <thead>' + LineEnding +
                      '    <tr>' + LineEnding +
                      '      <th scope="col" border="1" padding="8" align="center" bgcolor="#f2f2f2"><font size="4" face="arial">Monday</font></th>' + LineEnding +
                      '      <th scope="col" border="1" padding="8" align="center" bgcolor="#f2f2f2"><font size="4" face="arial">Tuesday</font></th>' + LineEnding +
                      '      <th scope="col" border="1" padding="8" align="center" bgcolor="#f2f2f2"><font size="4" face="arial">Wednesday</font></th>' + LineEnding +
                      '      <th scope="col" border="1" padding="8" align="center" bgcolor="#f2f2f2"><font size="4" face="arial">Thursday</font></th>' + LineEnding +
                      '      <th scope="col" border="1" padding="8" align="center" bgcolor="#f2f2f2"><font size="4" face="arial">Friday</font></th>' + LineEnding +
                      '      <th scope="col" border="1" padding="8" align="center" bgcolor="#f2f2f2"><font size="4" face="arial">Saturday</font></th>' + LineEnding +
                      '      <th scope="col" border="1" padding="8" align="center" bgcolor="#f2f2f2"><font size="4" face="arial">Sunday</font></th>' + LineEnding +
                      '    </tr>' + LineEnding +
                      '  </thead>' + LineEnding +
                      '  <tbody>' + LineEnding +
                      '    <tr>' + LineEnding +
                      '      <td class="empty-day" border="1" padding="8" align="center" color="#999999" bgcolor="#eeeeee"><font size="4" face="arial"></font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">1</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">2</font></td>' + LineEnding +
                      '      <td class="today" border="3" padding="8" align="center" bgcolor="#d1e7dd" border="2"><b><font size="4" face="arial">3</font></b></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">4</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">5</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">6</font></td>' + LineEnding +
                      '    </tr>' + LineEnding +
                      '    <tr>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">7</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">8</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">9</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">10</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">11</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">12</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">13</font></td>' + LineEnding +
                      '    </tr>' + LineEnding +
                      '    <tr>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">14</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">15</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">16</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">17</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">18</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">19</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">20</font></td>' + LineEnding +
                      '    </tr>' + LineEnding +
                      '    <tr>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">21</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">22</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">23</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">24</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">25</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">26</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">27</font></td>' + LineEnding +
                      '    </tr>' + LineEnding +
                      '    <tr>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">28</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">29</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">30</font></td>' + LineEnding +
                      '      <td border="1" padding="8" align="center"><font size="4" face="arial">31</font></td>' + LineEnding +
                      '      <td class="empty-day" border="1" padding="8" align="center" color="#999999" bgcolor="#eeeeee"><font size="4" face="arial"></font></td>' + LineEnding +
                      '      <td class="empty-day" border="1" padding="8" align="center" color="#999999" bgcolor="#eeeeee"><font size="4" face="arial"></font></td>' + LineEnding +
                      '      <td class="empty-day" border="1" padding="8" align="center" color="#999999" bgcolor="#eeeeee"><font size="4" face="arial"></font></td>' + LineEnding +
                      '    </tr>' + LineEnding +
                      '  </tbody>' + LineEnding +
                      '</table>' + LineEnding +
                      '<p><a href=".">Back to Home</a></p>' + LineEnding +
                      '</body></html>';
  aResponse.Code := 200;
  aResponse.ContentType := 'text/html';
  aResponse.ContentLength := Length(aResponse.Content);
  aResponse.SendContent;
end;
```

## Read first
- **`docs/arch.md`** — how the prototypes map onto WeKan-Lite: request lifecycle
  (tenant → auth → endpoint), retro-HTML tiers, unit layout, what's still missing.
- **`docs/sqlite.md`** — the one real fork: linked SQLite (default) vs the
  `sqlite3` CLI via `TProcess` (bootstrap/fallback). Both live behind `wldb.pas`.
- **`docs/designer.md`** — the no-JS/no-cookie page builder: data-driven pages, form-driven
  layout editing, custom URLs, LTR/RTL mirroring (one definition), import/export
  (`.wlp` / `.zip`). Schema in `designer.sql`, engine in `wldesign.pas`.
- **`docs/theming.md`** — colors for any element (WeKan palette or hex), choosable color-picker
  components, imported-palette mapping (Trello/Kanboard), and Red Strings as SVG/VML/ASCII
  per browser. Code: `wlcolors.pas`, `wlvector.pas`.
- **`docs/enhance.md`** — the layering rule: no-JS form baseline always works;
  JS+touch features (MultiDrag — drag many cards at once on a big touch screen) auto-activate
  on top, driving the same endpoints. Code: `wlenhanc.pas`.
- **`docs/move.md`** — the default no-JS move UI: select swimlanes/lists/cards, move all
  with one `▲◀▼▶` keypad (combined, like `kanban.go`). Code: `wlmove.pas`.
- **`docs/static.md`** — serving `public/` (robots.txt, css, js, …) and the `i18n/`
  translations tree (`i18n/langs.jsn` + `i18n/data/`) from disk or embedded in the binary.
  Code: `wlstatic.pas`; tools `releases/genasset.py`, `releases/convlang.py`.
- **`docs/api.md`** — REST API subset (Bearer auth) so WeKan's `api.py` works unchanged.
  - [ ] Verify Windows runtime DNS validation and support other target resolvers for integration destination writes.


  Code: `wlapi.pas`.
- **`docs/cross.md`** — cross-compiling for every target via `build.sh` option 4 (fpcupdeluxe):
  the build chain, the `-dWLDB_CLI` rule, and the verified per-target support matrix.

## Reference units (v0.1 skeletons)
| File | Implements | Notes |
|------|-----------|-------|
| `wlhttp.lpr` | program entry: routes + `fphttpapp` | wires all units below |
| `wltenant.pas` | **multitenancy** — `Host:` → `data/domains/<domain>/db/data.db` (G8) | the new core; prototypes are single-tenant |
| `wlregist.pas` | domain registry over `data/admin/db/data.db` (G8) | host→tenant map the Global Admin edits |
| `wlauth.pas` | **no-cookie/no-JS auth** — sessions + action-tokens (G4) | from omi; persists to `schema.sql` `login_tokens` |
| `wldb.pas` | SQLite behind one interface; CLI **or** linked backend | `{$DEFINE WLDB_CLI}` selects CLI |
| `wlhtml.pas` | retro-safe HTML 3.2 helpers + pretty printer + dir wrapper | from omi `HtmlEncode`/`PrettyHtml32` |
| `wlbrowse.pas` | User-Agent → browser id (tune output per client) | from wami `WebBrowserName` |
| `wldesign.pas` | **Designer** — data-driven pages, render, LTR/RTL, import/export | new; `docs/designer.md` + `designer.sql` |
| `wlcolors.pas` | WeKan color palette + color-picker components + import-color mapping | `docs/theming.md` |
| `wlvector.pas` | Red Strings / connectors as SVG / VML / ASCII per browser | `docs/theming.md` |
| `wlenhanc.pas` | progressive enhancement — MultiDrag/touch hooks + script include | `docs/enhance.md` |
| `wlmove.pas` | combined no-JS arrows move component + `/board/move` apply | `docs/move.md` |
| `wlstatic.pas` | serve `public/` + `i18n/` (robots.txt, css, js, translations) embedded-or-from-disk | `docs/static.md` |
| `wlapi.pas` | REST API subset (Bearer auth) so WeKan's `api.py` works | `docs/api.md` |
| `wlwkdir.pas` | read-only WeKan data folders: FerretDB SQLite, attachments, domains | `docs/wekandir.md` |
| `wlwkweb.pas` | `/wekan` HTML4 pages: domains, boards, kanban, card, attachment | `docs/wekandir.md` |

The reference units, `wlhttp.lpr`, and the `*.sql` schemas live in `src/`. Build helpers:
`releases/genasset.py` (embed `public/` + `i18n/` into the binary), `releases/convlang.py`
(regenerate `i18n/langs.jsn` from WeKan's `imports/i18n/languages.js`).

## Build

See the [standalone build and startup instructions](README.md#run-with-standalone-sqlite)
and [cross-build records](docs/cross.md). The checklist below tracks the
remaining platform and workflow verification.

## HTML4 and HTML5 views on one backend (2026-11-26)


The goal, as the maintainer set it: WeLite serves **two user interfaces on its
existing backend**. Retro browsers get the HTML4 view WeLite has now; modern
browsers get **Weddy's HTML5 view** - WeKan's own markup, class names, CSS and
script, as caddy-wekan-plugin's Go Pug templates render it - so WeKan's own
Playwright UI tests can run against WeLite. The **User-Agent** chooses the view,
and an **HTML4/HTML5 toggle in the top header**, made like WeKan's mobile/desktop
toggle (`.js-mobile-mode-toggle` in client/components/main/header.jade), lets
the viewer switch. And WeLite's **URL routes are WeKan's** (config/router.js),
so a WeKan link opens the same page in WeLite.

- [ ] **Every WeKan feature in both the HTML5 view and Weddy, together**
  (asked 2026-11-26). A feature is added to WeLite's HTML5 view and to Weddy
  (caddy-wekan-plugin, whose markup and weddy.js the HTML5 view uses) in the
  same piece of work, so WeKan's own Web UI and REST API specs pass against
  both: `tests/wkui/specs.txt` here and Weddy's `tests/wekan/wekan-specs.txt`
  name the same spec lines, and a feature is done when its lines are in both.
  Add remaining test cases to both manifests once verified.
  Extend List Sync setup for remaining providers and write-back through the `setListSyncSource` method,
  other tracker targets and scheduled sync in both apps.
  Extend export field groups and inline Excel previews to formats beyond
  the verified coverage in [CHANGES.md](CHANGES.md).
  Extend History with additional restore types, remaining row summaries and native
  undo/redo for fields and entities beyond the verified field suite in
  [CHANGES.md](CHANGES.md).
- [ ] **The rest of the HTML5 view, page by page as WeKan's specs need it**:
  additional thumbnail decoders, WebP support on other platforms and native
  verification of the FreeBSD, NetBSD, OpenBSD and Windows WebP loaders;
  remaining regex metacharacter and flag support in String Template fields on
  hosts without PCRE2. Extend global captured alternatives beyond the
  verified nested multiline cases in CHANGES.md. Extend coverage beyond the
  separate search budget for global alternatives.
  Extend unbounded repeats to nullable bodies with more complex capture
  layouts.
  PDF text extraction on platforms other than macOS without `pdftotext` or `mutool`;
  extend Rules email composition to card details beyond the fields documented in CHANGES.md;
  Bots dispatch, runner callbacks, outbound stop delivery and replies; the remaining History fields, restore
  types and row summaries described above;
  notifications for activity types beyond those documented in CHANGES.md;
  board views beyond those documented in CHANGES.md.
  Verify SEPA QR scanning with banking apps.
- **Admin Panel**: Automatic sign-in
  provider integration, and the remaining Settings and Problems panes.
  Completed work is in [CHANGES.md](CHANGES.md).
  Each is Weddy's template ported to `src/wlh5.pas` over WeLite's data, each
  write through the REST API's own checks (as `CreateViewCard`), each Meteor
  method weddy.js calls answered at `/_methods/`. Add a spec line to
  `tests/wkui/specs.txt` when its page is done; `WELITE_WEKAN_SPECS=all bash
  tests/wkui/run.sh` shows how far it is. Weddy's TEMPLATES.md and its
  `tests/wekan/wekan-specs.txt` list what Weddy has, in the order it was done.

Design questions for the maintainer (work goes on with the stated default):

- **An email verification link and two-factor sign-in.** Meteor's
  Accounts.verifyEmail signs the account in after verifying its address. A
  link cannot give a second factor, so in WeLite a verification link verifies
  the address of every account but signs in only one that needs no second
  factor (`IssueLoginToken` refuses the rest). Default: as described. Should
  an account under a required second factor be sent to sign-in instead, as
  now, or be shown a prompt for its code right after the link?

- **HTML inside Markdown in the HTML5 view.** Decide whether to support a
  safe tag allow-list, as WeKan and Weddy do. The current escaped-HTML
  behavior and viewer settings are recorded in [CHANGES.md](CHANGES.md).

- **Cookie-free HTML5 sessions.** Decide whether HTML5 should also support
  signed-in navigation with cookies disabled. The current HTML4 and HTML5
  session behavior is recorded in [CHANGES.md](CHANGES.md).

## Implementation checklist

Complete these steps sequentially, with regression tests and a local commit for each.
The design above remains the acceptance criteria. Move verified items to [CHANGES.md](CHANGES.md).
Platform and browser claims require testing on those targets.

- [ ] Implement and verify FerretDB SQLite interoperability from the actual storage format.
  Verify shutdown controls on the remaining platforms beyond the verified macOS and Linux Unix signal paths.
  Remaining compatibility work includes explicit type changes, normalized
  typed migration and validation, and settings API parity beyond the
  supported settings and OpenProject dropdown metadata,
  legacy-root normalization, adminOnly/readOnly parity beyond the shared API
  cases verified in [CHANGES.md](CHANGES.md), and broader automatic-card policies.
  Remaining selection
  work includes legacy relation forms, relation paths outside copy operations,
  file-byte stability, authorization through later mutations, typed identifiers
  in other payloads, import permissions, and generic HTML data/query and other
  value-bearing paths. Profile large embedded-array matching and bound SQLite
  work sets and collected selection/export graphs.
  Remaining: resume-policy parity, Mongo-managed sparse and nested multikey account
  index parity, existing-account migration, typed custom values and legacy
  relations, file-store compatibility, strict 8.3 verification beyond Linux and macOS, and full
  Meteor application workflows. See [the remaining interoperability work](docs/ferret.md#verified-workflows-and-remaining-interoperability-work).
- [ ] Complete recipient selection parity for board activities without a saved plan.
  Verified interactive recovery and email scheduling cases are in [CHANGES.md](CHANGES.md).
- [ ] Complete language selection, translation rendering and RTL behavior.
  Translate remaining validation and error prose, longer instructions, and
  application labels and messages.
  Verified Corsican and Southern Sotho search help is recorded in [CHANGES.md](CHANGES.md).
  Review the nine low-confidence Acehnese compatibility phrases retained in
  the catalog. They have no direct references in the current Pascal or
  JavaScript UI. Verify RTL behavior on retro browsers.
  Review wrong-language, mixed-language and untranslated entries beyond the
  Arabic batch. Translate and verify remaining pages and errors. The
  [completed read-only cases](CHANGES.md) cover heading alignment and
  language switching on missing avatar, export attachment and file preview
  pages in macOS WebKit and Chromium. Continue the audit on other pages
  and verify the read-only cases in retro browsers.
- [ ] Verify responsive HTML4 colors and workflows on retro browser targets.
  Extend responsive color and workflow acceptance beyond the Linux Dillo and
  NetSurf cases recorded in [CHANGES.md](CHANGES.md).
- [ ] Extend the read-only WeKan data folder pages.
  Verify additional grain layouts beyond the root, wrapped, and nested-directory cases in CHANGES.md.
  Verify Windows runtime, other target builds, and retro browsers beyond the
  Linux Dillo and NetSurf and macOS WebKit and Chromium cases documented in the changelog.
- [ ] Verify embedded assets and builds on the remaining platforms.
  Verify ARM runtime and ELF metadata (FPC 40374 and Debian 1114725), Windows
  runtime/DLL/entropy/shutdown, physical amd64 hardware, Amiga-family SQLite
  linkage or CLI transport and runtime, and AROS SDK builds on supported CPUs.
  Track AROS ARM64/m68k/PowerPC compiler support and verify other cross-target
  builds and platform-specific behavior.

Already implemented before this checklist: PBKDF2 password hashing in `wlpasswd.pas`,
web/API password verification, registration, loopback tenant provisioning, REST API
subset and the initial Global Admin panel. These need regression coverage as their
related workflows are completed; they are not missing skeletons.
