import CerbStopSites
/-
  The value comparator for function declarations is a typeclass
  requirement of Lem_Map_extra.fold. The fold visits fmapElements in the
  map's captured key order. It never compares two values. In particular
  Core_aux.collect_labeled_continuations_NEW supplies this instance to
  the fold but does not execute the same-constructor arm below.

  History (arc-7 S2, 2026-08-19). At that revision the low-priority
  fallback introduced sorryAx into initial_driver_state. The generated
  Core module now offers defaultCompare given Ord bty and Ord a. Keep
  the unconditional hand-written instance introduced by the extra
  import in core_aux.lem. Core_typing.typecheck_program also folds
  over declarations. Its generated order constraints suffice and that
  fold likewise never compares values.

  OCaml's block tags follow declaration order, Fun < Proc < ProcDecl
  < BuiltinDecl. Comparing the fields of like constructors would require
  a structural comparison over the mutually recursive Core expressions.
  This instance fails loudly in that case. Review any new use that
  actually compares declarations before relying on it.
-/
import Core

set_option autoImplicit false

/-- Declaration-order tag (core.lem:351-355; = OCaml block tag). -/
private def funMapDeclTag {bty a : Type} : generic_fun_map_decl bty a → Nat
  | .Fun _ _ _ => 0
  | .Proc _ _ _ _ _ => 1
  | .ProcDecl _ _ _ => 2
  | .BuiltinDecl _ _ _ => 3

instance {bty : Type} {a : Type} :
    Lem_Basic_classes.SetType (generic_fun_map_decl bty a) where
  setElemCompare x y :=
    let tx := funMapDeclTag x
    let ty := funMapDeclTag y
    if tx < ty then LemOrdering.LT
    else if ty < tx then LemOrdering.GT
    else
      -- The admitted folds never reach this branch. See the file header.
      (failwithI (CerbStop.render (.invariant (CerbStopSites.funMapCompare "SetType generic_fun_map_decl: same-constructor compare \
                  (phantom instance requirement reached — see \
                  CerbFunMapInstances.lean)"))) : LemOrdering)
