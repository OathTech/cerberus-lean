#!/usr/bin/env python3
"""Matched-mode inner_arg_temps instrument, modelled on test_pnvi.sh.

The shared observation codec owns framing, exits and full verdict tokens.
AGREE is exhaustive; AGREE-FIRST is a single trace, outside CONTRACT §1.
BOTH_FAIL (one Error per engine, equal under failure-class, or two crashes)
LOC_ONLY / LOC_ONLY-FIRST (declared transport limitation N4, VALIDATION.md 2b, 2026-10-30): the two
complete observation sequences are identical once every UB `loc` field is removed, every Lean
location is `<unknown location>` and no oracle one is — the Lean engine runs libc from the pinned
Core text dump, which carries no location annotations; the baseline row carries the class and a
dated disposition, fail-closed like every other class (any other difference is DIFF).
and RESOURCE (oracle bound exceeded) are never agreement. Within a mode,
complete ordered engine sequences must match. The baseline pins distinct
complete tokens and failure/resource classes, not execution multiplicities.
Missing/extra/changed rows fail closed. DIFF and INVALID cannot be recorded.
A resource row pins its direction and that a bound was hit, not WHICH bound: the
memory cap (KILL) and the wall clock (TIMEOUT) are one baseline spelling
(`baseline_side` / `baseline_class`), because which is hit first depends on box
load; FUEL stays its own kind. The row line and results.json keep the kind.

The three main witnesses, two four-slot list witnesses and every
tests/libc_exec row run all four engine/mode combinations. The
oracle cross-mode sanity check compares SETS
of distinct complete observations, ignoring only order and multiplicity.
It is separate from the exact per-mode engine trust surface. Counts are
reported, never pinned. Fuzzing applies the same oracle cross-mode rule.

The mode probes inspect actual Core conventions, independently of verdicts
(which ought to agree across modes). The dump/mode plants test both directions.
Ordinary corpora are exhaustive/nolibc; libc mirrors test_libc_exec.sh:
single-trace top-level inputs and exhaustive/exhaustive inputs. Timeouts:
30 seconds ordinary, 300 libc; every gate subprocess is capped at 4G by default.
--measure-lists runs the two unmodified inputs separately (16G, 180 seconds).
"""
from __future__ import annotations

import argparse
from collections import Counter
from dataclasses import dataclass, replace
import json
import os
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import time

# Reuse the PNVI instrument's capture decoder, not its mode-specific refusal
# table or row classifier. Unexpected REFUSAL/CLI_REFUSAL are failures here.
from pnvi_lane import classify_side, is_single_error, side_hash


def same_failure(normal, inner):
    """Cross-mode equality of two FAILED side outcomes. Resource outcomes compare by
    CLASS only: whether the bound hit first is the memory cap (KILL) or the wall-clock
    limit (TIMEOUT) depends on box load, so the kind is informational (it stays in the
    per-row evidence). An Error pair compares by its failure-class token (only Symbol's
    numeric id may differ); everything else must be identical."""
    if normal[0] == 'RESOURCE' and inner[0] == 'RESOURCE':
        return True
    if is_single_error(normal) and is_single_error(inner):
        return normal[2] == inner[2]
    return normal == inner

ROOT = Path(__file__).resolve().parent.parent
SW = '--switches=inner_arg_temps'
RT = '--runtime=_build/install/default'
BASELINE = ROOT / 'tests/inner_arg_temps/baseline.json'
LIST_SOURCES = (Path('lean_frontend/corpus/p07_list_sum.c'),
                Path('lean_frontend/corpus/p08_list_reverse.c'))


class Failure(RuntimeError):
    pass


def require(ok, message):
    if not ok:
        raise Failure(message)


@dataclass(frozen=True)
class Row:
    name: str
    source: Path
    mode: str = 'exhaustive'
    libc: bool = False
    args: tuple[str, ...] = ()
    expected: int | None = None
    four_slot_arena: bool = False


def check_list_fixtures():
    # Focused runs and standalone measurements do not necessarily run A1.
    check = subprocess.run([ROOT / 'scripts/check_fixture_freeze.sh'], cwd=ROOT)
    require(check.returncode == 0, 'list witnesses require the frozen corpus')


def four_slot_source(raw: bytes) -> bytes:
    """Both frozen samples link slots 0, 1 and 2. Change only the static capacity."""
    definition = b'#define ARENA 1048576'
    # Both files have just this one preprocessor directive. Reject extra
    # directives rather than trying to parse C comments or macro expansion.
    require([line for line in raw.split(b'\n') if b'#' in line] == [definition],
            'expected exactly one #define ARENA 1048576 in the frozen list fixture')
    return raw.replace(definition, b'#define ARENA 4')


def population():
    rows = []
    for label, folder, pattern in [('minimal', 'tests/minimal', '*.c'),
                                   ('fixtures', 'tests/fixtures', '*/source.c'),
                                   ('corpus', 'lean_frontend/corpus', '*.c'),
                                   ('libc', 'tests/libc_exec', '*.c'),
                                   ('libc/exhaustive', 'tests/libc_exec/exhaustive', '*.c')]:
        paths = sorted((ROOT / folder).glob(pattern))
        require(paths, f'empty corpus: {folder}/{pattern}')
        for p in paths:
            source = p.relative_to(ROOT)
            if source in LIST_SOURCES:
                # Keep the original fixtures for A1, B4 and --measure-lists.
                continue
            name = p.parent.name if label == 'fixtures' else p.stem
            rows.append(Row(f'{label}/{name}', source,
                            'first' if label == 'libc' else 'exhaustive', label.startswith('libc')))
    for source in LIST_SOURCES:
        rows.append(Row(f'witness/{source.stem}-arena4', source, expected=0, four_slot_arena=True))
    for stem, args, value in [('main-args', ('--args', 'ab cd'), 0),
                              ('recursive-main', (), 7),
                              ('recursive-main-args', ('--args', 'ab cd'), 42)]:
        rows.append(Row('witness/' + stem, Path(f'tests/inner_arg_temps/{stem}.c'), args=args, expected=value))
    for stem in ['0343-subzero-floating-to-_Bool', '0344-ptr-to-_Bool-param']:
        rows.append(Row('upstream/' + stem, Path(f'tests/ci/{stem}.c'), 'first', True))
    require(len({r.name for r in rows}) == len(rows), 'duplicate population row')
    return rows


LOC_RE = re.compile(r', loc: "([^"]*)"\}$')
LOC_ONLY_DISPOSITION = ('LOC_ONLY: declared transport limitation N4 (VALIDATION.md 2b; [AGENT 2026-10-30], orchestrator ruling on '
                        'the merge-base bump stage 1 finding, operator may overrule): a UB raised inside C-library code reports '
                        '<unknown location> on the Lean engine (the pinned libc Core text dump carries no location annotations) '
                        'where the oracle reports the C location; identical otherwise. Remover: the queued transport slice.')


