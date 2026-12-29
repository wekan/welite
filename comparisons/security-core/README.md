# WeKan Security Core

The server runs the FreePascal policy. SPARK Ada provides an independently
compiled model with contracts. JavaScript runs the same policy in Meteor. Python checks all three implementations. The
server needs neither GNAT nor a Python interpreter.

| Model | Role | Verification |
| --- | --- | --- |
| [FreePascal](freepascal/wlsec.pas) | Shared with the server through a link to src/wlsec.pas | Checked build, SQLite and HTTP tests |
| [SPARK Ada](spark-ada/wlsec.ads) | Pure function with an explicit postcondition | GNATprove checks necessary conditions for every grant, termination and data dependencies |
| [JavaScript](javascript/securityCore.js) | Dependency-free CommonJS policy for Meteor 3 | Same decision vectors under Node.js |
| [Python](python/secvec.py) | Independent reference and test runner | Checks both grants and refusals, including named regressions |

All three functions decide 11 actions including the unknown action,
six normalized roles and ten Boolean facts. All 67,584 combinations agreed
in a macOS ARM64 run with FPC 3.3.1, GNAT 16.1, GNATprove 16.2 and Node.js 26.15.1.
Removing the destination permission check from a temporary SPARK copy
caused the proof to fail. A function denying everything could satisfy the
one-way contract, so the positive tests matter too.

## Scope

Only server code may derive the facts. Bind every identifier to the current
tenant, board and actor before authorizing an operation. ActiveGrant means a
current grant for the requested resource, or an enabled eligible account for
domain enrollment. VisibleBoard is for public or instance reads without a
member role. Assigned roles cannot fall back to public full-board access.
Reader includes comment-only and worker roles for the modeled operations.

The current adapters in src/wlaccess.pas and src/wlguard.pas cover board
access, PlanCardMove and SoftRemoveViewList. These writes still require
unrestricted board edit rights. Their callers bind resource identifiers.
The SQL guard rechecks membership and list permissions in the transaction.
Other modeled actions are specifications for later integration. The proof
does not cover the database, HTTP handlers, issuer validation or the mapping
of raw roles to facts.

## Reproduce from the WeLite root

Use an existing temporary directory on the repository filesystem for TMPDIR.
With the repositories in their usual locations, run

```sh
export TMPDIR="$(cd ../.. && pwd)/tmp"
mkdir -p "$TMPDIR"
python3 tests/hof.py ../wekan.fi/hall-of-fame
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

## Catalog maintenance

[The snapshot](../../security/hof.json) follows one record per published
table row plus the separate upstream dependency entry. Some historical rows
group several findings. Categories, primary operations and checks are proposed
review labels. Multiple findings may require other checks.

The regressionTest flag means a named positive and negative policy example in
[cases.json](../../security/cases.json). Each example specifies the action,
role and facts removed from an otherwise permitted input. This covers one
policy property and makes no claim about full incident reproduction or tests
in other repositories. Use `python3 tests/hof.py --strict` to list outstanding
GHSA rows. The normal CI check verifies the pinned snapshot and case links.
When updating, review the changed rows against the site and update the
revision in both hof.json and the workflow.
