# Upgrading Cerberus Lean after the customer backlog fixes

2026-12-21 · for cerberus-sl, cerberus-caesium and refinedc-lean

These changes are on `fix/customer-backlog`. They affect a consumer
when it moves its Cerberus pin. The separate Lem change is described
at the end. [Implementation and checks](2026-12-21_customer-backlog-record.md).

## Memory state and refusals

`CerbMem.MemState.deadAllocations` now has type
`Std.TreeSet StorageInstanceId`. For explicit state construction use
`∅` and `.insert`. For liveness proofs use `.contains`. For example,
the following conversion preserves the meaning of any list of kills.

```lean
import CerbMem
open CerbMem

def indexKills (ids : List StorageInstanceId) : Std.TreeSet StorageInstanceId :=
  ids.foldr (fun i s => s.insert i) ∅
```

See `MemoryAccessProofs.dead_contains` in
`test/Unit/MemoryAccessProofs.lean` for the kernel proof by induction.
The set forgets insertion order and repeated occurrences. Proofs about
the old list's exact shape need a membership formulation. When a kill
retires an allocation, it removes the record from `allocations` and
adds its ID to `deadAllocations`. Its bytes remain in `bytemap`.

A refused monadic step now exposes `NDkilled (.Other (.MerrOther msg))`
and preserves its input state. Only the diagnostic inside the reason
is opaque. Case analysis separates this from the driver's fuel sentinel.
It does **not** make every `MerrOther` a refusal. Ordinary model errors
also use that constructor. See `Unit.PnviArmsTest` for the disjointness
proof and the checks for invalid alignment, overlapping copy, %n and
PNVI. Pure PNVI failures still have their original result types.
The runtime still stops on these refusals. Keep `LEAN_ABORT_ON_PANIC=1`.

## Calling a linked program

`import RunLinked` provides the runner and the existing batch output
functions without importing the command-line `main`. A program can supply
its own entry point. The following adapter requests the first outcome.

```lean
import RunLinked

def runFirst [LemFuel] [CerberusImpl.ImplProfile] [CerbGlobal.Switches]
    (top : Int) (supply : Nat) (digest : String) (linked : file Unit) : IO UInt8 :=
  runLinked true true top none false [] supply digest linked
```

Use the profile, switches and address-space top from elaboration, the
post-elaboration fresh supply and the run digest for the ordered units.
The input is a linked `file Unit`, before `convert_file`. Pass
`some (name, integerArgs)` instead of `none` for a named call.
The normal CLI restrictions on switches and calls still apply.
The runner also checks the Core calling convention and the address-space
domain. It cannot infer the original supply, profile or digest from a file.
Clients that import Cabs must run the same input checks as the CLI before
linking. In particular, check the original source paths against the runtime
root as in `Main.refuseLibraryLocations`. The linked file alone cannot
establish which paths belong to the runtime. See
[in-process consumers](../VALIDATION.md#3-every-known-lean-vs-oracle-difference-by-class).

This is an IO entry point with process semantics. Refusals during
admission write diagnostics and exit 2. A panic aborts the process.
Clients needing isolation should run the entry point in a child process.
The usual CLI and the runner share the same batch printers and check every
undefined-behaviour payload before emitting the first batch verdict.

## Tags, compatibility proofs and linking

Use the generated table constructors or the existing symbol comparators.
For symbol keys identity is digest and number. Descriptions can differ.
Lookup uses the table's stored comparator and returns the original key
where needed. Maps that violate the generated ordering or contain
comparator-duplicate keys are outside these assumptions. Visibility maps
use the usual natural-number ordering. Function and tag matches preserve
ascending map order.

`CerbTagsWf.envBound` skips the table on types with no by-value tag
reference. `CerberusImpl.offsetsofIn` is the one-table specialization of
`offsetsof`. The two-table theorem and the generated reader interface
remain available. The compatibility wrappers use `auxFuel`,
`paramsAuxFuel` and `paramsFuel`. The older bounds remain the decreasing
potentials in the proof. Consumers applying the measure-sufficiency
theorems need the new entry bounds. The inequalities in
`CerbCtypeMeasure` relate the old potentials to these values.

## Separate Lem branch

The map membership change lives in lem-lean at `e2ad795`. It is exercised
in an isolated build only. This Cerberus branch still uses the original
Lem and LemLib revision `2220010`. After the Lem change lands, update
both pins together and regenerate. A proof that expanded membership
into a set-domain operation can instead use `Fmap.fmapMember_eq_isSome`.
