#!/bin/bash
# Run all Lean unit tests under lean_frontend/test/Unit/.
# Each test is a [[lean_exe]] in lakefile.toml that exits 0 on pass.
#
# Usage: ./scripts/test_unit.sh [test-name | --core-quote-libc]
#   With no args, runs all tests.
#   With a name, runs just that test (e.g. fresh-int-test).
#   --core-quote-libc runs the separate Tier B quotation cases in both conventions.

# Resolved before any cd (used by the exec-purity gate at the end).
PURITY_SH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/check_exec_purity.sh"
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
set -euo pipefail

# List of unit test executables (must match [[lean_exe]] names in lakefile.toml)
UNIT_TESTS=(
    "effects-proof-test"
    "totality-proof-test"
    "core-parser-test"
    "fresh-int-test"
    # arc-10 S3: pretty-printer mirrors vs recorded oracle outputs
    "pp-test"
    # FUEL arc (2026-09-03): the consumer-shaped exemplar theorem over the
    # shipped pipeline (test/Unit/FuelExemplar.lean) — compile-time proof,
    # main reports success; its cone is probed by check_theorem_axioms.sh
    "fuel-exemplar-test"
    "monadic-failstop-test"
    "stop-test"
    # allocator soundness (upstream-tray draft 44, 2026-09-16): the four draft-44
    # states on the actual CerbMem.allocator; its import compiles the kernel theorem
    "allocator-soundness-test"
    # semantics-audit repairs D1 (2026-09-11): CerbFloat.of_string binary64 bit-pattern pins
    "float-literal-test"
    # semantics-audit repairs D3 (2026-09-11): Ctype_aux.are_compatible array-bound arm (finding 5)
    "are-compatible-test"
    # parser-progress-measure D4.2 (2026-09-15): the many/many1 restatement's equivalence theorems
    "many-restatement-test"
    # seam-hygiene H1 (2026-09-18): the seams' failure leaves are opaque — #guard_msgs on the
    # two failing rfl probes + `failwithI` opaque in the environment + default-arm controls
    "opaque-failure-test"
    # program-data parameters E-A (2026-09-20): the enum's compatible type is program data —
    # the design note §4 kernel pins + the retired-name negative controls
    "enum-data-test"
    # D-S: run digest as state, kernel acceptance facts and old-arity rejection.
    "run-digest-test"
    # Cabs JSON positions (2026-10-16): the lexing position beside the source position —
    # five-field import fail-closed (missing/ill-typed field refused), printers and the
    # library-location input read the source triple only, equality over all five, the
    # committed fixture carries the fields.
    "cabs-import-test"
    # match-pattern-arity (2026-09-20, cerberus-sl item 7): match_pattern/typecheck_pattern fail
    # closed on tuple-arity mismatch — T1–T3 by rfl, T4 negative control, T5 typing pin (runtime)
    "match-pattern-arity-test"
    # SC WP0 (2026-09-25/26): passive load/store receipts — erasure proofs + the primitive/ND
    # diagnostic; also Tier A row 13's Lean consumer. Args: fuel, iteration count, capture mode.
    "memory-access-test"
    # PNVI arc S2 (2026-10-07): the default-mode wrappers CerbMem.reconstructValue(_lemFuel) equal
    # the parameterised references at productionDiagnostics (kernel); separate historical
    # instances recover the old bodies; runtime controls of the PNVI helpers
    "reconstruct-legacy-test"
    # PNVI arc S3 (2026-10-07): the PNVI-ae-udi arms' runtime witnesses (default-instance
    # controls beside them) + the compile-time R-PNVI-nn refusal pins. Arg: fuel.
    "pnvi-arms-test"
    # Core quotation: whole-file fixture/corpus/multi-TU round trips and mutations.
    # The standalone and user-linked libc round trips have their own Tier B row.
    "core-quote-test"
)

# ---------------------------------------------------------------------------
# Sync gate (arc-4 S5f, audit G2). Lake compiles from lean_frontend/generated/
# (srcDir), NOT from lean_frontend/ — a stale generated/ copy of a
# hand-written file silently launders edits out of the binary (observed:
# generated/Main.lean lacked the S1r floor probe; 2026-09-02: a merged
# CerbMem.lean change never reached the binary while the driver-freshness
# stamp read green). Since hotfix fix/freshness-copy-gap the gate is
# tools/check_handwritten_sync.sh — the copy set is enumerated from
# lean_frontend/handwritten_copy.manifest, the SAME file the Makefile
# recipe copies from (the inline awk parse of the Makefile that lived
# here was a second, drift-prone reader). Fail-closed: missing/empty
# manifest, a missing file on either side, any byte drift, or an
# unlisted lean_frontend/*.lean fails the suite. The same tool gates
# check_driver_fresh --record-lean/--check and common.sh build_lean.
# ---------------------------------------------------------------------------
if ! "$PROJECT_ROOT/tools/check_handwritten_sync.sh"; then
    echo "${RED}test_unit: sync gate FAILED — hand-written/generated drift; the built binary does not correspond to the sources${NC}"
    exit 1
fi

cd "$PROJECT_ROOT/lean_frontend"

