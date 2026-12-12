import Unit.FuelMono.Statement
import Unit.FuelMono.Driver

/-!
# Fuel monotonicity of the Lean driver: S1 to S3 proved

The statements are in `Unit.FuelMono.Statement`. Here they are proved from the tree
lemmas of `Unit.FuelMono.*`:
- **`drive_mono`**: the production entry `drive` is monotone in the ambient fuel, as a
  tree (`LeR Eq`), for every program, implementation profile, switch set and argument
  list: `driver_globals`, the allocation and store of errno, `prepare_main_args`
  (`nd_foldlM` of allocations and stores), `driver2`, `finalize`. The `--call` entry
  `CerbCall.driveCall` is monotone too (`driveCall_mono`, `Unit.FuelMono.Driver`).
- `LeR Eq` is `FuelProof.Refines` at every depth (`refR_eq_refines`), so the runner
  theorems of `CerbNDFuelProofs` give `ResultsRefine`: `run_refines` for `runND`
  (**S1**), `run1_refines` for `runND1` (**S3**). The initial state takes no fuel, so
  both fuels run from the same state.
- **S2** from S1 by `ResultsRefine.eq_of_noFuel`.

`ResultsRefine` keeps the order and multiplicity of the completed results because
`LeR` keeps every non-fuel node's children in order (`ActR.nd`, `.step`: a `ListRel`
position by position), and `fold_refines` carries that through the runner's
accumulation.

Axioms: `propext`, `Classical.choice`, `Quot.sound` (the `#guard_msgs` at the end).
-/

namespace FuelMono

open CerbND CerbND.FuelProof FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false
set_option linter.unusedSectionVars false