def loc_only(oracle_tokens, lean_tokens):
    """Condition of the LOC_ONLY class: same length; every pair of token lines is identical once the
    `loc` field is removed; every Lean `loc` is `<unknown location>` and no oracle `loc` is; at least
    one pair differs. Anything else is NOT location-only (the caller then fails the row as DIFF)."""
    if len(oracle_tokens) != len(lean_tokens) or tuple(oracle_tokens) == tuple(lean_tokens):
        return False
    for o, l in zip(oracle_tokens, lean_tokens):
        mo, ml = LOC_RE.search(o), LOC_RE.search(l)
        if o == l:
            continue
        if mo is None or ml is None:
            return False
        if LOC_RE.sub('}', o) != LOC_RE.sub('}', l):
            return False
        if ml.group(1) != '<unknown location>' or mo.group(1) == '<unknown location>':
            return False
    return True


def classify(mode, oracle, lean, report_only=False):
    """The row class. In the GATE (row 15) an INVALID capture on either side and a Lean
    resource outcome where the oracle completed FAIL the row. In report-only mode (the
    Tier C csmith-corpus sweep, quotation hygiene Q5; no baseline) they are REPORTED by
    class instead -- `INVALID oracle` (the oracle's capture is not a batch observation:
    the corpus lane's oracle-side CERB_SKIP shape) and `RESOURCE lean:<kind>` (Lean past
    the bound where the oracle completed: a resource difference, VALIDATION class (b)) --
    never agreement, never a baseline; a Lean INVALID capture still fails (a protocol
    problem on the port is a defect regardless of the oracle)."""
    require(lean[0] != 'INVALID', f'INVALID: oracle={oracle}; lean={lean}')
    if oracle[0] == 'INVALID':
        require(report_only, f'INVALID: oracle={oracle}; lean={lean}')
        return 'INVALID oracle'
    if oracle[0] == 'RESOURCE':
        return 'RESOURCE oracle:' + oracle[1]
    if lean[0] == 'RESOURCE':
        require(report_only, f'Lean {lean[1]} where oracle completed: {oracle[0]}')
        return 'RESOURCE lean:' + lean[1]
    if is_single_error(oracle) and is_single_error(lean) and oracle[2] == lean[2]:
        return 'BOTH_FAIL'
    if oracle[0] == lean[0] == 'CRASH':
        return 'BOTH_FAIL'
    if oracle[0] == lean[0] == 'OBS' and loc_only(oracle[1], lean[1]):
        return 'LOC_ONLY-FIRST' if mode == 'first' else 'LOC_ONLY'
    require(oracle[0] == lean[0] == 'OBS' and oracle[1] == lean[1],
            f'DIFF: oracle={oracle}; lean={lean}')
    return 'AGREE-FIRST' if mode == 'first' else 'AGREE'


def same_sequence(name, oracle, lean):
    # order and multiplicity kept; a LOC_ONLY pair (identical but for the Lean `<unknown location>`
    # inside libc, N4) is the one admitted difference
    require(oracle[0] == lean[0] == 'OBS' and (oracle[1] == lean[1] or loc_only(oracle[1], lean[1])),
            f'{name}: matched-mode complete-sequence disagreement: {oracle} / {lean}')


def same_observation_set(name, normal, inner):
    require(normal[0] == inner[0] == 'OBS' and set(normal[1]) == set(inner[1]),
            f'{name}: oracle cross-mode observation-set disagreement or incomplete observation: {normal} / {inner}')


def cross_mode(name, normal, inner):
    """The oracle's cross-mode rule: two complete observation sequences compare as SETS
    (`same_observation_set`); two FAILED outcomes compare by `same_failure` (resource by
    class, Error by failure-class token, crash by message) and are reported SAME_FAILURE,
    never agreement; one side complete and the other failed is a disagreement. (Quotation
    hygiene Q5, 2026-10-26: the csmith corpus holds rows the oracle fails identically in
    both modes before execution; the set rule alone called those disagreements.)"""
    if normal[0] == inner[0] == 'OBS':
        same_observation_set(name, normal, inner)
        return 'SAME_SET'
    require(normal[0] != 'OBS' and inner[0] != 'OBS' and same_failure(normal, inner),
            f'{name}: oracle cross-mode disagreement (complete in one mode, failed in the other, or different failures): {normal} / {inner}')
    return 'SAME_FAILURE'


LOAD_KINDS = ('KILL', 'TIMEOUT')   # which bound a slow run hits first depends on box load
BOUND = 'KILL|TIMEOUT'             # the one baseline spelling of both


def baseline_side(side):
    """A side as the baseline pins it. A resource outcome at the memory cap (KILL) and one
    at the wall clock (TIMEOUT) are the SAME pinned outcome (`same_failure`: the kind is
    load-dependent and informational; it stays in the row line and the capture files).
    FUEL is deterministic and stays its own kind. [AGENT 2026-11-10: the 2026-11-09 Tier A
    flake, a baseline KILL row read TIMEOUT under three concurrent heavy jobs.]"""
    return ('RESOURCE', BOUND) if side[0] == 'RESOURCE' and side[1] in LOAD_KINDS else side


def baseline_class(cls):
    """A row class as the baseline pins it: the direction (`RESOURCE oracle` / `RESOURCE
    lean`) kept, a load-dependent kind replaced by the one spelling."""
    head, sep, kind = cls.partition(':')
    return f'{head}:{BOUND}' if head.startswith('RESOURCE ') and sep and kind in LOAD_KINDS else cls


def status_hash(side):
    # the complete side (order and multiplicity kept), resource kind projected as above
    return side_hash(baseline_side(side))


def baseline_hash(side):
    # Pin behaviours across revisions, not internal path enumeration. This
    # projection is NEVER used for the within-mode engine comparison.
    return side_hash(('OBS', tuple(sorted(set(side[1]))), ())) if side[0] == 'OBS' else status_hash(side)


def baseline_row(result):
    """The baseline projection of one row result (recording and checking both go through
    it; results.json keeps the unprojected classes as evidence)."""
    row = dict(result, **{'class': baseline_class(result['class'])})
    if 'normal_status' in row:
        row['normal_status'] = dict(row['normal_status'], **{'class': baseline_class(row['normal_status']['class'])})
    return row


def normal_status_record(mode, oracle, lean, report_only=False):
    """The Normal controls of a failed row, as `Runner.row` records them (the selftest's
    resource-kind plants call this same function)."""
    return {'class': classify(mode, oracle, lean, report_only),
            'oracle': status_hash(oracle), 'lean': status_hash(lean)}


