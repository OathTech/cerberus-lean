# Landing record: the build on macOS and without GNU tools (2026-12-04)

Mainline `mdd/cerberus-lean` moved by fast-forward from `f3e4b9f9c` to
`9ef66b82e` on 2026-12-04. Three commits from `feature/portable-build`. The
user authorized the landing of that branch head in advance, on condition that
its full battery came up green [USER 2026-12-04]; it did.

What changed and why is in
[2026-12-03_portable-build-record.md](2026-12-03_portable-build-record.md).
This note is the landing evidence and what is still owed.

## 1. What landed

| Commit | Content |
|---|---|
| `4bcd42ac6` | The build path for macOS and non-GNU systems (the customer's `mapfile` failure and four case-colliding test files; the audit's `shasum` fallback, Makefile `sed`, `mktemp` templates, `run_c.sh` time limit and array guards, `--tier build`); `scripts/check_portable_build.sh` in row 1; shellcheck findings in the fork's scripts; `.shellcheckrc`. |
| `917f738e3` | Dispositions of the first pre-merge review, including the four content-pinned files re-pinned in `scripts/fork_drift_manifest.txt`. |
| `9ef66b82e` | Dispositions of the second review (plants, the manifest NOTE's wording, the README's statement about make). |

## 2. Evidence

- **The battery.** `python3 scripts/release.py --mode full` on `9ef66b82e`:
  48 of 48 selected commands passed, complete Tier A + Tier B selection,
  source unchanged, from generated trees re-derived at that commit through
  `scripts/bootstrap.sh build` (no error in the build log; preflight READY
  before dispatch). Environment: `CERB_MEM_MAX=32G`, `CERB_UPSTREAM_TREE`; no
  override variable. Run in a worktree on x86-64 Linux, 2026-12-04.
- **Earlier runs on the branch.** On `4bcd42ac6` the run was stopped as void:
  row 1 failed because the four pinned files had not been re-pinned (found by
  the first review while the run was in progress). On `917f738e3`: 48/48.
- **Reviews.** Two independent pre-merge reviews [AGENT reviewers]: of
  `4bcd42ac6` (one blocking finding, the missing re-pin, and seven lesser
  points) and of `917f738e3` (nothing blocking; three should-fix points). The
  second verified the re-pin row by row and ran the old and new manifest
  readers side by side on eleven inputs. Dispositions are in the messages of
  `917f738e3` and `9ef66b82e`. `9ef66b82e` itself was not separately reviewed.
- **Failure controls.** `check_portable_build.sh`: 21 plants, one construct
  each, with a negative control. The fork-drift gate's 31 plants pass with the
  re-pinned manifest. The restricted-tools build and the `run_c.sh` checks of
  the record's §4.
- **Primary checkout after the fast-forward** ([USER 2026-10-16] rule):
  `make clean-prelude-src`, `scripts/bootstrap.sh build` (exit 0, no error
  line), preflight READY, `scripts/test_unit.sh` exit 0 with 21 of 21
  executables, at `9ef66b82e`.
- **Not run:** kernel replay (no proof changed), Tier C.

## 3. What is still owed

- **The acceptance test on a Mac.** Nothing on this branch has run on macOS or
  under bash 3.2. The evidence for macOS is the customer's rehearsal of
  2026-12-03 at an older commit with the `mapfile` line patched by hand, plus
  the audit and the restricted-tools build here. The customer's five build
  commands at this commit on a Mac are the test; the user decided the landing
  need not wait for it [USER 2026-12-03]. A failure there is a defect of this
  landing, to be fixed forward.
- **GNU make older than 4.3.** Upstream's Makefile uses grouped targets; the
  customer's make version was not recorded.
- **The customer's repin.** refinedc-lean pins `9e6cf1b5`; it was told this
  commit's hash. No opam file and no Lem revision changed.

## 4. A lesson recorded

The first commit edited `Makefile` and three `tools/` scripts without checking
whether they were content-pinned, although the author had checked that for
`scripts/common.sh`. Before editing a file under `tools/`, `scripts/common.sh`
or the `Makefile`, look for it in `scripts/fork_drift_manifest.txt`; a change
to a pinned file needs its row re-pinned with a dated NOTE, and the fork-drift
gate run, before the ladder is started.

## 5. Addendum, 2026-12-09: the acceptance test on a Mac passed

Reported by the customer (the refinedc-lean release session) from its record
`docs/dev/history/REHEARSAL-2026-12-09-MACOS.md` on that repository's branch
`rehearsal/2026-12-09-macos`: a run on 2026-12-09 on the user's MacBook, with
refinedc-lean pinning this repository at `3d07098b8`. Not run or observed by
this repository's agent; the facts below are the customer's.

- **Machine:** macOS 27.2.1, arm64, APFS case-insensitive, `/bin/bash`
  3.2.57, BSD `sed`, Apple clang as `cc`, GNU Make 3.81 as `make`, opam 2.6.1
  with an OCaml 5.4.0 switch and Lem at `2220010b`.
- **The five build commands** (`make prelude-src`, `make lean-prelude-src`,
  the two `dune build` and the `dune install`) all passed, with no change to
  any fetched file, four times from nothing in four separate fetches.
- **A fresh fetch is clean:** `git status` in the fetched package is empty
  and no `lake` command reports local changes.
- **GNU Make 3.81** ran `make prelude-src`, whose two rules are written as
  grouped targets, each of the four times, and the translator built from the
  result printed the customer's committed modules unchanged. How 3.81 reads
  a grouped rule was not examined.

This settles the first item of §3 for the customer's build path. Still not
run on a Mac: `scripts/bootstrap.sh`, `scripts/preflight.sh --tier build`,
`scripts/run_c.sh`, `make lean-native-obj` and the Lake build of this
repository's own driver; the customer does not use them.

An observation the customer passed on for lem-lean, not acted on here: a
`lake exe` of a dependent's executable without `-q` replays about 37
`depends on axioms` lines from `#print axioms` commands in
`LemLibTheorems.lean`.

[AGENT 2026-12-04] wrote this record; [AGENT 2026-12-09] the addendum.
