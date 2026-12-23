# Customer backlog decisions still needed

> **2026-12-23 update.** The [combined candidate](2026-12-23_customer-candidate.md)
> covers the subsequent Lem migration, atomic conversions and wider
> initializer refusals. The results below describe the earlier revision.

2026-12-21 · branch `fix/customer-backlog` · [initial triage](2026-12-21_customer-issues-triage.md)
· [implementation record](2026-12-21_customer-backlog-record.md)

[AGENT 2026-12-21] The priorities below reflect fresh probes. They are
recommendations for discussion. The examples use the repository's built
drivers and staged runtime. No customer files are required.

## 1. Scope in the Core reader (5)

**Update on `fix/customer-correctness`.** [Repaired and reproduced](2026-12-21_core-library-scopes-record.md). The comparison below describes the parent revision.

**Confirmed difference from OCaml with a custom runtime.** If the
procedure binds x to 42, then an inner computation temporarily binds x
to 17 before the procedure returns the outer x, the OCaml driver returns
42 and Lean returns 17. Giving the inner binding a different name restores
agreement. The unchanged builtin returns 3 on both drivers.

| Body of ffs_proxy | OCaml | Lean |
| --- | ---: | ---: |
| Shipped | 3 | 3 |
| Inner y, outer x | 42 | 42 |
| Inner x, outer x | 42 | 17 |

To repeat, use a temporary runtime under the checkout's scratch directory.
From the root with the local switch active, run this Python program under
`scripts/capped`. The two drivers should agree in every row once fixed.

```python
from pathlib import Path
import os
import shutil
import subprocess
import tempfile

os.environ["LEAN_ABORT_ON_PANIC"] = "1"
with tempfile.TemporaryDirectory(dir=os.environ.get("TMPDIR", ".tmp")) as tmp:
    root = Path(tmp).resolve()
    src = root / "test.c"
    src.write_text("int main(void) { return __builtin_ffs(12); }\n")
    for package in ("cerberus", "cerberus-lib"):
        path = Path("lib") / package / "runtime"
        shutil.copytree(Path("_build/install/default") / path, root / path)
    core = root / "lib/cerberus-lib/runtime/libcore/std.core"
    original = core.read_text()
    start = original.index("\n", original.index('proc [ailname = "__builtin_ffs"]'))
    end = original.index('\nproc [ailname = "__builtin_ffsl"]', start)
    ocaml = ["_build/default/backend/driver/main.exe", "--runtime=" + str(root)]
    lean = ["lean_frontend/.lake/build/bin/cerberus-lean", "--batch", "--runtime", root]
    cabs = src.with_suffix(".json")
    cabs.write_bytes(subprocess.check_output(ocaml + ["--cabs-json", src]))
    for inner in (None, "y", "x"):
        if inner:
            core.unlink()
            core.write_text(original[:start] + f"""
  let strong x: integer = pure(42) in
  let strong used: integer =
    let strong {inner}: integer = pure(17) in
    pure({inner})
  in
  pure(Specified(x))
""" + original[end:])
        print("inner", inner, flush=True)
        subprocess.run(ocaml + ["--nolibc", "--exec", "--batch",
                                "--mode=exhaustive", src], check=True)
        subprocess.run(lean + [cabs], check=True)
```

`CoreParser.mkSym` derives a symbol from its spelling. Repeated spelling
is different from the distinct-spelling hash collision already guarded
against. Compare the OCaml parser in `parsers/core/core_parser.mly`
with `CoreParser.parseLibraryFile`. A substitution that respects a
pattern binder by itself does not restore an overwritten runtime
environment entry. The reduction and environment operations in
`frontend/model/core_reduction.lem` and `core_aux.lem` also matter.

I enumerated binder names within each parsed procedure, function and
implementation definition, then inspected the repeated names. Both
shipped standard libraries reuse xs in reverse_aux and shifted in
rev_listFromStr_aux and rev_listFromArray_aux. The default library also
reuses dir_ptr in its three directory operations. The GCC implementation
reuses n in SHR_signed_negative and Bitwise_complement. These examples
do not appear to read the outer name after inner execution. This is a
bounded inspection. It does not show that the shipped runtime is free
of capture. The libc Core dump follows `parseFile` with its separate
[quotation hygiene checks](2026-10-26_quotation-hygiene-record.md).