def row_result(name, cls, mode, oracle, lean, normal_status=None, cross_kind=None):
    """The result of one row, as `Runner.row` returns it (shared with the selftest)."""
    return {'class': cls, 'mode': mode, 'oracle': baseline_hash(oracle), 'lean': baseline_hash(lean),
            **({'disposition': LOC_ONLY_DISPOSITION} if cls.startswith('LOC_ONLY') else {}),
            **({'normal_status': normal_status} if normal_status is not None else {}),
            **({'cross_mode': cross_kind} if cross_kind else {}),
            **({'normal_baseline': 'tests/libc_exec/baseline.txt:38 (039-strerror-assert MATCH)'}
               if name == 'libc/039-strerror-assert' else {})}


def baseline_text(actual):
    """The baseline file `--record-baseline` writes (projected rows, one per line)."""
    return '{\n' + ',\n'.join(
        '  ' + json.dumps(k) + ': ' + json.dumps(v, sort_keys=True)
        for k, v in sorted((k, baseline_row(v)) for k, v in actual.items())) + '\n}\n'


KIND_PINNED = 'the baseline pins a load-dependent resource kind'


def check_baseline(actual, path, selection=None):
    baseline = json.loads(path.read_text())
    require(isinstance(baseline, dict) and baseline, 'empty or malformed baseline')
    actual = {k: baseline_row(v) for k, v in actual.items()}
    for name, value in baseline.items():
        for cls in [value.get('class', ''), value.get('normal_status', {}).get('class', '')]:
            require(baseline_class(cls) == cls,
                    f'{name}: {KIND_PINNED} ({cls}); re-record it')
    expected = {k: v for k, v in baseline.items() if selection is None or selection.search(k)}
    require(actual and expected, 'empty selection or baseline')
    require(actual.keys() == expected.keys(),
            f'baseline row set differs: missing={sorted(expected.keys()-actual.keys())}; new={sorted(actual.keys()-expected.keys())}')
    for name, value in actual.items():
        require(value == expected[name], f'{name}: baseline changed: {expected[name]} -> {value}')
    print(f'BASELINE OK (inner_arg_temps: {len(actual)} rows; classes and both distinct-observation/status hashes exact)', flush=True)


