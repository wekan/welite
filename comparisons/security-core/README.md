# WeKan Security Core

The server runs the FreePascal policy. SPARK Ada provides an independently
compiled model with contracts. JavaScript runs the same policy in Meteor.
WeNe compiles VB.NET to native Amiga code. All four implementations use
the same Python reference. WeLite needs only FreePascal at build time for
the policy itself.

| Model | Role | Verification |
| --- | --- | --- |
| [FreePascal](freepascal/wlsec.pas) | Shared with the server through a link to src/wlsec.pas | Checked build, SQLite and HTTP tests |
| [SPARK Ada](spark-ada/wlsec.ads) | Pure function with an explicit postcondition | GNATprove checks necessary conditions for every grant, termination and data dependencies |
| [JavaScript](javascript/securityCore.js) | Dependency-free CommonJS policy for Meteor 3 | Same decision vectors under Node.js |
| [VB.NET](vbnet/SecurityCore.vb) | WeNe offline editor and CardVB | CopperSharp HUNK decisions in vamos on 68000, 68020 and 68040 |
| [Python](python/secvec.py) | Independent reference and test runner | Checks both grants and refusals, including named regressions |

All four functions decide 11 actions including the unknown action,
six normalized roles and ten Boolean facts. All 67,584 combinations agreed
in a macOS ARM64 run with FPC 3.3.1, GNAT 16.1, GNATprove 16.2 and Node.js 26.15.1.
Removing the destination permission check from a temporary SPARK copy
caused the proof to fail. A function denying everything could satisfy the
one-way contract, so the positive tests matter too.

## Creating boards, changing visibility and saving templates

[FreePascal](freepascal/wlbdpol.pas), [SPARK Ada](spark-ada/board_policy.ads)
and [JavaScript](javascript/boardPolicy.cjs) also evaluate a separate matrix
of five operations including the unknown operation, each with 12 Boolean
facts. Python checks all 20,480 board results. The JavaScript board model runs
only in this comparison. The Meteor and WeNe role comparisons keep their
original 67,584 inputs.

The WeLite server reads the facts for creation, copying and visibility
changes from SQLite. It checks template destinations against the user's
typed profile pointers and active membership. SQL rechecks permissions
inside the write transaction. The model covers destination selection for
templates. Source access, list placement and concurrent changes also need
the HTTP tests in `tests/hoftmpl.py` and `tests/hofboard.py`.

| Decision | Effect |
| --- | --- |
| `deny` | Refuse the operation. |
| `allow` | Proceed with the selected visibility or template destination. |
| `forcePrivate` | Create or copy the board with private visibility. |

The Ada postcondition specifies all three outcomes. GNATprove 16.2
proved it on macOS ARM64. A temporary version that returned `Allowed`
instead of `Force_Private` failed the postcondition check.

## Avatar access and raw file downloads

[FreePascal](freepascal/wlfilpol.pas), [SPARK Ada](spark-ada/file_policy.ads)
and [JavaScript](javascript/filePolicy.cjs) share 48 avatar decisions
and 18 MIME inputs with the Python reference. This brings the comparison
to 88,130 decisions per implementation. Only FreePascal runs in WeLite.

The server reads the owner, named board and current membership in one
query. A signed-in user can read a stored avatar. Anonymous access requires
a known owner with active membership on the named public, unarchived
board. The URL prefix alone cannot establish ownership. Unknown operations
are denied. The 48 decisions cover three operations and all combinations
of four Boolean facts.

The second check applies after authorization. The test runner passes
the same MIME strings to each implementation, including empty input,
parameters and near matches. Only six exact raster types allow inline
display of raw bytes. The separate sanitized SVG preview has its own HTTP
tests. The SPARK contracts cover both the access decision and exact
membership in the raster allowlist.

## Scope

Only server code may derive the facts. Bind every identifier to the current
tenant, board and actor before authorizing an operation. ActiveGrant means a
current grant for the requested resource, or an enabled eligible account for
domain enrollment. VisibleBoard is for public or instance reads without a
member role. Assigned roles cannot fall back to public full-board access.
Reader includes comment-only and worker roles for the modeled operations.

