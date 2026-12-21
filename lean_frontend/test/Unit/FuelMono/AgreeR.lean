import Unit.FuelMono.Lift
import Unit.FuelMono.StepFuel

/-!
# Agreement up to a payload relation

`FuelMono.StepFuel.AgreeF f g`: `g` gives `f`'s result unless that was the fuel
error. Some of the driver's actions return closures over the evaluator:
`step_ctx`'s read-modify-write request (`SeqRMWRequest2`) carries the
update as an evaluator call, which at two fuels is two different closures
that agree. `AgreeR R` relates the defined payloads by `R` instead of
equality (`ResR`); every other result is still equal, state included.
`liftCore_run` carries it into the tree relation (`liftCore_run_monoR`).
-/

namespace FuelMono

open CerbND CerbND.FuelProof FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false

section
variable {α σ : Type}

/-- Two results of the state-exception-undefined monad: the same, or
defined with related payloads at the same state. -/
inductive ResR (R : α → α → Prop) : exceptM (t0 α × σ) core_run_cause →
    exceptM (t0 α × σ) core_run_cause → Prop where
  | eq (x) : ResR R x x
  | defined {v w : α} (s : σ) (h : R v w) : ResR R (Result (Defined v, s)) (Result (Defined w, s))

/-- `g` gives `f`'s result up to `R` unless `f`'s was the fuel error. -/
def AgreeR (R : α → α → Prop) (f g : σ → exceptM (t0 α × σ) core_run_cause) : Prop :=
  ∀ st, ¬ IsFuelErrS (f st) → ResR R (f st) (g st)

theorem AgreeF.agreeR {R : α → α → Prop} {f g : σ → exceptM (t0 α × σ) core_run_cause}
    (h : AgreeF f g) : AgreeR R f g := by
  intro st hne
  rw [h st hne]
  exact .eq _

theorem agreeR_return {R : α → α → Prop} {v w : α} (h : R v w) :
    AgreeR R (stExceptUndef_return v : σ → _) (stExceptUndef_return w) :=
  fun _ _ => .defined _ h

/-- Agreement up to a payload relation is preserved by bind on an agreeing
operand. -/
theorem agreeR_bind {β : Type} {R : α → α → Prop} {A B : σ → exceptM (t0 β × σ) core_run_cause}
    {ka kb : β → σ → exceptM (t0 α × σ) core_run_cause} (hA : AgreeF A B)
    (hk : ∀ z, AgreeR R (ka z) (kb z)) :
    AgreeR R (stExceptUndef_bind A ka) (stExceptUndef_bind B kb) := by
  intro st h
  have hA' : ¬ IsFuelErrS (A st) := by
    rintro ⟨st', he⟩
    apply h
    simp only [stExceptUndef_bind, he]
    exact ⟨st', rfl⟩
  simp only [stExceptUndef_bind] at h ⊢
  rw [hA st hA']
  split
  · rename_i z st' hz
    rw [hz] at h
    exact hk z st' h
  all_goals exact .eq _

end

/-- **`liftCore_run` is monotone** for actions that agree up to a payload
relation, which then relates the tree's payloads. -/
theorem liftCore_run_monoR {α : Type} {R : α → α → Prop} (hR : ∀ v, R v v) (i j : LemFuel)
    (hij : i.fuel ≤ j.fuel) {m m' : core_runM α} (h : AgreeR R m m') :
    LeR R (@liftCore_run α i m) (@liftCore_run α j m') := by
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
  · have hr := h dr.core_run_state0 hf
    generalize m dr.core_run_state0 = x at hr
    generalize m' dr.core_run_state0 = y at hr
    rcases hr with x | ⟨s, hvw⟩
    · split
      · exact LeR.bindI i j hij (LeR.rfl' _) (fun _ _ _ => LeR.refl hR _)
      · exact LeR.refl hR _
    · exact LeR.bindI i j hij (LeR.rfl' _) (fun _ _ _ => return_mono hvw)

end FuelMono

/-- info: 'FuelMono.liftCore_run_monoR' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.liftCore_run_monoR