class Runner:
    default_mem_max = '4G'

    def __init__(self, oracle, lean, out, report_only=False):
        self.oracle, self.lean, self.out = str(oracle), str(lean), Path(out)
        self.report_only = report_only   # the Tier C csmith-corpus sweep only; see classify
        self.out.mkdir(parents=True, exist_ok=True)
        self.env = dict(os.environ, CERB_MEM_MAX=os.environ.get('CERB_TEST_MEM_MAX') or self.default_mem_max,
                        LEAN_ABORT_ON_PANIC='1', NO_COLOR='1', TERM='dumb')
        self.metadata = None

    def capture(self, label, command, seconds=30, cwd=ROOT):
        prefix = self.out / label.replace('/', '__')
        require(not prefix.with_suffix(prefix.suffix + '.status').exists(), f'reused capture: {prefix}')
        cmd = [str(ROOT / 'scripts/capped'), 'timeout', f'{seconds}s', *map(str, command)]
        Path(str(prefix) + '.command').write_text(shlex.join(cmd) + '\n')
        Path(str(prefix) + '.capture-error').write_text('capture not completed\n')
        with Path(str(prefix) + '.stdout').open('wb') as stdout, Path(str(prefix) + '.stderr').open('wb') as stderr:
            p = subprocess.run(cmd, cwd=cwd, env=self.env, stdin=subprocess.DEVNULL, stdout=stdout, stderr=stderr)
        rc = p.returncode if p.returncode >= 0 else 128 - p.returncode
        Path(str(prefix) + '.status').write_text(str(rc) + '\n')
        Path(str(prefix) + '.capture-error').unlink()
        return str(prefix)

    def bridge(self, row):
        p = self.capture(row.name + '.bridge', [self.oracle, RT, '--nolibc', '--cabs-json', row.source])
        require(Path(p + '.status').read_text().strip() == '0', f'{row.name}: Cabs bridge failed')
        content = Path(p + '.stdout').read_bytes()
        json.loads(content)  # reject malformed/truncated output immediately
        target = self.out / (row.name.replace('/', '__') + '.json')
        target.write_bytes(content)
        return target

    def libc_args(self, switched):
        if self.metadata is None:
            p = self.capture('libc-metadata', [ROOT / 'scripts/libc_prep.sh', '--jsons', self.out / 'metadata'], 300)
            require(Path(p + '.status').read_text().strip() == '0', 'libc preparation failed')
            self.metadata = Path(p + '.stdout').read_text().splitlines()
            require(len(self.metadata) == 12 and all(Path(x).is_file() for x in self.metadata), 'expected twelve libc metadata TUs')
        dump = 'libc_inner_arg_temps.core' if switched else 'libc.core'
        args = ['--libc', str(ROOT / 'tests/libc' / dump)]
        for path in self.metadata:
            args += ['--libc-tu', path]
        return args

    def mode_probes(self):
        row = next(r for r in population() if r.name == 'witness/main-args')
        p = self.capture('mode.oracle', [self.oracle, RT, '--nolibc', SW, '--pp=core', row.source])
        core = Path(p + '.stdout').read_text()
        require(Path(p + '.status').read_text().strip() == '0' and
                re.search(r'proc main\s*\(argc_fav[0-9]+: loaded integer, argv_fav[0-9]+: loaded pointer\)', core),
                'oracle switch/convention probe failed (flag stripped or wrong calling convention)')
        js = self.bridge(Row('mode', row.source))
        quote = self.out / 'mode.lean'
        p = self.capture('mode.lean', [self.lean, RT, SW, '--quote-core', quote, js])
        require(Path(p + '.status').read_text().strip() == '0' and quote.is_file(), 'Lean mode quotation failed')
        text = quote.read_text()
        require('-- cerberus-lean switches: [inner_arg_temps]\n' in text and
                'calling_convention.Inner_arg_callconv' in text,
                'Lean switch/convention probe failed (flag stripped or wrong calling convention)')
        print('MODE OK (oracle loaded main parameters; Lean quoted Inner_arg_callconv and exact switch set)', flush=True)

    def dump_plants(self):
        row = Row('dump-plant', Path('tests/fixtures/001-return-literal/source.c'))
        js = self.bridge(row)
        for switched in [True, False]:
            p = self.capture('dump-plant.' + str(switched),
                             [self.lean, '--batch', RT, *([SW] if switched else []),
                              *self.libc_args(not switched), js], 300)
            require(Path(p + '.status').read_text().strip() == '2' and
                    b'cerberus-lean: refused' in Path(p + '.stderr').read_bytes() and
                    b'IncompatibleCallingConvention:' in Path(p + '.stderr').read_bytes() and
                    not Path(p + '.stdout').read_bytes(),
                    f'dump/mode mismatch did not refuse cleanly: switched={switched}')
        print('DUMP PLANTS OK (both incompatible dump/mode pairings refused, exit 2, no verdict)', flush=True)

    def transport_plants(self):
        """Exercise both fail-closed checks with real printer/loader inputs."""
        row = Row('binder-plant', Path('tests/fixtures/001-return-literal/source.c'))
        js = self.bridge(row)
        for switched in [False, True]:
            args = self.libc_args(switched)
            source = Path(args[1]).read_text()
            header = re.search(r'^proc exit \(([A-Za-z_][A-Za-z0-9_]*):[^\n]*\n', source, re.M)
            require(header is not None, 'binder plant: missing exit parameter')
            parameter = header[1]
            # Corrupt just the first typed body binder after exit's header.
            body = re.search(r'\b([A-Za-z_][A-Za-z0-9_]*):', source[header.end():])
            require(body is not None and body[1] != parameter, 'binder plant: missing distinct body binder')
            start, end = header.end() + body.start(1), header.end() + body.end(1)
            planted = self.out / f'binder-plant-{switched}.core'
            planted.write_text(source[:start] + parameter + source[end:])
            args[1] = str(planted)
            p = self.capture(f'binder-plant.{switched}',
                             [self.lean, '--batch', RT, *([SW] if switched else []), *args, js], 300)
            error = Path(p + '.stderr').read_text()
            require(Path(p + '.status').read_text().strip() == '2' and
                    f'R-IAT-LIBC-SYMBOL-LOSS: procedure exit binds parameter name {parameter} again' in error and
                    not Path(p + '.stdout').read_bytes(),
                    f'parameter-rebinding plant did not refuse cleanly: switched={switched}')
        print('PLANT OK (Normal and switched dump lines rebind a parameter -> named loader refusal)', flush=True)

        # Discover the actual fresh ID; a hard-coded suffix would silently stop
        # testing the collision when unrelated elaboration changes minting.
        source = self.out / 'printer-collision.c'
        control = 'int f(int x) { int x_fav0 = 1; return x + x_fav0; }\nint main(void) { return f(2); }\n'
        source.write_text(control)
        def pp(label, switched):
            return self.capture(label, [self.oracle, RT, '--nolibc', *([SW] if switched else []), '--pp=core', source])
        p = pp('printer-control', True)
        require(Path(p + '.status').read_text().strip() == '0', 'printer positive control failed')
        parameter = re.search(r'proc f\s*\((x_fav[0-9]+): loaded integer', Path(p + '.stdout').read_text())
        require(parameter is not None and parameter[1] != 'x_fav0', 'printer control: no distinct numbered parameter')
        source.write_text(control.replace('x_fav0', parameter[1]))
        p = pp('printer-collision', True)
        require(Path(p + '.status').read_text().strip() == '125' and
                f'Core printer symbol collision in procedure f: {parameter[1]}' in Path(p + '.stderr').read_text(),
                'printer collision plant did not stop with its named error')
        p = pp('printer-normal', False)
        require(Path(p + '.status').read_text().strip() == '0', 'Normal printer control failed')
        print('PLANT OK (measured argument spelling used as a bare local -> printer collision; Normal control passes)', flush=True)

    def row(self, row, cross=False):
        if row.four_slot_arena:
            # Materialize once so both oracle executions and the Cabs bridge
            # consume the same bytes. Never write into the frozen corpus.
            source = self.out / (row.source.stem + '-arena4.c')
            data = four_slot_source((ROOT / row.source).read_bytes())
            with source.open('xb') as stream:
                stream.write(data)
            row = replace(row, source=source)
        js = self.bridge(row)
        sides = {}
        libc_cross = row.name.startswith('libc/')
        four_way = row.expected is not None or libc_cross
        for switched in ([True, False] if four_way or cross else [True]):
            suffix = 'inner' if switched else 'normal'
            sw = [SW] if switched else []
            ocmd = [self.oracle, RT, *([] if row.libc else ['--nolibc']), '--exec', '--batch',
                    *(['--mode=exhaustive'] if row.mode == 'exhaustive' else []), *sw, *row.args, row.source]
            lcmd = [self.lean, '--batch', *(['--first'] if row.mode == 'first' else []), RT, *sw,
                    *(self.libc_args(switched) if row.libc else []), *row.args, js]
            for engine, cmd in [('oracle', ocmd), ('lean', lcmd)]:
                # Fuzz cross-mode leg needs only the Normal oracle; witnesses need all four.
                if cross and not switched and not four_way and engine == 'lean':
                    continue
                p = self.capture(f'{row.name}.{suffix}.{engine}', cmd, 300 if row.libc else 30)
                sides[suffix, engine] = classify_side(p, engine == 'lean')
                if engine == 'lean' and sides[suffix, engine][0] == 'OBS':
                    report = b'cerberus-lean switches: ' + (b'[inner_arg_temps]' if switched else b'[]')
                    require(Path(p + '.stderr').read_bytes().splitlines().count(report) == 1,
                            f'{row.name}: missing/duplicate Lean switch report')
        oracle, lean = sides['inner', 'oracle'], sides['inner', 'lean']
        cls = classify(row.mode, oracle, lean, self.report_only)
        normal_status = None
        if cls.startswith('RESOURCE lean:'):
            # Report-only: the oracle completed (its cross-mode set check runs below); the
            # Lean Normal control must fail the same way (a switched-only slowdown would differ).
            p = self.capture(f'{row.name}.normal.lean', [self.lean, '--batch', *(['--first'] if row.mode == 'first' else []),
                             RT, *(self.libc_args(False) if row.libc else []), *row.args, js], 300 if row.libc else 30)
            sides['normal', 'lean'] = classify_side(p, True)
            require(same_failure(sides['normal', 'lean'], lean),
                    f'{row.name}: Lean resource outcome differs from Normal: {sides["normal", "lean"]} / {lean}')
        if cls == 'BOTH_FAIL' or cls.startswith('RESOURCE oracle'):
            # A new switched failure must not acquire a baseline merely because
            # both engines fail. Re-run both Normal controls at the same limits.
            # (The cross-mode comparison of two failures is `same_failure`.)
            for engine, cmd in [('oracle', [self.oracle, RT, *([] if row.libc else ['--nolibc']),
                                            '--exec', '--batch', *(['--mode=exhaustive'] if row.mode == 'exhaustive' else []),
                                            *row.args, row.source]),
                                ('lean', [self.lean, '--batch', *(['--first'] if row.mode == 'first' else []),
                                          RT, *(self.libc_args(False) if row.libc else []), *row.args, js])]:
                if ('normal', engine) not in sides:
                    p = self.capture(f'{row.name}.normal.{engine}', cmd, 300 if row.libc else 30)
                    sides['normal', engine] = classify_side(p, engine == 'lean')
                normal, inner = sides['normal', engine], sides['inner', engine]
                # The existing failure-class contract permits only Symbol's
                # numeric ID to differ in an Error. Both complete token streams
                # remain separately hash-pinned; no error text is rewritten.
                require(same_failure(normal, inner),
                        f'{row.name}: failure differs from Normal on {engine}: {normal} / {inner}')
            normal_status = normal_status_record(row.mode, sides['normal', 'oracle'], sides['normal', 'lean'])
        if row.libc and row.mode == 'exhaustive':
            require(cls == 'AGREE' and len(oracle[1]) >= 2,
                    f'{row.name}: exhaustive libc control has fewer than two complete observations')
        if four_way:
            # This gate keeps order and multiplicity, independently in each mode.
            for mode in ['inner', 'normal']:
                same_sequence(f'{row.name} ({mode})', sides[mode, 'oracle'], sides[mode, 'lean'])
        cross_kind = None
        if (four_way or cross) and cls != 'INVALID oracle':
            normal = sides['normal', 'oracle']
            cross_kind = cross_mode(row.name, normal, oracle)
            if cross_kind == 'SAME_SET':
                print(f'  CROSS-MODE SET OK {row.name}: distinct={len(set(oracle[1]))} '
                      f'Normal={len(normal[1])} inner_arg_temps={len(oracle[1])} observations (counts informational)', flush=True)
            else:
                print(f'  CROSS-MODE SAME-FAILURE {row.name}: {normal[0]} in both modes (never agreement): '
                      f'{str(normal[1])[:100]}', flush=True)
        if row.expected is not None:
            token = f'VAL:{{value: "Specified({row.expected})", stdout: "", stderr: "", blocked: "false"}}'
            require(set(oracle[1]) == {token}, f'{row.name}: expected witness observation differs: {oracle}')
        if row.name.startswith('upstream/'):
            expected_text = (ROOT / 'tests/ci/expected' / (row.source.name + '.expected')).read_bytes()
            import observations
            p = str(self.out / (row.name.replace('/', '__') + '.inner.oracle'))
            parsed = observations.parse(Path(p+'.stdout').read_bytes(), Path(p+'.stderr').read_bytes(),
                                        int(Path(p+'.status').read_text()), 'batch')
            expected = observations.parse(expected_text, b'', 0, 'batch')
            require(cls == 'AGREE-FIRST' and parsed.tokens('full') == expected.tokens('full'),
                    f'{row.name}: upstream expected verdict differs')
        print(f'  {cls:25} {row.name}' + (f' cross-mode={cross_kind}' if cross_kind else ''), flush=True)
        return row_result(row.name, cls, row.mode, oracle, lean, normal_status, cross_kind)

    def run(self, rows, cross=False):
        require(rows, 'empty selection')
        if any(r.four_slot_arena for r in rows):
            check_list_fixtures()
        self.mode_probes()
        self.dump_plants()
        results, errors = {}, []
        for row in rows:
            try:
                results[row.name] = self.row(row, cross)
            except (Failure, OSError, ValueError) as exc:
                errors.append(row.name)
                print(f'  FAIL {row.name}: {exc}', flush=True)
        (self.out / 'results.json').write_text(json.dumps(results, indent=2, sort_keys=True) + '\n')
        print('SUMMARY: inner_arg_temps rows=' + str(len(rows)) + ' ' +
              ' '.join(f'{k}={v}' for k, v in sorted(Counter(r['class'] for r in results.values()).items())) +
              f' failures={len(errors)}', flush=True)
        require(not errors, f'failed rows: {errors}')
        require(any(r['class'].startswith('AGREE') for r in results.values()), 'zero semantic comparisons')
        return results