section
variable [CerberusImpl.ImplProfile] [CerbGlobal.Switches]
variable (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
include hij

/-- `prepare_main_args`: `main`'s `argc` and `argv` objects. -/
theorem prepare_main_args_mono (ed td loc cc al tid ms args argc argv) :
    LeR Eq (@prepare_main_args i _ _ ed td loc cc al tid ms args argc argv)
      (@prepare_main_args j _ _ ed td loc cc al tid ms args argc argv) := by
  unfold prepare_main_args
  dsimp only
  vest_simp i j
  refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
  · refine nd_foldlM_mono i j hij ?_ _ rfl
    rintro v _ ⟨a, b⟩ rfl
    dsimp only
    apply liftMem_mono i j hij
    refine LeR.bindI (R := Eq) _ _ hij (allocateObject_mono i j hij _ _ _ _ _ _ _ _) ?_
    intro _ _ h; subst h
    refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
    intro _ _ h; subst h
    exact LeR.rfl' _
  · intro _ _ h; subst h
    refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
    · apply liftMem_mono i j hij
      refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
      · exact allocateObject_mono i j hij _ _ _ _ _ _ _ _
      · intro _ _ h; subst h
        refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
        intro _ _ h; subst h
        exact LeR.rfl' _
    · intro _ _ h; subst h
      split
      · apply liftMem_mono i j hij
        refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
        · exact allocateObject_mono i j hij _ _ _ _ _ _ _ _
        intro _ _ h; subst h
        refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
        intro _ _ h; subst h
        refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
        · exact allocateObject_mono i j hij _ _ _ _ _ _ _ _
        intro _ _ h; subst h
        refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
        intro _ _ h; subst h
        exact LeR.rfl' _
      · exact LeR.rfl' _

/-- Reading the threads (a bind at the ambient instance). -/
theorem get_thread_states_mono : LeR Eq (@get_thread_states i) (@get_thread_states j) := by
  unfold get_thread_states
  refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
  intro _ _ h; subst h
  exact LeR.rfl' _

/-- **The entry `drive` is monotone** in the ambient fuel, for every program,
implementation profile, switch set and argument list. -/
theorem drive_mono (ed td wc f args) :
    LeR Eq (@drive i _ _ ed td wc f args) (@drive j _ _ ed td wc f args) := by
  unfold drive
  dsimp only
  refine LeR.bindI (R := Eq) _ _ hij (driver_globals_mono i j hij _ _ _ _) ?_
  intro _ _ h; subst h
  vest_simp i j
  rw [finalize_inst i j]
  refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
  intro _ _ h; subst h
  refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
  · split <;> exact LeR.rfl' _
  intro _ _ h; subst h
  split
  · exact LeR.rfl' _
  refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
  intro _ _ h; subst h
  refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
  · split
    · refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
      · exact prepare_main_args_mono i j hij _ _ _ _ _ _ _ _ _ _
      intro _ _ h; subst h
      refine LeR.bindI (R := Eq) _ _ hij ?_ (fun _ _ _ => LeR.rfl' _)
      refine LeR.bindI (R := Eq) _ _ hij (get_thread_states_mono i j hij) ?_
      intro _ _ h; subst h
      exact LeR.rfl' _
    · exact LeR.rfl' _
  intro _ _ h; subst h
  refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
  · apply liftMem_mono i j hij
    refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
    · exact allocateObject_mono i j hij _ _ _ _ _ _ _ _
    intro _ _ h; subst h
    refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
    intro _ _ h; subst h
    exact LeR.rfl' _
  intro _ _ h; subst h
  refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
  · refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
    · refine LeR.bindI (R := Eq) _ _ hij (get_thread_states_mono i j hij) ?_
      intro _ _ h; subst h
      exact LeR.rfl' _
    intro _ _ h; subst h
    exact driver2_amb i j hij _ _ _
  intro _ _ h; subst h
  split
  · exact LeR.rfl' _
  · refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
    intro _ _ h; subst h
    exact LeR.rfl' _

end

end FuelMono

namespace FuelSpec

open CerbND CerbND.FuelProof

set_option autoImplicit false

section
variable [CerberusImpl.ImplProfile]

/-- S1 for every implementation profile. -/
theorem execute_fuel_monotone_all (n m : Nat) (sws : CerbGlobal.Switches)
    (p : file core_run_annotation) (args : List String) (supply : Nat) (top : Int)
    (digest : String) (h : n ≤ m) :
    ResultsRefine (executeWith n sws p args supply top digest)
      (executeWith m sws p args supply top digest) :=
  letI := sws
  FuelMono.run_mono h (FuelMono.drive_mono ⟨n⟩ ⟨m⟩ h _ _ _ _ _) _

/-- S3 for every implementation profile. -/
theorem execute1_fuel_monotone_all (n m : Nat) (sws : CerbGlobal.Switches)
    (p : file core_run_annotation) (args : List String) (supply : Nat) (top : Int)
    (digest : String) (h : n ≤ m) :
    ResultsRefine (execute1With n sws p args supply top digest)
      (execute1With m sws p args supply top digest) :=
  letI := sws
  run1_refines h (FuelMono.refR_eq_refines n _ _ _
    (FuelMono.drive_mono ⟨n⟩ ⟨m⟩ h _ _ _ _ _ n _))

/-- S2 for every implementation profile. -/
theorem execute_fuel_stable_all (n m : Nat) (sws : CerbGlobal.Switches)
    (p : file core_run_annotation) (args : List String) (supply : Nat) (top : Int)
    (digest : String) (h : n ≤ m) (hc : NoFuel (executeWith n sws p args supply top digest)) :
    executeWith n sws p args supply top digest = executeWith m sws p args supply top digest :=
  ((execute_fuel_monotone_all n m sws p args supply top digest h).eq_of_noFuel hc).symm

end

/-- **S1.** -/
theorem execute_fuel_monotone : S1 :=
  fun n m sws p args supply top digest h =>
    @execute_fuel_monotone_all CerberusImpl.defaultImpl
      n m sws p args supply top digest h

/-- **S2.** -/
theorem execute_fuel_stable : S2 :=
  fun n m sws p args supply top digest h hc =>
    @execute_fuel_stable_all CerberusImpl.defaultImpl
      n m sws p args supply top digest h hc

/-- **S3.** -/
theorem execute1_fuel_monotone : S3 :=
  fun n m sws p args supply top digest h =>
    @execute1_fuel_monotone_all CerberusImpl.defaultImpl
      n m sws p args supply top digest h

end FuelSpec

/-- info: 'FuelSpec.execute_fuel_monotone' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelSpec.execute_fuel_monotone
/-- info: 'FuelSpec.execute_fuel_stable' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelSpec.execute_fuel_stable
/-- info: 'FuelSpec.execute1_fuel_monotone' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelSpec.execute1_fuel_monotone