The current adapters in src/wlaccess.pas and src/wlguard.pas cover board
access, planned card moves, list edits, archive, restore and soft removal.
Board exports check visibility and full card scope. Membership and domain
writes require management rights. Domain enrollment with a verified email
remains a separate modeled operation. REST card edits, checklist changes
and card attachment writes bind the card to its stored list before writing.
Whole-list changes require unrestricted board edit rights and the current
list write permission. WIP settings also require board administration.
Callers bind resource identifiers and check the expected archive state.
The SQL guard rechecks membership and list permissions in the transaction.
A selection edit checks the rows on the form. A deep clone or deletion
also checks the stored lists of descendants. Moving a checklist or item
resolves the parent card even when the selection omits it. Dependency
creation checks both endpoint lists alongside the dependency role checks.
Editing or removing a dependency changes the source card.

Comment posting, edits and deletion check the board comment grant and the
list comment rule. Assigned-only roles must still be assigned to that card.
A moderator needs board administration and a missing or explicitly false
`restrictCommentEditing` flag. The author can change their own comment
when moderation is restricted.
The CommentWriteBleed example models the board write decision. The HTTP
test in tests/shrhttp.py verifies that comment-only users can post where
allowed and cannot create cards or checklists. History replay checks the
stored card before and after modifying comments and checklist entries.
The native test in tests/store.py changes a parent during undo and checks
that both changes roll back and the same undo can be retried.

CI checks every explicit HTTP method, path and handler name against the
JSON files in security/. Use `python3 tests/routepol.py --pending` to list
new registrations. These checks cover the registration table. HTML5 form
dispatch, route rewriting and method calls also run before that table.
`tests/methodpol.py` checks the session boundary of the named HTML5 methods.
It does not establish per-resource access. Use `tests/routechk.py` for
adapter checks and the HTTP suites for runtime behavior.

The proof does not cover the database, HTTP handlers, issuer validation or the mapping
of raw roles to facts.

## Reproduce from the WeLite root

Use an existing temporary directory on the repository filesystem for TMPDIR.
With the repositories in their usual locations, run

```sh
export TMPDIR="$(cd ../.. && pwd)/tmp"
mkdir -p "$TMPDIR"
python3 tests/hof.py ../wekan.fi/hall-of-fame
python3 tests/hofcase.py
python3 tests/routepol.py --strict
python3 tests/methodpol.py
python3 tests/routechk.py
python3 comparisons/security-core/python/secvec.py
python3 tests/access.py
python3 tests/admin.py
SEC_OBJ="$(mktemp -d "$TMPDIR/proof.XXXXXX")"
export SEC_OBJ
trap 'rm -rf "$SEC_OBJ"' EXIT
gnatprove -Pcomparisons/security-core/spark-ada/core.gpr --mode=prove --checks-as-errors=on
```

The two database and HTTP suites need the full WeLite compiler environment
including SQLite, FCL and fpsha256. The comparison needs FPC, gnatmake and Node.js.
Keep javascript/securityCore.js identical to models/lib/securityCore.js in
WeKan. From the usual WeLite checkout, verify this with
`cmp comparisons/security-core/javascript/securityCore.js ../../../models/lib/securityCore.js`.
WeKan keeps its own copy so release builds need no companion checkout.
The proof also needs GNATprove and GPRbuild.

## Native WeNe comparison

With WeNe and its CopperSharp and vamos prerequisites installed alongside
WeLite, run `(cd ../wene && ./build.sh security-test)`. This separate test
checks that vbnet/SecurityCore.vb matches WeNe src/SecurityCore.vb and
compares 67,584 decisions per emulated CPU against the Python reference.
WeNe keeps its own source so standalone builds work. Its SQLite editor
applies normal-role list locks to an offline copy without authenticating
a user. The full role matrix is tested in the comparison executable.

