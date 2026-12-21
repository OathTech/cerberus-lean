import Unit.FuelMono.Tree
import Unit.FuelMono.StepFuel

/-!
# Ambient-fuel monotonicity: from the evaluator to the tree

The pure evaluator at a larger fuel gives the same result unless it ran
out (`FuelMono.EvFuel.aux2_fuel`, `full_fuel`; on stateful actions
`FuelMono.StepFuel.AgreeF`). The driver runs a thread's pending action through
`liftCore_run`, which turns an `Error loc msg` of the action into the kill
`Error0 loc msg`. The evaluator's fuel error is `Error fuelExhaustedLoc
fuelExhaustedMsg`, so it becomes exactly the distinguished fuel kill
`fuelExhaustedKill`, and the tree relation absorbs it (`leR_of_fuel`).
That is the whole bridge (`liftCore_run_mono`). The same holds for the
other place the error surfaces as data, printf's conversions: their
consumers (`drive_fs_step`'s `FS_PRINTF`, `FS_VPRINTF`, `FS_VSNPRINTF`
arms) kill with `Error0 loc1 str` too (`FuelMono.Printf`).
-/

namespace FuelMono

open CerbND CerbND.FuelProof FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false

section
variable {a info err cs st : Type}

/-- A computation that is the fuel kill from every state is below
everything. -/
theorem leR_of_fuel {R : a → a → Prop} {x y : ndM a info err cs st}
    (h : ∀ s, ∃ s', node x s = (NDkilled fuelExhaustedKill, s')) : LeR R x y := by
  intro d s
  cases d with
  | zero => trivial
  | succ d =>
    obtain ⟨s', hs⟩ := h s
    change ActR R (RefR R d) (node x s) (node y s)
    rw [hs]
    exact .fuel s' _

end

/-- **`liftCore_run` is monotone** in the ambient fuel and in its action,
for actions that agree (the larger one gives the smaller one's result
unless that was the fuel error). -/
theorem liftCore_run_mono {α : Type} (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
    {m m' : core_runM α} (h : AgreeF m m') :
    LeR Eq (@liftCore_run α i m) (@liftCore_run α j m') := by
  unfold liftCore_run
  refine LeR.bindI i j hij (LeR.rfl' _) ?_
  rintro dr _ rfl
  simp only [stExceptUndef_run]
  by_cases hf : IsFuelErrS (m dr.core_run_state0)
  · obtain ⟨st', he⟩ := hf
    apply leR_of_fuel
    intro s
    rw [he]
    obtain ⟨ni⟩ := i
    cases ni with
    | zero => exact ⟨s, rfl⟩
    | succ c => exact ⟨_, rfl⟩
  · rw [h dr.core_run_state0 hf]
    split
    · exact LeR.bindI i j hij (LeR.rfl' _) (fun _ _ _ => LeR.rfl' _)
    · exact LeR.rfl' _

end FuelMono

/-- info: 'FuelMono.liftCore_run_mono' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.liftCore_run_mono
