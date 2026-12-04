# Record: the build on macOS and without GNU tools; shellcheck (2026-12-03)

Branch `feature/portable-build`. A customer (refinedc-lean, which builds this
repository as a Lake dependency) asked for the build to work on macOS and not
to depend on GNU tools; the user asked for an audit and fix, with shellcheck
as a lint and its other findings fixed too [USER 2026-12-03].

## 1. What "the build" is here

The scope was set from the customer's own account of what it runs
(refinedc-lean, its rehearsal record of 2026-12-03 on macOS 27.2.1, Apple
Silicon, `/bin/bash` 3.2.57, BSD `sed`, Apple clang as `cc`, a
case-insensitive file system):

```
make prelude-src
make lean-prelude-src
dune build --root . backend/driver/main.exe cerberus-lib.install
dune install --root . --prefix <root>/_build/local-install cerberus-lib
dune build --root . cerberus.install
```

then Lake over `lean_frontend/`, and `native/md5.c`. To that this record adds
the people-facing tools: `scripts/bootstrap.sh` (`switch`, `build`, `all`),
`scripts/preflight.sh --tier build`, `scripts/run_c.sh`, and what they call
(`scripts/capped`, `scripts/libc_prep.sh`, `scripts/check_external_pin.sh`,
the three `tools/check_*.sh`).

**Not in scope: the test ladder.** `scripts/LADDER.md` needs Linux cgroup v2,
`setarch` and GNU `time`, and its lanes use bash 4. The customer confirmed it
does not need the ladder on macOS. The ladder remains x86-64 Linux only.

## 2. What was found and changed

Reported by the customer on a real Mac:

| Finding | Change |
|---|---|
| `make lean-prelude-src` failed: `tools/check_handwritten_sync.sh` (`#!/bin/bash`) uses `mapfile`, a bash-4 builtin. The only failure of the five commands; with that line replaced locally, all five succeeded and translation worked. | A `while read` loop. |
| The same line's `sed -e 's/\r$//'`: BSD `sed` reads `\r` as the letter r (no effect observed there). | `$'s/\r$//'`. |
| A fresh fetch is reported as modified: four pairs of tracked files differ only in case (`tests/printf_refusals/{A,E,F,G}_double.c` beside `{a,e,f,g}_double.c`). | The upper-case four are renamed `upper_{a,e,f,g}_double.c`, with their rows in `expected.txt`, `gcc.txt` and `pristine.txt`. |