class ListMeasurement(Runner):
    """Time the original million-slot inputs without changing A15's limits or baseline."""

    default_mem_max = '16G'

    def capture(self, label, command, seconds=30, cwd=ROOT):
        if '--batch' not in command:  # Keep the usual probes and Cabs bridge.
            return super().capture(label, command, seconds, cwd)
        stats = self.out / (label.replace('/', '__') + '.time')
        timed = ['/usr/bin/time', '-f', '%e s, %M KiB peak RSS', '-o', stats, *command]
        prefix = super().capture(label, timed, 180, cwd)
        status = Path(prefix + '.status').read_text().strip()
        require(status == '0', f'{label}: measurement failed (exit {status}, see {prefix}.stderr)')
        measurement = stats.read_text().strip()
        require(measurement, f'{label}: empty GNU time output')
        print(f'  {label}: {measurement}', flush=True)
        return prefix


def measure_lists(args):
    check_list_fixtures()
    runner = ListMeasurement(args.oracle, args.lean, args.out / 'full-lists')
    print(f"Full-size list measurement: {runner.env['CERB_MEM_MAX']}, 180 s per execution, no baseline", flush=True)
    runner.mode_probes()
    for source in LIST_SOURCES:
        runner.row(Row(f'full/{source.stem}', source, expected=0))


def list_plants(control, rows):
    original = b'#define ARENA 1048576\n'
    for raw in (b'', b'#define ARENA 8\n', original * 2, original + b'# define ARENA 8\n',
                original + b'#undef ARENA\n', original + b'#undef/**/ARENA\n#define/**/ARENA 8\n'):
        try:
            four_slot_source(raw)
        except Failure:
            continue
        raise Failure('an unexpected list arena declaration was accepted')

    # A shared wrong answer must fail even when both engines agree in both modes.
    changes = {'p07_list_sum': (b'expected_sum = 10;', b'expected_sum = 11;', 1),
               'p08_list_reverse': (b'expected[] = {3, 2, 1};', b'expected[] = {3, 2, 0};', 3)}
    witnesses = [r for r in rows if r.four_slot_arena]
    require({r.source.stem for r in witnesses} == changes.keys(), 'missing list witness')
    for row in witnesses:
        raw = (ROOT / row.source).read_bytes()
        small = (control.out / (row.source.stem + '-arena4.c')).read_bytes()
        require(raw.count(original) == 1 and small == raw.replace(original, b'#define ARENA 4\n'),
                f'{row.name}: unexpected four-slot source')
        old, new, code = changes[row.source.stem]
        require(small.count(old) == 1, f'{row.name}: expected answer plant needs an update')
        plant = control.out / (row.source.stem + '-wrong.c')
        with plant.open('xb') as stream:
            stream.write(small.replace(old, new))
        try:
            control.row(replace(row, name=row.name + '-wrong', source=plant, four_slot_arena=False))
        except Failure as exc:
            require('expected witness observation differs' in str(exc) and f'Specified({code})' in str(exc),
                    f'{row.name}: wrong failure for a shared bad answer: {exc}')
        else:
            raise Failure(f'{row.name}: accepted a shared wrong answer')
    print('PLANT OK (list arena drift and shared wrong sum and reversal answers rejected)', flush=True)


