# Lem Lean backend handoff for Cerberus issues 10, 11 and 12a

These tasks live in **lem-lean**. No customer files are needed.
The Lem team has a separate candidate. Compare it with the original
work below before applying any patch. Cerberus integration is separate.

The Cerberus reference revision is
`da4287b09973cd901b599a44eff5a72854c209b5`. It pins lem-lean at
`2220010bc25f0c5682d8200f016e786ee66d65c6`. The local Lem branch
`fix/customer-backlog` adds one commit,
`e2ad795940570a7030f11fb33e9f1f6412d48ab8`. Check availability with
`git show --stat e2ad795` **in the Lem repository**. It has not been
published. On another machine the short hash will only work after
transfer. In the source Lem checkout, `git format-patch -1 --stdout e2ad795`
reproduces the full change including its tests and record.
The checkout under Cerberus `deps/lem-lean` was provisioned
from a pinned source copy. Check ancestry against the canonical Lem
development branch before integrating anything. Work on a separate
branch in Lem. Leave the installed switch, Cerberus pins and generated
sources alone during this work.

## 10. Implement a choice of explicit readers at one external boundary

This is an optional generator improvement. The current program gives the
right answer. The problem is an unused argument in the generated interface.

Cerberus declares two ordinary readers, `enum_definitions` in
`frontend/model/implementation.lem` and `tagDefs` in
`frontend/model/ctype_aux.lem`. See `offsetof_ival` and its Lean
`target_rep`, `fuel_consumer` and `reader_consumer` declarations in
`frontend/model/mem.lem`. Lem injects both readers ahead of the ordinary
arguments. In `lean_frontend/CerbMem.lean`, the result is effectively

```lean
offsetofIval [LemFuel] (enumDefs : EnumDefs) (_tagDefs : TagDefs)
  (tagDefsMap : CerbTags.TagDefsMap) (tag : sym) (memb : identifier)
```

The operation needs enumDefs and **the ordinary argument tagDefsMap**.
The injected tag reader may be empty during elaboration. Substituting it
for the explicit argument would break union layout. The desired generated
call passes only the enum reader before the three ordinary arguments and
preserves fuel.

[AGENT 2026-12-21] The following design is proposed for review in Lem.

- Add opt-in syntax to select ordinary readers for an extern consumer.
  Keep the existing unqualified form passing *all* readers. Keep
  `reader_consumer ... = instance ...` separate. Preserve ordinary lifted
  definitions' signatures and the transitive lifting of callers.
- Resolve selections to reader constants. Filter the global sorted order
  at the consumer call. In a seed use the selected reader's original seed
  association, even when it is second or third. Apply the same rule to
  bare, higher-order, partially applied and direct calls.
- Diagnose unknown names, non-readers, duplicate or conflicting
  selections, ambiguous binders and missing seeds. Preserve the existing
  representation, mixing and scope checks. No fallback to a global value.

Start with `doc/lean-backend/DESIGN.md` under `reader_consumer`,
`src/parser.mly`, `src/typecheck.ml`, and the corresponding AST and
descriptor fields. In `src/lean_backend.ml` follow
`lean_reader_is_consumer`, `lean_reader_get_params`, the reader prepass,
`reader_inject_name` and all uses of `reader_args_output`. Some uses
supply ordinary lifted calls. Keep those passing the complete list.

Use `tests/comprehensive/test_reader_multi.lem`,
`test_reader_consumer.lem`, `test_instance_reader.lem` and
`negative/neg_rc*` as starting points. Test a non-prefix selection with
three distinguishable seeds, two nonadjacent readers named in reverse
order, calls through a lifted helper, partial application, and interaction
with fuel and instance readers. Check both emitted signatures and evaluated
results. Preserve the old forms and negative fixtures. In a provisioned Lem
checkout build with `make`, `make lean-libs` and `lake build` in
`lean-lib`. Run `make -C tests/comprehensive lean` and
`make nonlean-regress` from the root, plus the project's trust checks.
Explain any changed output before touching a baseline.

The eventual *separate* Cerberus adoption changes the declaration and stub
together, regenerates both trees, and checks the union-member offset control
(`offsetof-union-member`, result 0), layout tests and full ladder.
Publishing a Lem revision and repinning consumers need their own handoff.

## 11. Review and integrate the existing map membership change

Inspect `git show e2ad795` and
`doc/lean-backend/2026-12-21_map-member-record.md` there. The change maps
`Map.member` to lookup with the stored comparator, adds an axiom-free
theorem `Fmap.fmapMember_eq_isSome` and tests partial application.
The target in `library/map.lem` is `fmapMember` in `lean-lib/LemLib.lean`.
It returns false for an empty map and otherwise asks whether
`Pmap.find? c k m` returned a value using the map's own comparator.
Review comparator semantics, the non-Lean listing changes and the tests
before integrating in the canonical Lem checkout. The record includes the reviewed diff
breakdown and validation commands. The Cerberus experiment used an
isolated dependency override. The shipped consumer still uses its old pin.

## 12a. Keep the representative-key regression

The same Lem record contains a runnable OCaml witness and
`lean-lib/LemLibTest.lean` checks both orders of computation. With keys
compared on their first component, union with an empty map can change the
tree shape. A subsequent union retains key `(1,1)` with the intermediate
merge and `(1,0)` when it is skipped. To reproduce, start two empty
maps with that comparator. Insert `(1,0)` then `(0,0)` into A with
values 0, and `(2,1)` then `(1,1)` into B with values 1. Compare
the keys of `(A ∪ ∅) ∪ B` with `A ∪ B` using `Pmap.bindings_list`.
Returning the input map directly would change observable behaviour.
Keep the traversal unless an alternative preserves that distinction as
well as values and ordering. The other parts of issue 12 concern
Cerberus linking and driver code.