Found by the audit here (reading the build path for GNU-only tools and options
and for bash-4 constructs; none of these was hit on the customer's Mac):

| Finding | Change |
|---|---|
| `sha256sum` in `tools/check_lem_sync.sh` (run by dune on every build), `tools/check_driver_fresh.sh`, `scripts/libc_prep.sh`. Present on macOS 27 (`/sbin/sha256sum`), absent on older macOS and the BSDs. | `sha256sum`, else `shasum -a 256`; the two print the same format, so a stamp recorded with one verifies with the other (checked here). |
| `Makefile`: `sed -i'' -e …` (BSD `sed` takes `-e` as the backup suffix and leaves a `*-e` file); `lake env printenv`. | `$(SEDI)`, which the Makefile already defines per flavour; `lake env sh -c 'printf …'`. |
| `mktemp` templates with a suffix after the X's (three in `libc_prep.sh`, one in `lean_probe.sh`): BSD `mktemp` expands only a trailing run. | The X's end the template. |
| `scripts/run_c.sh` needs `timeout`, which macOS lacks. | A python3 fallback with the same contract (the command's status, or 124). |
| Empty arrays expanded under `set -u` (`run_c.sh`, `libc_prep.sh`): an error before bash 4.4. | `${a[@]+"${a[@]}"}`. |
| `scripts/preflight.sh` and `bootstrap.sh all` assumed the ladder. | `--tier build`; off Linux `all` does `switch`, `build` and the build-tier preflight. |

Unchanged on purpose: `scripts/capped` has no way to cap memory without
cgroups or systemd; on macOS it runs the command uncapped and says so on every
use, as its header documents.

**A speedbump against recurrence**, `scripts/check_portable_build.sh`, in
ladder row 1 with 21 plants: no bash-4 construct outside comments in the 13
build-path scripts, and no two tracked names equal up to case. It reads text;
it cannot show that the build works on a Mac.

## 3. shellcheck (0.11.0)

- **Build-path scripts:** clean at every severity.
- **The fork's other shell scripts** (95 files that upstream does not have):
  3 errors and 40 warnings before, none after (see `scripts/common.sh`
  below). None was a
  defect in what a gate checks: unquoted or oddly spelled expansions, dead
  variables (`GAP_FS`, `harness_rc`, two unused locals), assignments read by
  a sourcing script, redirections without a command. Each was fixed, or
  annotated at the line with the reason.
- **`scripts/common.sh` needs no change.** Linted by itself it shows 5
  warnings (`RED`, `GREEN`, `YELLOW`, `NC`, `CAPPED_TEST` "unused"). It is a
  library: 48 files under `scripts/`, `tools/` and `tests/` source it and read
  those variables. Linted through
  its callers, which is how a sourced file is meant to be checked and what
  `.shellcheckrc` sets up, it has no finding. The user asked for a
  principled fix over a suppression [USER 2026-12-03]; this is it, and no
  directive or re-pin is involved. The lint command, from the repository
  root, over the fork's own scripts (0 errors, 0 warnings):

  ```bash
  for f in $(git ls-files 'scripts/*.sh' 'tools/*.sh' scripts/capped 'tests/**/*.sh'); do
      git cat-file -e "upstream/master:$f" 2>/dev/null || echo "$f"
  done | grep -v '^scripts/common.sh$' | xargs shellcheck -S warning
  ```
- **Left as they are:**
  - About 90 notes (style level) in ladder scripts, mostly "use a parameter
    expansion instead of sed" (SC2001), "A && B || C" (SC2015), `$` inside
    `$(( ))` (SC2004), single-quoted text that looks like an expansion
    (SC2016). Rewriting them risks changing what a gate does for no
    functional gain.
  - 174 findings in upstream's own scripts: the fork does not diverge from
    upstream without need.
- `.shellcheckrc` makes shellcheck follow `source` statements from the
  script's own directory.

## 3b. The pre-merge review

An independent review of the first commit [AGENT reviewer, 2026-12-03] found
one blocking defect and seven lesser points; all are dispositioned in the
second commit's message.

- **Blocking, and the author's oversight:** `Makefile` and the three
  `tools/check_*.sh` are content-pinned in `scripts/fork_drift_manifest.txt`
  and were changed without a re-pin, so ladder row 1 failed on the first
  commit (a full run was in progress and was stopped as void). They are
  re-pinned with a dated NOTE, single-row edits; the gate and its 31 plants
  pass. The author had checked that `scripts/common.sh` was pinned and not
  whether the files it was editing were.
- A manifest whose last line had no newline lost that entry in the new read
  loop (fail-closed, with a misleading message): fixed.
- The README claimed GNU make 3.81; upstream's Makefile uses grouped targets
  (GNU make 4.3). The README now says what is and is not verified.
- `check_portable_build.sh`: more constructs matched, a file beside a
  directory of the same name up to case, no vacuous pass, its limits stated.

A second independent review, of the second commit alone [AGENT reviewer,
2026-12-04], found nothing blocking. It verified the manifest re-pin (exactly
four rows, each hash and mode, no other pinned file on the branch missed) and
ran the old and new manifest readers side by side on eleven inputs with
identical results. Its points, dispositioned in the third commit: the README
stated the customer's make version as fact (it was not recorded); the
manifest NOTE credited the first review with a hunk added after it and left
three details out; the new plants each tested two constructs at once, and
one pattern had none and could match ordinary text. The check now has one
construct per plant and a negative control (21 plants). The lint command
above covers 96 files since this branch adds one.

## 4. Evidence, and its limits

- **On a real Mac** (the customer's rehearsal, their record, not run by this
  branch): the five commands succeed with the `mapfile` line replaced, and
  nothing else in the build tripped. This branch has NOT been run on a Mac.
- **Here, with a restricted tool set** (a `PATH` holding BusyBox's `sed`,
  `awk`, `grep`, `find`, `sort`, `xargs`, `mktemp`, `cmp`, `diff`, `cp`, `tar`
  and the like, `shasum`, the compilers, git, opam, make, bash, python3, and
  no `sha256sum`, `timeout`, `setarch`, `realpath`, `readlink`, `stat`, `seq`,
  `printenv`): `scripts/bootstrap.sh build` exits 0; the build-tier preflight
  reports READY; `run_c.sh` agrees on a plain and a libc program and reports
  a non-terminating one as timed out (exit 124 from both engines) through the
  python fallback; stamps recorded there verify with the ordinary tools.
- **What that does not show.** BusyBox is not BSD, and the shell was bash 5.3:
  no bash 3.2 was available. The bash-3.2 and BSD-specific changes rest on
  the audit and on `check_portable_build.sh`'s patterns, not on execution.
  The acceptance test is the customer's five commands, `scripts/bootstrap.sh
  all` and `scripts/run_c.sh` on a Mac at this branch.
- The full ladder on Linux, the pre-merge review and the landing are recorded
  in the landing note, not here.

## 5. For consumers

- The four renamed test files are not read by any consumer.
- No opam file changes; the Lem revision in the Lake manifests is unchanged.
- `tools/check_handwritten_sync.sh` reads the same entry list as before on
  bash 4 and later (checked by the reviewer for the real manifest, CRLF,
  trailing whitespace, comments, blank lines and, after the fix above, a
  last line without a newline).
- GNU make: the customer's macOS build passed with the system `make`; its
  version was not recorded, and the grouped-target rules of upstream's
  Makefile under a GNU make older than 4.3 are not verified here.
- On macOS `scripts/run_c.sh` shows `scripts/capped`'s "running UNCAPPED"
  warning in each engine's stderr block; the verdict compares stdout and
  exit status only.

[AGENT 2026-12-03] wrote this record.