def selftest(args):
    selection = re.compile(r'^witness/|^libc/(002-puts|039-strerror-assert)$')
    rows = [r for r in population() if selection.search(r.name)]
    control = Runner(args.oracle, args.lean, args.out / 'control')
    actual = control.run(rows)
    check_baseline(actual, args.baseline, selection)
    print('SELFTEST CONTROL OK', flush=True)
    list_plants(control, rows)
    control.transport_plants()
    # Real engine wrappers like test_pnvi.sh: strip the actual command-line
    # switch, not the instrument's expected result. Each convention probe must fail.
    for engine in ['oracle', 'lean']:
        real = getattr(args, engine)
        stub = args.out / (engine + '-strip.py')
        stub.write_text('#!/usr/bin/env python3\nimport os,sys\nreal=' + repr(str(real)) +
                        '\nos.execv(real, [real] + [a for a in sys.argv[1:] if not a.startswith("--switches")])\n')
        stub.chmod(0o755)
        print(f'PLANT MODE: {engine} switch stripped; not semantic evidence', flush=True)
        runner = Runner(stub if engine == 'oracle' else args.oracle,
                        stub if engine == 'lean' else args.lean, args.out / (engine + '-strip'))
        try:
            runner.mode_probes()
        except Failure as exc:
            require(f'{engine if engine == "oracle" else "Lean"} switch/convention probe failed' in str(exc),
                    f'wrong switch-strip failure: {exc}')
            print(f'PLANT OK ({engine} switch stripped -> {exc})', flush=True)
        else:
            raise Failure(f'{engine} switch stripping was accepted')
    stub = args.out / 'normal-lean-change.py'
    stub.write_text('#!/usr/bin/env python3\nimport subprocess,sys\nreal=' + repr(str(args.lean)) +
                    '\np=subprocess.run([real]+sys.argv[1:],capture_output=True)\n'
                    'out=p.stdout\nif "--switches=inner_arg_temps" not in sys.argv:\n'
                    '    out=out.replace(b"Specified(42)",b"Specified(43)").replace(b"Specified(7)",b"Specified(8)")\n'
                    '    out=out.replace(b"Specified(0)",b"Specified(1)")\n'
                    'sys.stdout.buffer.write(out)\nsys.stderr.buffer.write(p.stderr)\n'
                    'sys.exit(p.returncode if p.returncode>=0 else 128-p.returncode)\n')
    stub.chmod(0o755)
    runner = Runner(args.oracle, stub, args.out / 'normal-lean-change')
    for name in ['witness/recursive-main-args', 'libc/002-puts', 'witness/p07_list_sum-arena4',
                 'witness/p08_list_reverse-arena4']:
        try:
            runner.row(next(r for r in rows if r.name == name))
        except Failure as exc:
            require('matched-mode complete-sequence disagreement' in str(exc), f'wrong cross-mode failure: {exc}')
            print(f'PLANT OK (Normal-only Lean change rejected on {name})', flush=True)
        else:
            raise Failure(f'Normal-only Lean change was accepted: {name}')
    # Different paths may repeat or reorder the same complete observations
    # across conventions. Neither change is allowed between engines in a mode.
    tokens = tuple('VAL:' + json.dumps({'value': 'Specified(1)', 'stdout': output,
                   'stderr': '', 'blocked': 'false'}) for output in ['a', 'b'])
    normal = ('OBS', tokens * 3, ())
    inner = ('OBS', tuple(reversed(tokens)), ())
    same_observation_set('multiplicity/order control', normal, inner)
    require(baseline_hash(normal) == baseline_hash(inner), 'baseline accidentally pins multiplicity/order')
    for changed in [('OBS', tuple(reversed(normal[1])), ()), ('OBS', tokens * 2, ())]:
        try:
            same_sequence('sequence plant', normal, changed)
        except Failure:
            pass
        else:
            raise Failure('matched-mode sequence mutation was accepted')
    for field, value in [('value', 'Specified(2)'), ('stdout', 'changed'),
                         ('stderr', 'changed'), ('blocked', 'true')]:
        payload = json.loads(tokens[0][4:]); payload[field] = value
        changed = ('OBS', ('VAL:' + json.dumps(payload), tokens[1]), ())
        try:
            same_observation_set('field plant ' + field, normal, changed)
        except Failure:
            pass
        else:
            raise Failure(f'cross-mode {field} mutation was accepted')
    print('PLANT OK (cross-mode duplication/order accepted; per-mode sequence changes and four observation-field changes rejected)', flush=True)
    # Exercise the real baseline comparator with captured controls, no reruns.
    for kind in ['deleted', 'phantom', 'hash', 'class', 'cross-mode']:
        mutated = json.loads(json.dumps(actual)); key = next(iter(mutated))
        if kind == 'deleted': del mutated[key]
        elif kind == 'phantom': mutated['witness/phantom'] = mutated[key]
        elif kind == 'hash': mutated[key]['oracle'] = '0' * 12
        elif kind == 'class': mutated[key]['class'] = 'BOTH_FAIL'
        else: mutated[key]['cross_mode'] = 'DIFF'
        path = args.out / (kind + '.json'); path.write_text(json.dumps(mutated))
        try:
            check_baseline(actual, path, selection)
        except Failure:
            print(f'PLANT OK (baseline {kind} rejected)', flush=True)
        else:
            raise Failure(f'baseline {kind} plant accepted')
    require(same_failure(('RESOURCE', 'KILL'), ('RESOURCE', 'TIMEOUT')),
            'cross-mode: two resource outcomes of different kinds must compare equal by class')
    require(not same_failure(('RESOURCE', 'KILL'), ('OBS', ('VAL:one',), ())),
            'cross-mode: a resource outcome must not equal an observation')
    # The baseline must not pin WHICH bound a resource row hit (the 2026-11-09 flake: a row
    # recorded at the memory cap read the wall clock under load). The plant rows come from
    # the production assembly (`normal_status_record` and `row_result`, the two functions
    # `Runner.row` returns through), the plant baseline from the production recorder
    # (`baseline_text`), and the comparison is the real `check_baseline`.
    def resource_row(oracle, lean, normal=None):
        o_n, l_n = normal or (oracle, lean)
        return row_result('corpus/resource', classify('exhaustive', oracle, lean, report_only=True), 'exhaustive',
                          oracle, lean, normal_status_record('exhaustive', o_n, l_n, report_only=True))
    kill, timeout, fuel, done = ('RESOURCE', 'KILL'), ('RESOURCE', 'TIMEOUT'), ('RESOURCE', 'FUEL'), ('OBS', ('VAL:one',), ())
    path = args.out / 'resource-kind.json'
    path.write_text(baseline_text({'corpus/resource': resource_row(kill, kill)}))
    for label, o, l, n in [('the same row again', kill, kill, None),
                           ('both at the wall clock', timeout, timeout, None),
                           ('oracle at the cap, Lean at the wall clock', kill, timeout, None),
                           ('the Normal controls at the other bound', kill, kill, (timeout, timeout)),
                           ('only the Normal oracle control at the other bound', kill, kill, (timeout, kill)),
                           ('only the Normal Lean control at the other bound', kill, kill, (kill, timeout))]:
        try:
            check_baseline({'corpus/resource': resource_row(o, l, n)}, path)
        except Failure as exc:
            raise Failure(f'resource-kind plant: a KILL baseline row rejected {label}: {exc}')
    print('PLANT OK (baseline resource kind: a row recorded at the memory cap by the production recorder accepts the wall clock on either engine and on either Normal control)', flush=True)
    for label, o, l in [('a FUEL stop', fuel, fuel), ('a Lean-only resource outcome', done, kill),
                        ('a completed row', done, done)]:
        try:
            check_baseline({'corpus/resource': resource_row(o, l)}, path)
        except Failure:
            pass
        else:
            raise Failure(f'resource-kind plant: a KILL baseline row accepted {label}')
    require(baseline_class('RESOURCE lean:KILL') == f'RESOURCE lean:{BOUND}' != baseline_class('RESOURCE oracle:TIMEOUT')
            and baseline_class('RESOURCE oracle:FUEL') == 'RESOURCE oracle:FUEL' and baseline_class('BOTH_FAIL') == 'BOTH_FAIL',
            'resource-kind plant: the class projection must keep the direction, FUEL and every other class')
    # An old-format baseline (the kind pinned) must be refused BY the refusal, with its message:
    # the row comparison would fail too, so only the message tells the two apart.
    path.write_text(json.dumps({'corpus/resource': resource_row(kill, kill)}))
    try:
        check_baseline({'corpus/resource': resource_row(kill, kill)}, path)
    except Failure as exc:
        require(KIND_PINNED in str(exc), f'resource-kind plant: a kind-pinning baseline failed without the refusal: {exc}')
    else:
        raise Failure('resource-kind plant: a baseline that pins the kill kind was accepted')
    print('PLANT OK (baseline resource kind: FUEL, a Lean-only resource outcome and a completed row rejected; direction kept; a kind-pinning baseline refused by name)', flush=True)
    for o, l in [(('OBS', ('VAL:one',), ()), ('OBS', ('VAL:two',), ())),
                 (('OBS', ('VAL:one',), ()), ('RESOURCE', 'TIMEOUT')),
                 (('INVALID', 'truncated'), ('INVALID', 'truncated')),
                 (('OBS', ('VAL:one',), ()), ('CLI_REFUSAL', 'refuse all'))]:
        try:
            classify('exhaustive', o, l)
        except Failure:
            pass
        else:
            raise Failure(f'bad outcome pair accepted: {o} / {l}')
    # LOC_ONLY (N4) plants: the one admitted difference and its neighbours
    ub = 'UB:{ub: "UB_CERB002a_out_of_bound_load", stderr: "", loc: "%s"}'
    o_loc, l_unk, l_real = ub % '<265:22--265:26>', ub % '<unknown location>', ub % '<1:1--1:2>'
    l_other = 'UB:{ub: "UB_CERB001_integer_to_pointer_cast", stderr: "", loc: "<unknown location>"}'
    require(classify('first', ('OBS', (o_loc,), ()), ('OBS', (l_unk,), ())) == 'LOC_ONLY-FIRST'
            and classify('exhaustive', ('OBS', (o_loc,), ()), ('OBS', (l_unk,), ())) == 'LOC_ONLY',
            'LOC_ONLY plant: a location-only pair was not classified LOC_ONLY')
    for o, l, why in [((o_loc,), (l_real,), 'Lean reports a real location'),
                      ((o_loc,), (l_other,), 'the UB differs'),
                      ((l_unk,), (l_real,), 'the oracle itself is at unknown location'),
                      ((o_loc, o_loc), (l_unk,), 'the sequences differ in length'),
                      ((tokens[0], o_loc), (tokens[1], l_unk), 'another observation differs')]:
        try:
            classify('first', ('OBS', o, ()), ('OBS', l, ()))
        except Failure:
            pass
        else:
            raise Failure(f'LOC_ONLY plant accepted a non-location-only pair ({why})')
    require(loc_only((o_loc,), (l_unk,)) and not loc_only((o_loc,), (o_loc,)), 'loc_only: identical pairs are not location-only')
    print('PLANT OK (LOC_ONLY: the location-only pair classified in both modes; five neighbours rejected)', flush=True)
    print('SELFTEST OK (control; list arenas and answers; both stripped-switch stubs; Normal-only main/libc/list mutations; both dump/mode plants; both binder plants; printer collision; sequence/set controls; five baseline plants; the resource-kind plants; outcome failures)', flush=True)