**Original recommendation.** Address the confirmed failure first. Give local
binders fresh identities and resolve occurrences in their lexical scope,
preserving top-level and imported symbol identities. Cover initializers,
patterns, arms, procedure parameters, continuations and the separate
libc path. Check quotation round trips and the consumer's freshness
assumptions before changing shipped identities. Rejecting every repeated
spelling would reject the shipped library. A narrower explicit refusal
for unsupported input is a possible interim policy.

## 2. Two shared upstream behaviours

**Update on `fix/customer-correctness`.** The [shared shift repair](2026-12-21_compound-shifts-record.md)
resolves [105](upstream-tray/105-compound-shift-count-width.md).
All three engines previously gave a defined value for an undefined
shift. The fork now applies the ordinary shift rule to both compound
operators. Only the promoted left operand determines width and
signedness. Paired ordinary shifts serve as controls. The review found
two separate [compound-assignment defects](upstream-tray/61-compound-assignment-duplicates-left-operand.md#when-the-right-operand-changes-the-address)
involving calls. Neither has a runtime diagnostic.

The [atomic conversion report](upstream-tray/106-atomic-value-conversion.md)
has two assertion failures. The processes already stop. Keep that behaviour
while deciding whether to introduce declared refusals or implement the
two conversions. Merely masking the value in the encoder would give the
wrong Boolean result. The reports are local drafts. No upstream submission
has been made. The separate array qualifier decision remains on the
parked `fix/const-array-decay` branch.

## 3. Reclaiming bytes on kill (2)

The CLI extension `--address-space-top 2756` allows an allocation to lie
inside the device range beginning at 0xABC. Both engines still observe
the byte after the object dies.

```c
int main(void) {
  { unsigned char a[8] = {0, 0, 0, 0, 42, 0, 0, 0}; }
  return *(unsigned char *)0xabc;
}
```

With this as `$TMPDIR/device.c`, in the built root:

```sh
runtime="$PWD/_build/install/default"
oracle="$PWD/_build/default/backend/driver/main.exe"
"$oracle" --runtime="$runtime" --nolibc --cabs-json "$TMPDIR/device.c" > "$TMPDIR/device.json"
"$oracle" --runtime="$runtime" --nolibc --exec --batch --mode=exhaustive --address-space-top 2756 "$TMPDIR/device.c"
LEAN_ABORT_ON_PANIC=1 lean_frontend/.lake/build/bin/cerberus-lean --batch --runtime "$runtime" --address-space-top 2756 "$TMPDIR/device.json"
```

The load after the block returns 42. Keeping the array
live also gives 42. In the live version, returning
`(unsigned long)&a[4] == 0xabc` gives 1. Without the array the same load
is unspecified. I checked the four forms at ten bounds, including 2756
and 2757. Both drivers agreed on all 40 comparisons. This is evidence
about a fork-only option, outside the default address-space promise.

`loadM` can read device bytes independently of allocation liveness.
A liveness argument for ordinary pointers alone does not justify
unconditional deletion. Also `allocateRegion` does not materialize
every byte, so enumerating a large sparse allocation on deallocation
can be much more expensive than the original program. Prove a safe
reclamation condition for all readers and use a sparse range operation
before revisiting this optimization.

## 4. Sorting globals once changes the result (12)

Three translation units are enough to expose an order dependency in
the shared linker. This probes Cerberus's handling of tentative
definitions, as in `tests/multi_tu/tentative`. It makes no claim that
multiple external definitions are portable ISO C.

| File | Contents |
| --- | --- |
| a.c | `int x; int *p = &x; int main(void) {return *p;}` |
| b.c | `int x=42;` |
| c.c | `int z = 1;` |

From the built root, put those files under `$TMPDIR` and run the
following in Bash under the cap.

```sh
set -euo pipefail
export LEAN_ABORT_ON_PANIC=1
runtime="$PWD/_build/install/default"
oracle="$PWD/_build/default/backend/driver/main.exe"
for f in a b c; do
  "$oracle" --runtime="$runtime" --nolibc --cabs-json "$TMPDIR/$f.c" > "$TMPDIR/$f.json"
done
for order in ab ba abc acb bac bca cab cba; do
  cs=()
  jsons=()
  for ((i=0; i<${#order}; ++i)); do
    cs+=("$TMPDIR/${order:i:1}.c")
    jsons+=("$TMPDIR/${order:i:1}.json")
  done
  echo "$order"
  expected=0
  case "$order" in cab|cba) expected=1 ;; esac
  rc=0
  "$oracle" --runtime="$runtime" --nolibc --exec --batch --mode=exhaustive "${cs[@]}" || rc=$?
  test "$rc" = "$expected"
  rc=0
  lean_frontend/.lake/build/bin/cerberus-lean --batch --runtime "$runtime" "${jsons[@]}" || rc=$?
  test "$rc" = "$expected"
done
```

All orders except cab and cba produce 42. The exceptions fail to
resolve p. Pristine upstream, fork OCaml, base Lean, the work branch
and the isolated Lem consumer agree on the split.

The driver reverses the input list before linking. With c first,
a and b merge before c enters. The initial sort still has a's
tentative x, so p's dependency on that symbol can be satisfied.
Then `merge_globs` removes the tentative definition. It does not
rewrite p's dependency. At the next merge `topo_order` runs out of
ready symbols and returns without p. `driver_globals` no longer
initializes p. Sorting once with the tentative definition still
present would keep p.

I checked this directly with the generated `merge_globs` on a
four-global example. Give a's x and p digest "a" and numbers 0 and
1, b's x digest "b" and number 0, and z digest "c" and number 0.
Use independent `Epure` expressions except for p's `PEsym` of a's x.
Let R be the singleton pair of a's and b's x, in that order.
`merge_globs C (merge_globs A B R) []` retained only b's x and z.
`merge_globs C (A ++ B) R` retained b's x, p and z. A one-pass sort
needs a choice about preserving this observable upstream behaviour.

## 5. Representation and feature choices

| Item | Remaining decision |
| --- | --- |
| 3 · event trace | The 14 event writes in the shared driver feed a public state field. The CLI has no need for the full history. Decide the default for library clients and how they opt in. A new implicit class affects the drive functions, call injection and proofs. Check equivalence of outcomes and non-trace fields with recording on and off. |
| 4 · layout reuse | The pure changes avoid quadratic pairing and many table walks. By-value layout still revisits the table and recursive sublayouts. If more is needed, measure a cache tied to an immutable table, profile and enum environment. An opaque pointer-identity cache would add a trust boundary. |
| 6 · combined switches | Accepting PNVI with permissive pointer arithmetic expands the supported semantics. Check subtraction at `memory/concrete/impl_mem.ml:1853` and the shift paths at 2149, 2168, 2221 and 2233, including ambiguous provenance. The accepted sets stay unchanged. |
| 9 · short wchar | Decide which profiles and frontend type information to support. Normalization, rank, representable range, signedness, headers, layout, and OCaml agreement must change coherently. A profile field alone does not establish those properties. |
| 10 · selective readers | The concrete layout path now shares one table. Removing the unused generated reader parameter needs reader selection in lem-lean and regeneration across consumers. Keep the public two-table theorem and the generated interface until then. |
| 11 · dependency | The Lem work is on a separate local branch. After approval to land Lem, repin the compiler and LemLib to the same immutable revision in Cerberus, rebuild and run the complete ladder on the new pin. |
| 12 · union | Do not shortcut a union with empty. For a comparator using only the first component, insert (1,0) then (0,0) into A and (2,1) then (1,1) into B. In OCaml the middle key of (A ∪ ∅) ∪ B is (1,1). In A ∪ B it is (1,0). The traversal can rebuild a tree of a different shape. The Lem regression checks both representatives. |