## Catalog maintenance

[The snapshot](../../security/hof.json) follows one record per published
table row plus the separate upstream dependency entry. Some historical rows
group several findings. Categories, primary operations and checks are proposed
review labels. Multiple findings may require other checks.

The regressionTest flag means a named positive and negative policy example in
[cases.json](../../security/cases.json). Each role example specifies the action,
allowed role and facts removed from an otherwise permitted input. An
optional fourth value changes the role for the refusal. For example, an
editor cannot perform management actions even with every Boolean fact set.
Linked card examples specify the source role, destination role, missing
facts and expected outcome. The runner combines each model's `editCard`
and `writeBoard` decisions with the destination list permission. The
HTTP tests check the database facts and rollback separately.

Board and avatar examples specify an operation, a list of true facts and the
expected decision. Omitted facts are false. For each fact that can change
an outcome, the catalog must contain two cases that differ in that fact
alone and produce different decisions. The audit also requires every
reachable outcome, including forced privacy for creation and copying.
File disposition examples give an operation, MIME string and either
`inline` or `download`. Both file routes require examples for PNG, SVG,
JavaScript, HTML and XML.

The optional resourceOperation field keeps the original operation name when
the policy models its authorization as a more general action. This covers one
policy property and makes no claim about full incident reproduction or tests
in other repositories. Use `python3 tests/hof.py --strict` to list outstanding
GHSA rows. The normal CI check verifies the pinned snapshot and case links.
When updating, review the changed rows against the site and update the
revision in both hof.json and the workflow.


The separate `httpRegressionTest` flag links a report to a function or a
group of functions in
[tests/hofhttp.py](../../tests/hofhttp.py). Run `python3 tests/hofhttp.py`
from the repository root with the server build prerequisites and sqlite3.
The suite starts a fresh local server for each SQLite backend, creates
accounts, and checks both allowed and denied operations over HTTP.
Set `WELITE_VIEW_BACKEND=linked` or `WELITE_VIEW_BACKEND=cli` to choose one.
The Security Core workflow runs both. `python3 tests/hof.py --pending` lists
GHSA records missing both kinds of tests. A named HTTP test covers the
operation it exercises. Other findings in the same report may remain open.

For a report with separately reviewed findings, use a `findings` object
in `security/hof.json`. Its keys name the individual tests in the report's
`CASES` entry. Each value lists the checks for that finding. Their union
must equal the record's `requiredChecks`. CrossBoardExportBleed has one
test for checklist scope in JSON and ZIP and another for CSV and TSV
export policy. The inventory counts both tests and counts the report once.
The PDF content checks use the built-in WinAnsi fallback so the tests can
read the text runs without an external PDF reader.

## Shared rule tests

Point `FERRETDB` at a FerretDB executable with SQLite support and set
`FPC` to the compiler used for the HTTP server. The CLI backend needs a
sqlite3 executable with extension loading. From the WeLite checkout run

```sh
for backend in linked cli
do
  WELITE_SHARED_BACKEND="$backend" WELITE_SHARED_RULE_LINKS=1 python3 -Bu tests/shrhttp.py
  WELITE_SHARED_BACKEND="$backend" WELITE_SHARED_RULE_BUTTONS=1 python3 -Bu tests/shrhttp.py
  WELITE_SHARED_BACKEND="$backend" WELITE_SHARED_RULE_DESTINATIONS=1 python3 -Bu tests/shrhttp.py
done
python3 -Bu tests/rules.py
```

Each HTTP run uses an independent database and exercises live role changes.
The 16 portable RuleBleed cases combine board write and card move decisions
for the creator and the triggering user. The destination suite also checks
stored reference types, direct links, list locks and the order of moved cards.
The final suite waits for a scheduler tick and verifies that cross-board and
non-string references cannot activate a disabled rule's trigger on another
card. The portable RuleButtonBleed cases model the card edit decision.
The shared HTTP tests also check cardless buttons and multi-action commands.