def fuzz(args):
    """Reproducible Csmith measurement; no baseline and no silent skips."""
    require(args.fuzz > 0, '--fuzz count must be positive')
    csmith = shutil.which('csmith')
    require(csmith, 'csmith not found')
    runner = Runner(args.oracle, args.lean, args.out / 'fuzz')
    generated = runner.out / 'generated'
    generated.mkdir()
    # Csmith writes platform.info even for --version. Keep every invocation
    # in this owned scratch directory, never the source checkout's root.
    version = runner.capture('csmith-version', [csmith, '--version'], cwd=generated)
    require(Path(version + '.status').read_text().strip() == '0', 'csmith --version failed')
    print(Path(version + '.stdout').read_text().strip(), flush=True)
    for name in ['csmith_cerberus.h', 'safe_math.h']:
        shutil.copyfile(ROOT / 'tests/csmith' / name, generated / name)
    flags = ['--no-argc', '--no-bitfields', '--max-funcs', '3', '--max-block-depth', '3',
             '--max-block-size', '4', '--max-expr-complexity', '3']
    rows = []
    started = time.monotonic()
    for seed in range(args.seed_start + 1, args.seed_start + args.fuzz + 1):
        p = runner.capture(f'generate-{seed}', [csmith, '--seed', str(seed), *flags], cwd=generated)
        require(Path(p + '.status').read_text().strip() == '0', f'Csmith seed {seed} failed')
        source = Path(p + '.stdout').read_text()
        require(source.count('#include "csmith.h"') == 1, f'Csmith seed {seed}: missing/duplicate header')
        source = source.replace('#include "csmith.h"', '#define CSMITH_MINIMAL\n#include "csmith_cerberus.h"')
        path = generated / f'csmith_{seed}.c'
        path.write_text(source)
        rows.append(Row(f'csmith/{seed}', path, 'first'))
    print(f'FUZZ PLAN: count={args.fuzz} seeds={args.seed_start+1}..{args.seed_start+args.fuzz} '
          f'flags={shlex.join(flags)}; single-trace; switched engine pair and cross-mode oracle', flush=True)
    runner.run(rows, cross=True)
    print(f'FUZZ PASS: {args.fuzz} samples; every switched pair and cross-mode oracle agrees; '
          f'{time.monotonic()-started:.2f}s including generation', flush=True)