core_quote_libc=0
if [[ "${1:-}" == --core-quote-libc ]]; then
    if [[ $# -ne 1 ]]; then
        echo "test_unit: --core-quote-libc takes no further arguments" >&2
        exit 2
    fi
    TESTS=("core-quote-test")
    core_quote_libc=1
elif [[ $# -gt 0 ]]; then
    TESTS=("$@")
else
    TESTS=("${UNIT_TESTS[@]}")
fi

total_pass=0
total_fail=0

for test in "${TESTS[@]}"; do
    echo
    echo "=== $test ==="
    "$SCRIPT_DIR/capped" lake build "$test" 2>&1 | tail -3
    bin="./.lake/build/bin/$test"
    test_args=()
    # The C-TF1 test receives its fuel explicitly: 2 is liftND + liftAction's
    # minimum, and the second run checks a larger caller-selected budget.
    if [[ "$test" == monadic-failstop-test ]]; then test_args=(2 17); fi
    # The item-7 closure round's Elet/PElet runtime routes need an ambient LemFuel; the exe
    # takes it here (no fuel numeral in test/Unit/MatchPatternArityTest.lean).
    if [[ "$test" == match-pattern-arity-test ]]; then test_args=(17); fi
    # WP0 diagnostic: the suite fuel, zero stream iterations, capture on (row 13 runs the full grid).
    if [[ "$test" == memory-access-test ]]; then test_args=(17 0 on); fi
    # PNVI arc S3: the suite fuel (no fuel numeral in test/Unit/PnviArmsTest.lean).
    if [[ "$test" == pnvi-arms-test ]]; then test_args=(17); fi
    if [[ "$test" == core-quote-test ]]; then
        test_args=(--fuel 1000000)
        if [[ "$core_quote_libc" == 1 ]]; then test_args+=(--libc); fi
    fi
    if "$bin" "${test_args[@]}"; then
        echo "${GREEN}✓ $test PASSED${NC}"
        total_pass=$((total_pass + 1))
    else
        echo "${RED}✗ $test FAILED${NC}"
        total_fail=$((total_fail + 1))
    fi
    if [[ "$core_quote_libc" == 1 ]]; then
        if "$bin" "${test_args[@]}" --switches=inner_arg_temps; then
            echo "${GREEN}✓ $test (inner_arg_temps) PASSED${NC}"
            total_pass=$((total_pass + 1))
        else
            echo "${RED}✗ $test (inner_arg_temps) FAILED${NC}"
            total_fail=$((total_fail + 1))
        fi
    fi
done

echo
echo "=========================================="
echo "Total: $total_pass passed, $total_fail failed"
if [[ $total_fail -gt 0 ]]; then
    exit 1
fi

# The standalone Tier B row owns just the libc quotation check. The ordinary
# row-1 invocation below still runs every shared gate; do not duplicate that
# full battery when the ladder reaches the separate libc row.
if [[ "$core_quote_libc" == 1 ]]; then
    exit 0
fi

# Purity gate for the execution slice (arc 2; ENFORCING since S2).
# Absolute path resolved up front (the test loop cd's around), and the
# hook FAILS CLOSED: a missing or failing script fails the suite. Its
# --selftest (17 plants on scratch copies, incl. the lem-repin-4e70bb5
# pre-merge audit's Q22 split application and Q13/Q14/Q19 unmodelled-lexeme
# refusals; 2026-10-04) runs first so a vacuous gate cannot read CLEAN.
if ! "$PURITY_SH" --selftest; then
    echo "test_unit: exec-purity gate SELFTEST FAILED"
    exit 1
fi
if ! "$PURITY_SH"; then
    echo "test_unit: exec-purity gate FAILED"
    exit 1
fi

# Axiom-cone gate (arc 2 S5a): fails closed like the purity gate.
AXIOM_SH="$(dirname "$PURITY_SH")/check_theorem_axioms.sh"
if ! "$AXIOM_SH"; then
    echo "test_unit: axiom-cone gate FAILED"
    exit 1
fi

# `sorry`-token SOURCE census (FUEL arc rider, 2026-09-03; design
# lean_frontend/docs/2026-09-02_fuel-arc-design.md §5): comment-stripped
# scan of generated/ + hand-written + test + the LemLib copy, expected 0
# (the axiom gate probes sorryAx in CONES only; this sees the text).
# Fail-closed: empty scan set = FAIL.
SORRY_SH="$(dirname "$PURITY_SH")/check_sorry_token.sh"
if ! "$SORRY_SH"; then
    echo "test_unit: sorry-token gate FAILED"
    exit 1
fi

# FUEL classifier selftest (FUEL arc, 2026-09-03; design §3.4): the one
# classify_fuel_outcome every classifying lane uses, against fixture
# captures incl. the three mandated negatives. Fail-closed.
FUELCLS_SH="$(dirname "$PURITY_SH")/test_fuel_classifier.sh"
if ! "$FUELCLS_SH"; then
    echo "test_unit: FUEL classifier selftest FAILED"
    exit 1
fi

# Byte protocol and real subprocess capture plants (validation foundations).
if ! "$(dirname "$PURITY_SH")/test_gcc_capture.sh"; then
    echo "test_unit: native stream capture probes FAILED"
    exit 1
fi
if ! python3 "$(dirname "$PURITY_SH")/test_observations.py"; then
    echo "test_unit: observation codec/capture plants FAILED"
    exit 1
fi
if ! python3 "$PROJECT_ROOT/scripts/test_stops.py" --lean-bin "$PROJECT_ROOT/lean_frontend/.lake/build/bin/stop-test"; then
    echo "test_unit: outcome protocol codec/adapter tests FAILED"
    exit 1
fi
if ! python3 "$(dirname "$PURITY_SH")/test_capture_prerequisites.py"; then
    echo "test_unit: bridge capture / generator build-status plants FAILED"
    exit 1
fi
if ! python3 "$(dirname "$PURITY_SH")/test_release.py"; then
    echo "test_unit: release runner plants FAILED"
    exit 1
fi
if ! python3 "$(dirname "$PURITY_SH")/test_failure_census.py"; then
    echo "test_unit: failure census instrument tests FAILED"
    exit 1
fi
if ! python3 "$(dirname "$PURITY_SH")/test_upstream_oracle_instrument.py"; then
    echo "ERROR: independent oracle instrument plants failed" >&2
    exit 1
fi

# Verdict-extractor selftest (P0 instrument repair 2026-09-05, whole-project
# audit F3): test_exec.sh's extract_verdict_seq must keep the WHOLE Defined
# line (value, stdout, stderr, blocked) as the VAL token — hermetic plants
# (no binaries): the audit's same-value/different-stdout pair yields distinct
# tokens (and the pre-repair extractor's collapse is reproduced so the plant
# cannot be vacuous), different-stderr, escaped payload byte-exact,
# multi-outcome order, embedded text is payload, Undefined unchanged.
# Fail-closed.
EXEC_SH="$(dirname "$PURITY_SH")/test_exec.sh"
if ! "$EXEC_SH" --selftest; then
    echo "test_unit: test_exec verdict-extractor SELFTEST FAILED"
    exit 1
fi

# No-fuel-numerals gate (fuel-parameter arc, 2026-09-04): no fuel numeral
# in the Lean text a consumer reasons against (seams, generated, tests,
# speclab) except Main.lean's `--fuel` default, and (W1, PNVI arc S1) no
# `instance` declaration of `CerbGlobal.Switches` — a speedbump against an
# accidental default switch set, not adversarially robust (Main.lean's local
# `letI` wins for every lane), nor (W3, impl-profile S1) of the implementation
# profile class `CerberusImpl.ImplProfile`, the same speedbump. The gate's own
# plant battery (--selftest: F1-F6, A1-A3, W1, W3, W2 planted red, unplanted green) runs first so a silently
# vacuous gate cannot pass. Fail-closed.
NOFUEL_SH="$(dirname "$PURITY_SH")/check_no_fuel_numerals.sh"
if ! "$NOFUEL_SH" --selftest; then
    echo "test_unit: no-fuel-numerals gate SELFTEST FAILED"
    exit 1
fi
if ! "$NOFUEL_SH"; then
    echo "test_unit: no-fuel-numerals gate FAILED"
    exit 1
fi

# Fuel-parametricity pin set (fuel-parameter arc, pre-merge audit M1): the
# generated tree's ambient fuel wrappers must equal the set pinned by the
# 64 `∀ n, @f ⟨n⟩ = f_lemFuel n` examples of TotalityProofTest.lean Part 1,
# both directions (a new fuel'd function without a pin is RED; regenerate
# with scripts/gen_fuel_parametricity.py --emit). Fail-closed (vacuity
# guard inside the script). Its --selftest (6 plants, incl. the lem-repin-4e70bb5
# pre-merge audit's G2/G3/G6 wrapper shapes the strict pattern does not read,
# caught by the tolerant `LemFuel.fuel` cross-check; 2026-10-04) runs first.
GENPIN_PY="$(dirname "$PURITY_SH")/gen_fuel_parametricity.py"
if ! python3 "$GENPIN_PY" --selftest; then
    echo "test_unit: fuel-parametricity pin-set SELFTEST FAILED"
    exit 1
fi
if ! python3 "$GENPIN_PY" --check; then
    echo "test_unit: fuel-parametricity pin-set check FAILED"
    exit 1
fi

# Lakefile-roots gate (fuel-parameter arc, 2026-09-04; lem-lean fuel-measure
# record §6.4 item 8): every generated module — the `_auxiliary` obligation
# carriers included — is a Lake root, both directions; plant-tested by its
# --selftest. Fail-closed.
ROOTS_SH="$(dirname "$PURITY_SH")/check_lakefile_roots.sh"
if ! "$ROOTS_SH" --selftest; then
    echo "test_unit: lakefile-roots gate SELFTEST FAILED"
    exit 1
fi
if ! "$ROOTS_SH"; then
    echo "test_unit: lakefile-roots gate FAILED"
    exit 1
fi

# Fuel-forms gate (fuel-parameter arc C2, 2026-09-04; P0 audit-F2 repair
# 2026-09-05): the consumer's (A)/(B)/(C) requirement made mechanical — every
# fuel'd worker in the compiled environment is MEASURED (obligation of the
# contract's shape INCLUDING the argument correspondence against the wrapper's
# own body and μ = the wrapper's measure; obligation + proof cones ⊆ the
# standard three), ABSORBING = kill at zero (its _zero lemma states the WORKER
# at literal fuel 0 on its own binders = the monad's absorbing element, cone ⊆
# the standard three; propagation NOT proved — lem TODO 13), or an AMBIENT
# worker that is either unreachable from the drive cone (kernel constant
# closure, mutual blocks included) or a reviewed row of
# scripts/fuel_forms_pending.txt (both directions). Plant-tested by its
# --selftest (25 plants incl. the whole-project audit's two decoys verbatim
# and the F-1 stale-carrier plant P24, 2026-09-20).
# Fail-closed.
FUELFORMS_SH="$(dirname "$PURITY_SH")/check_fuel_forms.sh"
if ! "$FUELFORMS_SH" --selftest; then
    echo "test_unit: fuel-forms gate SELFTEST FAILED"
    exit 1
fi
if ! "$FUELFORMS_SH"; then
    echo "test_unit: fuel-forms gate FAILED"
    exit 1
fi

# Failure-reach register gate (fuel-pending close-out 2026-09-08; option C of the
# pure-failure reachability census — the TRIPWIRE of the parked twin design):
# every PURE failure site (failwithI/panic!) in the execution dependency closure
# = a row of scripts/failure_reach_register.txt with its position class (the
# census's token-level classifier, scripts/failure_position.py) and its reviewed
# reach class (UNREACHABLE-BY-INVARIANT / REACHABLE / UNKNOWN), both directions;
# a NEW site, a stale row, a moved position class, a DISCARDABLE generated
# let-binding (the F1 shape) or an unsealed class edit is RED with the rows named.
# Rebuilds the one-module reach instrument (tests/failure-probes/FailureReach.lean,
# ~6 s, ~1.8 GB under capped) — unit-scale, measured 2026-09-08 — so it rides
# here as well as in LADDER Tier B; --selftest plants first (a new site, a dead
# let, an unsealed class edit, a phantom row, an edited tally). Fail-closed.
REACH_SH="$(dirname "$PURITY_SH")/check_failure_reach.sh"
if ! "$REACH_SH" --selftest; then
    echo "test_unit: failure-reach register gate SELFTEST FAILED"
    exit 1
fi
if ! "$REACH_SH"; then
    echo "test_unit: failure-reach register gate FAILED"
    exit 1
fi

# Totality gate (arc 3): the exec slice is partial-free (empty allowlist).
# ENFORCING and fail-closed like the gates above.
if ! bash "$(dirname "$PURITY_SH")/test_version.sh"; then
    echo "test_unit: version identity tests FAILED"
    exit 1
fi
TOTALITY_SH="$(dirname "$PURITY_SH")/check_exec_totality.sh"
if ! python3 "$(dirname "$PURITY_SH")/test_exec_totality.py"; then
    echo "test_unit: exec-totality admission tests FAILED"
    exit 1
fi
if ! ENFORCE=1 "$TOTALITY_SH"; then
    echo "test_unit: exec-totality gate FAILED"
    exit 1
fi

# Lem-sync gate (hotfix arc/hotfix-libc-floor, 2026-08-22):
# ocaml_frontend/generated (gitignored `make prelude-src` output) must
# be content-in-sync with the frontend .lem sources — a stale tree
# builds a wrong oracle that the arc-13 single-supply backstop floors
# wholesale (the post-merge libc.co certification failure). Stamp
# written only by the generation recipe; checker also wired into the
# dune graph (ocaml_frontend/dune lem_sync_checked -> runtime/libc .co
# rules). Self-contained and fail-closed — unlike fork-drift layer 2
# below, it never skips. Record:
# lean_frontend/docs/2026-08-22_arc13-hotfix-libc-floor.md.
LEMSYNC_SH="$PROJECT_ROOT/tools/check_lem_sync.sh"
if ! bash "$LEMSYNC_SH" --check; then
    echo "test_unit: lem-sync gate FAILED"
    exit 1
fi
# Lean-side lem-sync stamp (S-basket item 6, 2026-09-01): the same
# staleness class for lean_frontend/generated — the semantics-first
# split's finding 6 (a stale primed tree masked a real debug-lane
# movement). Recorded by `make lean-prelude-src`; fail-closed here.
if ! bash "$LEMSYNC_SH" --check-lean; then
    echo "test_unit: Lean lem-sync gate FAILED"
    exit 1
fi

# Fork-drift gate (arc-10 audit follow-up, [USER] mandate): the oracle
# surface (frontend model, ocaml_frontend, memory, util, parsers,
# backend/{common,driver,lean_export}, runtime, opam files) must equal
# the reviewed manifest scripts/fork_drift_manifest.txt (as a SET,
# C-locale canonical, duplicates fatal), and the generated-OCaml
# fork-vs-upstream deltas must match their pinned hashes (spec:
# lean_frontend/docs/2026-08-21_fork-drift-review.md §6). Fail-closed like
# the gates above — INCLUDING its prerequisites since the P0 instrument
# repair (2026-09-05, whole-project audit F4): a missing upstream remote or
# generated tree is rc 1, no longer a loud rc-0 SKIP this caller read as
# success. The development opt-in CERB_FORK_DRIFT_DEV_SKIP is explicitly
# UNSET here (env -u) so it cannot reach the gate from the ambient
# environment. Plant-tested by its --selftest (locale/order/name-drift/
# duplicate/missing-ref/missing-tree/opt-in/lem-pin plants) first.
DRIFT_SH="$(dirname "$PURITY_SH")/check_fork_drift.sh"
if ! env -u CERB_FORK_DRIFT_DEV_SKIP "$DRIFT_SH" --selftest; then
    echo "test_unit: fork-drift gate SELFTEST FAILED"
    exit 1
fi
if ! env -u CERB_FORK_DRIFT_DEV_SKIP "$DRIFT_SH"; then
    echo "test_unit: fork-drift gate FAILED"
    exit 1
fi

# Pin-site agreement leg (public-readiness M9 fresh-clone test, 2026-09-25):
# the lem-lean pin must be ONE value at every site that names it — the
# fork-drift manifest's lem-pin, the Lake rev, the two lake-manifests and
# the README's newcomer pin command (the sweep had moved every machine-read
# site but not the README line; a literal newcomer then failed row 1).
# Plant-tested (--selftest), fail-closed.
PIN_SITES_SH="$(dirname "$PURITY_SH")/check_pin_sites.sh"
if ! "$PIN_SITES_SH" --selftest; then
    echo "test_unit: pin-site leg SELFTEST FAILED"
    exit 1
fi
if ! "$PIN_SITES_SH"; then
    echo "test_unit: pin-site agreement FAILED"
    exit 1
fi

# External-corpus pin checker (2026-11-24): the instrument the CN, libxml2 and pKVM lanes call
# on their corpus checkout. Its plants run here; the corpora themselves are checked by the
# lanes that read them, not by row 1.
if ! "$(dirname "$PURITY_SH")/check_external_pin.sh" --selftest; then
    echo "test_unit: external-pin checker SELFTEST FAILED"
    exit 1
fi

# Portable-build speedbump (2026-12-03): a consumer builds this repository on macOS (bash 3.2,
# a case-insensitive file system). No bash-4 construct in the scripts the build runs, no two
# tracked names differing only in case. Reads text; it does not show the build works on a Mac.
PORTABLE_SH="$(dirname "$PURITY_SH")/check_portable_build.sh"
if ! "$PORTABLE_SH" --selftest; then
    echo "test_unit: portable-build check SELFTEST FAILED"
    exit 1
fi
if ! "$PORTABLE_SH"; then
    echo "test_unit: portable-build check FAILED"
    exit 1
fi

# Fixture-freeze gate (2026-08-31 semantics-first split; the manifest is
# scripts/fixture_corpus.sha256): the lean_frontend/corpus
# differential-fixture set must match its pinned manifest exactly.
# ENFORCING and fail-closed like the gates above.
FREEZE_SH="$(dirname "$PURITY_SH")/check_fixture_freeze.sh"
if ! "$FREEZE_SH"; then
    echo "test_unit: fixture-freeze gate FAILED"
    exit 1
fi

# Renumber-instrument plant battery (effect-retirement C2 step 3):
# check_renumber_only.py adjudicates rebaseline admissions, so its
# refusal legs are TRUST properties — the committed adversarial pairs
# (string/comment holes s5/l1/l3/l4 + the C1-era plants) must refuse
# and the positive controls must admit, forever.
RENUM_PLANTS_SH="$(dirname "$PURITY_SH")/test_renumber_plants.sh"
if ! "$RENUM_PLANTS_SH"; then
    echo "test_unit: renumber-instrument plant battery FAILED"
    exit 1
fi

# CLI refusal witnesses (contract enforcement, CONTRACT.md §4.1, 2026-09-28):
# every CLI-refused area (--concurrency, --switches=…) must exit 2 with its
# named refusal; a control run without the flag must not be refused. Plants:
# a broken driver and a refuse-everything driver both fail it (record
# docs/2026-09-28_test-depth-actions-record.md).
CLI_REFUSALS_SH="$(dirname "$PURITY_SH")/check_cli_refusals.sh"
if ! "$CLI_REFUSALS_SH"; then
    echo "test_unit: CLI refusal witnesses FAILED"
    exit 1
fi

# Runtime resolution + library-location witnesses (bug hunt 2026-09-29, BUG-2
# and BUG-3; record docs/2026-09-29_bug-hunt-fixes-record.md §S2): the driver
# loads std.core/.impl only from `--runtime DIR` or CERB_INSTALL_PREFIX (the
# oracle's arms), never from the working directory; refuses otherwise; and
# refuses a Cabs location whose directory is suffix-library but not
# exact-library. --selftest first runs the witnesses against two plant
# drivers (one ignores the runtime, one refuses everything); both must fail.
RUNTIME_RES_SH="$(dirname "$PURITY_SH")/check_runtime_resolution.sh"
if ! "$RUNTIME_RES_SH" --selftest; then
    echo "test_unit: runtime-resolution witnesses FAILED"
    exit 1
fi

# Non-UTF-8 Cabs JSON refusal witnesses (bug hunt 2026-09-29, BUG-6 and K-5;
# record docs/2026-09-29_bug-hunt-fixes-record.md §S3): a raw byte >= 0x80 in
# a file name (#line, real path, #include) or an attribute string makes the
# oracle's cabs-json invalid UTF-8; the driver refuses (exit 2, attributed)
# instead of dying with an uncaught exception; ASCII controls agree with the
# oracle. --selftest: a pre-fix (uncaught exception) stub and a
# refuse-everything stub must both fail.
CABS_UTF8_SH="$(dirname "$PURITY_SH")/check_cabs_json_utf8.sh"
if ! "$CABS_UTF8_SH" --selftest; then
    echo "test_unit: non-UTF-8 Cabs JSON witnesses FAILED"
    exit 1
fi

# Inline-assembly refusal witnesses (2026-10-05, [USER 2026-10-05] ruled that
# inline asm is a loud refusal; record
# docs/2026-10-05_asm-refusal-record.md): asm statements (basic, extended,
# asm goto) are refused by the shared desugarer in BOTH engines with the
# attributed message; asm labels on declarators are refused by the shared
# parser (no Cabs JSON). Controls agree with the oracle. --selftest: a pre-fix
# erasing stub (both engines), a Lean-only erasing stub and a
# refuse-everything stub must all fail.
ASM_REFUSAL_SH="$(dirname "$PURITY_SH")/check_asm_refusal.sh"
if ! "$ASM_REFUSAL_SH" --selftest; then
    echo "test_unit: inline-assembly refusal witnesses FAILED"
    exit 1
fi

# Item-G refusal witnesses (2026-10-20, [USER 2026-10-20] ruled that where
# upstream left a case to a TODO the fork leaves it or refuses loudly, never
# inventing a verdict; record docs/2026-10-20_item-g-refusals-record.md): an
# overlapping memcpy (tray 56) and an allocation with an invalid alignment
# (tray 57) are refused by the concrete memory model in BOTH engines with
# byte-identical texts (oracle uncaught Failure, exit 125; Lean abort, exit
# 134); controls (non-overlapping copies incl. realloc, one allocation at each
# alignment the lanes use, the unchanged size-clause UB and zero-alignment
# crash) agree with the oracle. --selftest: a pre-fix answering pair, a
# Lean-only answering stub, a refuse-everything pair, a message-without-abort
# stub and an altered-text stub must all fail.
ITEM_G_SH="$(dirname "$PURITY_SH")/check_item_g_refusals.sh"
if ! "$ITEM_G_SH" --selftest; then
    echo "test_unit: item-G refusal witnesses FAILED"
    exit 1
fi

# Union-initializer refusal witnesses (item U, 2026-10-20, [USER 2026-10-20]:
# where upstream left a case to a TODO the fork leaves it or refuses loudly,
# never answering silently wrong; for union initializers, refuse rather than
# fix; record docs/2026-10-20_union-init-refusal-record.md): a braced union
# initializer whose member designator names a member other than the first is
# refused by the SHARED initializer desugarer (desugaring_init.lem moveTo_aux)
# in BOTH engines with byte-identical texts (oracle uncaught Failure, exit
# 125; Lean abort, exit 134); controls (positional and first-member forms, a
# union inside a struct, assignment) agree with the oracle (the anonymous-union
# control was retired 2026-10-26: that class is refused by D12 below); the
# struct-from-struct-variable rejection is unchanged.
# --selftest: a pre-fix answering pair, a Lean-only answering stub, a
# refuse-everything pair, a message-without-abort stub and an altered-text
# stub must all fail.
UNION_INIT_SH="$(dirname "$PURITY_SH")/check_union_init_refusals.sh"
if ! "$UNION_INIT_SH" --selftest; then
    echo "test_unit: union-initializer refusal witnesses FAILED"
    exit 1
fi

# Anonymous-member refusal witnesses (upstream-uncertainty survey cluster A, tray
# 60; [USER 2026-10-20]: anonymous struct/union members are refused in the shared
# Lem and reported upstream — upstream's desugar_struct_declaration splices an
# anonymous member's members flat into the containing aggregate, so sizeof/offsets,
# the aliasing of an anonymous union's members and brace-elided initializers go
# silently wrong; record docs/2026-10-26_anonymous-members-refusal-record.md): a
# struct-declaration with no declarator whose type is a tagless struct/union is
# refused by the SHARED desugarer (cabs_to_ail.lem desugar_struct_declaration) in
# BOTH engines with byte-identical texts naming the member's kind (oracle uncaught
# Failure, exit 125; Lean abort, exit 134); the same shapes with NAMED members
# agree with the oracle; the tagged-no-declarator / typedef'd-tagged / `int;`
# constraint violations are unchanged. --selftest: a pre-fix answering pair, a
# Lean-only answering stub, a refuse-everything pair, a message-without-abort stub
# and an altered-text stub must all fail.
ANON_MEMBERS_SH="$(dirname "$PURITY_SH")/check_anonymous_members_refusal.sh"
if ! "$ANON_MEMBERS_SH" --selftest; then
    echo "test_unit: anonymous-member refusal witnesses FAILED"
    exit 1
fi

# compound-assignment refusal witnesses (upstream-uncertainty survey cluster B, tray 61,
# contract D13, 2026-10-29): 18 compound assignments whose left operand contains a
# side effect (the survey's post-increment, pointer post-increment, call-as-lvalue,
# shifted/or'ed member, call-in-subscript, pre-decrement, post-incremented pointer
# member and comma-in-subscript shapes; a pre-increment, a call two levels deep, a
# comma in a member's subscript, a compound literal lvalue, an assignment in a cast's
# operand, va_arg, a _Generic controlling expression, the ^= and >>= operators) are
# refused by both engines with byte-identical texts pinned whole, location included;
# 11 controls (no side effect inside the lvalue, a side effect in the right operand
# only, a volatile object, a volatile subscript, a sizeof operand) agree with the
# oracle; the bit-field rejection is unchanged. --selftest: the same five plants as
# item G must all fail. Record lean_frontend/docs/2026-10-29_compound-assignment-refusal-record.md.
COMPOUND_ASSIGN_SH="$(dirname "$PURITY_SH")/check_compound_assignment_refusal.sh"
if ! "$COMPOUND_ASSIGN_SH" --selftest; then
    echo "test_unit: compound-assignment refusal witnesses FAILED"
    exit 1
fi

# macro-type-rank witnesses (upstream-tray report 20; cerberus-caesium filing 05; the fork-ahead
# delta of 2026-11-04, corrected 2026-11-14): every integer type the implementation defines as an
# alias EXCEPT wchar_t and wint_t (size_t, ptrdiff_t, the intptr_t/intmax_t families, enums) has
# the conversion rank of the type it aliases (C17 6.3.1.1#1), so the usual arithmetic conversions
# no longer narrow it to 32 bits against the int family; wchar_t and wint_t keep upstream's rank
# comparisons exactly ([USER 2026-11-14]; the model's ranges for them contradict the alias, tray
# 62). The row-1 CORE, 114 of the 126 programs under tests/macro_type_ranks/: 98 pinned to gcc
# 13's line on BOTH engines (the dense per-type matrices, two macro-versus-macro matrices, the
# promotion probes, the direct __cerbty_* families, tray 20's reproducer, the consumer's three
# programs, the true-bug audit's Set A probes, the measured siblings and the cluster K controls;
# pristine c3ff8c53f's pre-fix lines are the negative control), 13 KEPT rows pinned to PRISTINE's
# line on both engines (the reproducer WCHAR_MAX > 0 and its family, the wchar_t rows of
# 2026-11-04, one generated matrix per type; gcc's line beside in kept.txt; the fork's
# 2026-11-04..14 lines in d14.txt are their negative control), 2 declared residuals and 1 gap
# control. --selftest: a pristine-replaying pair, a Lean-only pristine stub, a fixed-line Lean
# stub, an exit-code-forcing oracle wrapper, a tampered expectation, a D14-replaying pair over
# every KEPT row and a KEPT row tampered to gcc's line must all fail, each at its derived count.
# The other twelve (generated) programs run under --full, Tier B row 16 (pre-merge review F5).
# Records lean_frontend/docs/2026-11-04_macro-type-ranks-record.md, 2026-11-14_wchar-rank-record.md.
MACRO_RANKS_SH="$(dirname "$PURITY_SH")/check_macro_type_ranks.sh"
if ! "$MACRO_RANKS_SH" --selftest; then
    echo "test_unit: macro-type-rank witnesses FAILED"
    exit 1
fi

# Program-termination witnesses (fix/stdio-exit-flush, 2026-11-06, contract D15; upstream-tray
# reports 24 and 25): 46 programs under tests/stdio_exit/ in libc mode -- the flush at exit, the
# ordered stream, the atexit handlers, the exit status, the implementation-defined terminations,
# the D2 fopen gap control and five nolibc controls -- each pinned to one line both engines must
# print byte for byte (gcc 13's line, or the fork's declared line with gcc's beside it in gcc.txt),
# pristine's lines the negative control; plants: a pristine-replaying pair, a Lean-only pristine
# stub, a fixed-line Lean stub, an exit-code-forcing oracle wrapper and a tampered expectation must
# all fail, each at its derived count. Record lean_frontend/docs/2026-11-05_stdio-exit-flush-record.md.
STDIO_EXIT_SH="$(dirname "$PURITY_SH")/check_stdio_exit.sh"
if ! "$STDIO_EXIT_SH" --selftest; then
    echo "test_unit: program-termination witnesses FAILED"
    exit 1
fi

# Half-mirror witnesses (fix/half-mirrors-oracle, 2026-11-07, contract D18; upstream-tray reports 10, 11
# and 13): 41 programs under tests/half_mirrors/ -- the tray-11 reproducers and every byte 0..255 through
# snprintf's %c and %s stores (libc mode), the tray-13 reproducer and its size/pointer-shape neighbours
# (UB programs pinned to the fork's memop line), the tray-10 reproducers and the escape controls under
# --nolibc, five gap controls that still crash both engines identically (UCNs, multi-character and raw
# non-ASCII constants: tray 63; the negative wchar_t store: tray 62) -- each pinned to one line both
# engines must print byte for byte (gcc 13's line, or the fork's declared line with gcc's beside it in
# gcc.txt), pristine c3ff8c53f's lines the negative control; plants: a pristine-replaying pair, a
# Lean-only pristine stub, a fixed-line Lean stub, an exit-code-forcing oracle wrapper and a tampered
# expectation must all fail, each at its derived count. Record
# lean_frontend/docs/2026-11-07_half-mirrors-oracle-record.md.
HALF_MIRRORS_SH="$(dirname "$PURITY_SH")/check_half_mirrors.sh"
if ! "$HALF_MIRRORS_SH" --selftest; then
    echo "test_unit: half-mirror witnesses FAILED"
    exit 1
fi

# Address-constant / constant-expression witnesses (fix/address-constants, 2026-11-07; upstream-tray
# reports 09, 28 and 29; the true-bug audit's items 7, 16, 17): the desugarer's constant-expression
# predicates accept the forms C17 6.6#3-#9 list (& through [], ., -> and *; the decay of a static
# array; string literals; ?: and _Generic; address constant +/- an integer constant expression) and
# reject the operators 6.6#3 forbids (the comma; & of a non-static object; value reads); the accepted
# set is upstream's plus those forms and nothing else (the pre-merge review's P1-1 ruling). 244
# programs under tests/address_constants/ (nolibc): 183 pinned to gcc 13's line on BOTH engines, 39
# rejections pinned as both engines' constraint diagnostics where gcc rejects too, 21 declared rows
# with gcc's line beside, 1 gap control (the GNU ?: crash, TODO); pristine c3ff8c53f's lines the
# negative control (113 moved). --selftest: a pristine-replaying pair, a Lean-only pristine stub, a fixed-line
# Lean stub, an exit-code-forcing oracle wrapper and a tampered expectation must all fail, each at
# its derived count. Record lean_frontend/docs/2026-11-07_address-constants-record.md.
ADDRESS_CONSTANTS_SH="$(dirname "$PURITY_SH")/check_address_constants.sh"
if ! "$ADDRESS_CONSTANTS_SH" --selftest; then
    echo "test_unit: address-constant witnesses FAILED"
    exit 1
fi

# No parsed construct is silently discarded (fix/attribute-preservation, 2026-11-20, contract D19; census
# lean_frontend/docs/2026-11-20_discarded-constructs-census.md): (1) every attribute the grammar accepts reaches
# Ail -- the row-1 CORE, 147 of the 419 programs under tests/attribute_carriage/ (the consumer's ten placements, the
# cerb:: rows, one program per placement class, the redeclaration and argument-token rows, every interpreted
# attribute on every newly delivered path, and cerb::with_address REFUSED by the parser at every placement class
# and argument shape with one text; the whole matrix is
# Tier B row 17, `--full`): both engines print the same pinned `attribute:` lines, the pinned stop, the whole
# refusal text; (2) the wider category, 56 programs under tests/discarded_constructs/: the for-init alignment, the
# _Noreturn return operand and __builtin_expect FIXED, the type-name alignment a constraint violation, the
# compound-literal alignment, the _Atomic and the array-parameter forms and `#pragma pack` REFUSED with whole
# texts, the forced header's line count pinned, the old-style
# lists stopped, each with its controls. Negative control: pristine's answers (pristine.txt); --selftest: a
# pristine-replaying pair must fail exactly the moved rows, an engine that drops the carried table, argument lists
# cut after their first token, a fixed-line Lean stub, a truncated refusal text and a parser that accepts a refused
# program must fail; a plant with no row
# to touch is reported SKIPPED and a required plant that is skipped fails. Record
# lean_frontend/docs/2026-11-20_attribute-preservation-record.md.
ATTRIBUTE_CARRIAGE_SH="$(dirname "$PURITY_SH")/check_attribute_carriage.sh"
if ! "$ATTRIBUTE_CARRIAGE_SH" --selftest; then
    echo "test_unit: attribute-carriage witnesses FAILED"
    exit 1
fi
DISCARDED_CONSTRUCTS_SH="$(dirname "$PURITY_SH")/check_discarded_constructs.sh"
if ! "$DISCARDED_CONSTRUCTS_SH" --selftest; then
    echo "test_unit: discarded-construct witnesses FAILED"
    exit 1
fi
# Contract D21 (2026-12-12; upstream-tray report 104): the qualifiers of an array lvalue reach the pointer it
# converts to. 54 programs on both engines through the same engine as the two lanes above: 27 constraint
# violations gcc rejects (26 of them accepted before), 22 valid controls that must not move, five _Generic
# programs whose answer is corrected; pristine upstream's lines the negative control. Record
# lean_frontend/docs/2026-12-12_const-array-decay-record.md.
CONST_ARRAY_DECAY_SH="$(dirname "$PURITY_SH")/check_const_array_decay.sh"
if ! "$CONST_ARRAY_DECAY_SH" --selftest; then
    echo "test_unit: const-array-decay witnesses FAILED"
    exit 1
fi

# The implementation-profile witness lane (arc/impl-profile, 2026-11-22, contract D20): the profile is a property of
# the RUN, selected on each engine by `--impl-profile=default|hafnium` and read by the desugarer's constant
# evaluation, typing, elaboration, Core's signedness tests, the ranges and store/load (not by the preprocessor). The
# ONLY validation of the hafnium profile (plain char unsigned): 28 programs under both profiles, both engines
# exhaustive; 26 equal to gcc's verdict under -funsigned-char / -fsigned-char; a bit-field refusal row; a preprocessor
# row with gcc's line as the declared difference; every Cabs export identical under the two profiles; the selector's
# refusals (the VIP driver's included); pristine upstream's recorded answers under HafniumImpl the negative control;
# the libc sources' Core identical under both profiles. NEEDS gcc on the path (fails without it). --selftest: plants
# on the recorded observations and one that runs both engines with the selector omitted.
# Record lean_frontend/docs/2026-11-22_impl-profile-record.md.
IMPL_PROFILE_SH="$(dirname "$PURITY_SH")/check_impl_profile.sh"
if ! "$IMPL_PROFILE_SH" --selftest; then
    echo "test_unit: implementation-profile witnesses FAILED"
    exit 1
fi

# The formatter's declared refusals and fixes (fix/printf-refusals, 2026-11-07, contract D16; upstream-tray
# reports 26, 16, 68, 69, 70): the row-1 CORE, 32 of the 161 programs under tests/printf_refusals/ in libc mode (4 nolibc
# controls; the whole matrix is Tier B row 15, `--full`) -- in the matrix:
# every floating conversion other than %f/%lf, the L modifier, %n, %ls, %lc, an unspecified `*` argument and a %%
# specification with a `*` width REFUSED with one attributed text per class, pinned whole on both engines (18 rows); the `*` field width and
# precision in every form, %jd/%zd/%td with the macro types, snprintf's would-be length, the 0 flag after the
# sign/base and the # decimal point, with every integer/character/string/%f conversion as controls, pinned to
# gcc 13's line on both engines (101 rows; 3 declared fork-pinned); the UB verdicts (the strict tray-27
# readings kept, a snprintf format's UB passed through, the malformed formats) pinned with the location
# projected (38 rows); the Lean NaN refusal as the gap control; pristine c3ff8c53f's lines the negative
# control (75 moved). --selftest: six plants (a pristine-replaying pair, a Lean-only pristine stub, a
# fixed-line Lean stub, an exit-code-forcing oracle wrapper, a tampered expectation, an other-text Lean stub)
# must all fail at their derived counts. Record lean_frontend/docs/2026-11-07_printf-refusals-record.md.
PRINTF_REFUSALS_SH="$(dirname "$PURITY_SH")/check_printf_refusals.sh"
if ! "$PRINTF_REFUSALS_SH" --selftest; then
    echo "test_unit: printf refusal/fix witnesses FAILED"
    exit 1
fi

# libc dump float-literal inventory (named deviation N3, VALIDATION.md §2b;
# bug hunt BUG-5, [USER 2026-09-30] option (3)): the pinned libc.core's float
# literals (printed with %.12g by the oracle's Core printer) must equal the
# reviewed register scripts/libc_float_literals.txt, both directions; a
# 12-significant-digit literal may not be registered EXACT-BY-SOURCE.
# --selftest: eight plants.
LIBC_FLOAT_PY="$(dirname "$PURITY_SH")/check_libc_float_literals.py"
if ! python3 "$LIBC_FLOAT_PY" --selftest || ! python3 "$LIBC_FLOAT_PY"; then
    echo "test_unit: libc dump float-literal inventory FAILED"
    exit 1
fi

# The translation's ambient zero arms must reject dead code at the boundary.
if ! bash "$PROJECT_ROOT/scripts/test_translation_fuel.sh"; then
    echo "test_unit: translation-fuel witnesses FAILED"
    exit 1
fi
