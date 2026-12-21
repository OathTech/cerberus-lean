import CoreParser
import Core_reduction

/-! # FuelErrorMapMTest — the fuel error stops `stExceptUndef_mapM` (Lean target)

`stExceptUndef_mapM` (`state_exception_undefined.lem`) runs its function on every element,
threading the state; it keeps going past `Undefined` errors, stops at an `Exception`, and then
returns the first `Undefined` failure in list order. The evaluator's fuel error is an
`Undefined` error (`Error fuelExhaustedLoc fuelExhaustedMsg`, `core_eval.lem`'s `fuel val`
declarations), so before the Lean-target walk stopped at it, a small fuel could report a UB
that a larger fuel replaces by an exception: no behaviour of the program, since OCaml's
evaluation, which never runs out, is still running the element where Lean's ran out.

The witness is two hand-written Core argument expressions evaluated as `step_ctx` evaluates a
call's or a memory operation's arguments, `stExceptUndef_mapM` of the evaluator closure
`E.eval_pexpr20` (ill-formed Core: the second ends in an unbound symbol):
- `a` is `undef(<<UB036_exceptional_condition>>)`, undefined behaviour in one step;
- `b` is a chain of `let`s ending in the unbound symbol `unbound_z`: `Unresolved_symbol`, an
  `Exception`, once the chain is evaluated, and the fuel error before that.

Checks, at the two fuels `scripts/test_unit.sh` passes (`small`, too little for `b`, enough for
`a`; `large`, enough for both):
- T1: at `small` the walk returns the fuel error;
- T2 (negative control): the previous walk (`State_exception.mapM`, then `Undefined.mapM id`,
  restated below) returns the `Undef` at `small`, so T1 tests the race;
- T3: at `large` both walks raise `Unresolved_symbol`;
- T4: at every fuel from 0 to `large` the walk gives the fuel error or `Unresolved_symbol`,
  never the `Undef`, and once it gives the exception it keeps it;
- T5: without the fuel error the walk is the previous one (`[a; c]`, `c` a terminating chain:
  the `Undef` at `large` from both).

Runtime witnesses, not kernel evaluation; no fuel numeral in this file. -/

namespace FuelErrorMapMTest

set_option autoImplicit true

/-- The address-space top of the evaluator's memory state — a TEST-CHOSEN value; the pure
    expressions under test never read memory. -/
def testAddressSpaceTop : Int := 0x10000

/-- `lets` nested `let`s ending in `tail`. -/
def chain (lets : Nat) (tail : String) : String :=
  String.join ((List.range lets).map fun k => s!"  let x{k}: integer = {k} in\n") ++ s!"  {tail}\n"

/-- Three functions: `a` (undefined behaviour at once), `b` (a chain ending in an unbound
    symbol), `c` (the same chain ending in a value). -/
def src : String :=
  "fun a (): integer := undef(<<UB036_exceptional_condition>>)\n" ++
  "fun b (): integer :=\n" ++ chain 20 "unbound_z" ++
  "fun c (): integer :=\n" ++ chain 20 "x0"

def bodies : Except String (List (generic_pexpr Unit sym)) :=
  match CoreParser.parseFile src with
  | .ok cf => .ok (cf.funs.filterMap fun
      | (_, .Fun _ _ pe) => some pe
      | _ => none)
  | .error e => .error e

inductive Outcome where
  | defined | undef | fuelError | otherError (msg : String) | unresolved | otherException
  deriving BEq, Repr

abbrev Res := exceptM (t0 (List (Sum (generic_pexpr Unit sym) value)) × core_run_state) core_run_cause

def classify : Res → Outcome
  | .Result (Defined _, _) => .defined
  | .Result (Undef _ _, _) => .undef
  | .Result (Error loc m, _) => if CerbFuel.isFuelExhaustedError loc m then .fuelError else .otherError m
  | .Exception (Unresolved_symbol _ _) => .unresolved
  | .Exception _ => .otherException

/-- The evaluator closure `step_ctx` maps over a call's arguments, at the ambient fuel. -/
def ev [LemFuel] (pe : generic_pexpr Unit sym) (st : core_run_state) :
    exceptM (t0 (Sum (generic_pexpr Unit sym) value) × core_run_state) core_run_cause :=
  letI : CerberusImpl.ImplProfile := CerberusImpl.defaultImpl
  E.eval_pexpr20 fmapEmpty fmapEmpty default fmapEmpty
    (CerbMem.initialMemState testAddressSpaceTop) default pe st

/-- The walk under test. -/
def walk (fuel : Nat) (xs : List (generic_pexpr Unit sym)) : Outcome :=
  letI := LemFuel.mk fuel
  classify (stExceptUndef_mapM ev xs default)

/-- The previous walk, restated: every element, then the first `Undefined` failure. -/
def oldWalk (fuel : Nat) (xs : List (generic_pexpr Unit sym)) : Outcome :=
  letI := LemFuel.mk fuel
  classify (stExpect_bind (stExpect_mapM ev xs)
    (fun us => stExpect_return (mapM1 (fun x => x) us)) default)

def checks (small large : Nat) (a b c : generic_pexpr Unit sym) : List (String × Bool) :=
  let sweep := (List.range (large + 1)).map fun k => walk k [a, b]
  let firstExc := sweep.findIdx? (· == .unresolved)
  [ ("T1 the walk returns the fuel error at the small fuel", walk small [a, b] == .fuelError),
    ("T2 control: the previous walk returns the Undef at the small fuel", oldWalk small [a, b] == .undef),
    ("T3 both walks raise Unresolved_symbol at the large fuel",
      walk large [a, b] == .unresolved && oldWalk large [a, b] == .unresolved),
    ("T4 every fuel up to the large one: the fuel error or the exception, never the Undef",
      sweep.all (fun o => o == .fuelError || o == .unresolved)),
    ("T4 once the exception, always the exception",
      match firstExc with
      | some i => (sweep.drop i).all (· == .unresolved)
      | none => false),
    ("T5 without the fuel error the walk is the previous one",
      walk large [a, c] == .undef && oldWalk large [a, c] == .undef) ]

end FuelErrorMapMTest

open FuelErrorMapMTest in
def main (args : List String) : IO UInt32 := do
  let (small, large) ← match args.map String.toNat? with
    | [some s, some l] => pure (s, l)
    | _ => do
      IO.eprintln "fuel-error-mapm-test requires two caller-selected fuels: SMALL LARGE"
      return 2
  let (a, b, c) ← match bodies with
    | .ok [a, b, c] => pure (a, b, c)
    | .ok _ => do IO.eprintln "fuel-error-mapm-test: expected three functions"; return 1
    | .error e => do IO.eprintln s!"fuel-error-mapm-test: parse error: {e}"; return 1
  let mut failed := false
  for (name, ok) in checks small large a b c do
    IO.println s!"{if ok then "PASS" else "FAIL"} [{small} {large}] {name}"
    failed := failed || !ok
  return if failed then 1 else 0