def csmith_corpus(args):
    """Tier C reporting row (quotation hygiene Q5, 2026-10-26; inner_arg_temps review
    P2-4): the fuzz logic over the committed 1669-file csmith corpus instead of fresh
    seeds. Materialised like scripts/test_csmith_corpus.sh (prefixed copies, the
    csmith_cerberus.h shim), single-trace, every row the switched engine pair plus the
    oracle cross-mode set check; no baseline, no silent skip; a disagreement fails the
    row and the run (a FINDING, never a baseline). --shard K/M slices the staged names
    in codepoint order (deterministic, locale-independent)."""
    runner = Runner(args.oracle, args.lean, args.out / 'csmith-corpus', report_only=True)
    staged = runner.out / 'staged'
    staged.mkdir()
    for name in ['csmith_cerberus.h', 'safe_math.h']:
        shutil.copyfile(ROOT / 'tests/csmith' / name, staged / name)
    rows = []
    for sub, prefix in [('small_int_arith', 'sia'), ('small_arrays', 'sa'), ('small_mix', 'smx')]:
        sources = sorted((ROOT / 'tests/csmith' / sub).glob('*.c'))
        require(sources, f'empty csmith corpus: tests/csmith/{sub}')
        for f in sources:
            source = f.read_text()
            require(source.count('#include "csmith.h"') == 1, f'{f}: missing/duplicate csmith header')
            target = staged / f'{prefix}_{f.name}'
            target.write_text(source.replace('#include "csmith.h"', '#define CSMITH_MINIMAL\n#include "csmith_cerberus.h"'))
            rows.append(Row(f'csmith/{target.stem}', target, 'first'))
    rows.sort(key=lambda r: r.name)
    total = len(rows)
    require(total == 1669, f'csmith corpus size changed: {total} files (expected 1669; review before reporting)')
    if args.shard:
        m = re.fullmatch(r'([1-9][0-9]*)/([1-9][0-9]*)', args.shard)
        require(m and int(m[1]) <= int(m[2]), f'bad --shard {args.shard!r} (K/M, 1 <= K <= M)')
        k, n = int(m[1]), int(m[2])
        per = (total + n - 1) // n
        rows = rows[(k - 1) * per:k * per]
    require(rows, 'empty csmith shard')
    print(f'CSMITH CORPUS PLAN: files={len(rows)} of {total} shard={args.shard or "all"}; single-trace; '
          f'switched engine pair and cross-mode oracle; no baseline', flush=True)
    started = time.monotonic()
    results = runner.run(rows, cross=True)
    classes = Counter(r['class'] for r in results.values())
    cross = Counter(r.get('cross_mode') or 'none' for r in results.values())   # INVALID-oracle rows have no cross-mode leg
    reported = sorted(n for n, r in results.items() if r['class'].startswith(('RESOURCE lean:', 'INVALID oracle')))
    print(f'CSMITH CORPUS PASS: {len(rows)} files; no row failed: every switched engine pair matched within '
          f'its class and every oracle cross-mode pair was SAME_SET or SAME_FAILURE (BOTH_FAIL, RESOURCE and '
          f'INVALID-oracle rows are never agreement); classes ' + ' '.join(f'{k}={v}' for k, v in sorted(classes.items())) +
          '; cross-mode ' + ' '.join(f'{k}={v}' for k, v in sorted(cross.items())) +
          (f'; report-only rows: {reported}' if reported else '') + f'; {time.monotonic()-started:.2f}s', flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--oracle', type=Path, required=True)
    parser.add_argument('--lean', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--baseline', type=Path, default=BASELINE)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument('--selftest', action='store_true')
    modes.add_argument('--gate', action='store_true')
    modes.add_argument('--observe', action='store_true')
    modes.add_argument('--record-baseline', action='store_true')
    modes.add_argument('--measure-lists', action='store_true',
                       help='time both original list inputs in both modes (16G, 180 s, GNU time, no baseline)')
    modes.add_argument('--fuzz', type=int, metavar='COUNT', help='Csmith single-trace measurement, no baseline')
    modes.add_argument('--csmith-corpus', action='store_true',
                       help='Tier C: the fuzz logic over the committed tests/csmith corpus, no baseline')
    parser.add_argument('--shard', metavar='K/M', help='slice of the csmith corpus (with --csmith-corpus only)')
    parser.add_argument('--seed-start', type=int, default=2026102100)
    parser.add_argument('--rows')
    args = parser.parse_args()
    require(args.shard is None or args.csmith_corpus, '--shard applies to --csmith-corpus only')
    for engine in [args.oracle, args.lean]:
        require(engine.is_file() and os.access(engine, os.X_OK), f'missing engine: {engine}')
    require(args.rows is None or not (args.gate or args.selftest or args.record_baseline or args.measure_lists
                                      or args.fuzz is not None or args.csmith_corpus),
            '--rows is only available for focused baseline checks and --observe')
    args.out.mkdir(parents=True, exist_ok=True)
    if args.measure_lists:
        measure_lists(args)
        return
    if args.csmith_corpus:
        csmith_corpus(args)
        return
    if args.fuzz is not None:
        fuzz(args)
        return
    if args.selftest or args.gate:
        selftest(args)
        if args.selftest: return
    selection = re.compile(args.rows) if args.rows else None
    rows = [r for r in population() if selection is None or selection.search(r.name)]
    started = time.monotonic()
    actual = Runner(args.oracle, args.lean, args.out / 'lane').run(rows)
    if args.record_baseline:
        args.baseline.write_text(baseline_text(actual))
        print(f'BASELINE RECORDED ({len(actual)} rows): {args.baseline}')
    elif not args.observe:
        check_baseline(actual, args.baseline, selection)
    print(f'inner_arg_temps elapsed: {time.monotonic()-started:.2f}s', flush=True)


if __name__ == '__main__':
    try:
        main()
    except (Failure, OSError, ValueError) as exc:
        print('inner_arg_temps: FAIL — ' + str(exc), file=sys.stderr)
        sys.exit(1)
