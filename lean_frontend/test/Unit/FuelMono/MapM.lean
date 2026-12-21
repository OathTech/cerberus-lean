import Unit.FuelMono.StepFuel

/-!
# Ambient-fuel monotonicity: `stExceptUndef_mapM` with the fuel error stopping the walk

Without the patch before this proof, `stExceptUndef_mapM` ran every
element, past the fuel error, and stopped at an `Exception`, so a later
element could raise an exception at a larger fuel where the smaller one had
reported an earlier `Undef`: a non-fuel result that more fuel changes. The
patch makes the Lean target's walk (`mapM_to_fuel`) stop at the fuel error
and return it (`first_fuel_error`).

With it, `mapM` of two closures that agree pointwise agrees
(`agree_mapM`), whatever the closures do to the state and whether they
raise exceptions: at each element either the smaller side ran out, and
then its whole walk is the fuel error, or both sides give the same
result, state and exception included, and the walk goes on from the
same state. Without the patch this needs closures that keep the state
and raise no exception, which the evaluator's do not quite meet (it raises
`Unresolved_symbol` and the like on ill-formed Core).
-/

namespace FuelMono

open FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false

/-- The patch's recogniser picks out exactly the fuel error. -/
theorem fuel_error_of_some {α : Type} {u : t0 α} {e : CerbLocation.Loc × String}
    (h : fuel_error_of u = some e) :
    u = Error CerbFuel.fuelExhaustedLoc CerbFuel.fuelExhaustedMsg ∧
      e = (CerbFuel.fuelExhaustedLoc, CerbFuel.fuelExhaustedMsg) := by
  unfold fuel_error_of at h
  split at h
  · rename_i l m
    by_cases hf : CerbFuel.isFuelExhaustedError l m = true
    · simp only [hf, ↓reduceIte] at h
      cases h
      simp only [CerbFuel.isFuelExhaustedError, decide_eq_true_eq] at hf
      obtain ⟨rfl, rfl⟩ := hf
      exact ⟨rfl, rfl⟩
    · simp only [hf, Bool.false_eq_true, ↓reduceIte] at h
      cases h
  · cases h

theorem first_fuel_error_some {α : Type} : ∀ {us : List (t0 α)} {e : CerbLocation.Loc × String},
    first_fuel_error us = some e → e = (CerbFuel.fuelExhaustedLoc, CerbFuel.fuelExhaustedMsg)
  | [], _, h => by cases h
  | u :: us, e, h => by
    cases hu : fuel_error_of u with
    | some e' =>
      simp only [first_fuel_error, hu] at h
      cases h
      exact (fuel_error_of_some hu).2
    | none =>
      simp only [first_fuel_error, hu] at h
      exact first_fuel_error_some h

/-- The walk at the larger fuel is the smaller one's, unless the smaller
one ran into the fuel error (then that is in its result list). -/
theorem walk_agree {β α σ : Type} {f g : β → σ → exceptM (t0 α × σ) core_run_cause}
    (h : ∀ x, AgreeF (f x) (g x)) : ∀ (xs : List β) (st : σ),
      mapM_to_fuel g xs st = mapM_to_fuel f xs st ∨
        ∃ us st' e, mapM_to_fuel f xs st = Result (us, st') ∧ first_fuel_error us = some e
  | [], _ => .inl rfl
  | x :: xs, st => by
    by_cases hfx : IsFuelErrS (f x st)
    · obtain ⟨st₁, he⟩ := hfx
      refine .inr ⟨[Error CerbFuel.fuelExhaustedLoc CerbFuel.fuelExhaustedMsg], st₁,
        (CerbFuel.fuelExhaustedLoc, CerbFuel.fuelExhaustedMsg), ?_, ?_⟩
      · simp only [mapM_to_fuel, stExpect_bind, he, except_bind, fuel_error_of,
          CerbFuel.isFuelExhaustedError]
        rfl
      · simp [first_fuel_error, fuel_error_of, CerbFuel.isFuelExhaustedError]
    · have hg := h x st hfx
      simp only [mapM_to_fuel, stExpect_bind]
      rw [hg]
      cases hres : f x st with
      | Exception e => exact .inl rfl
      | Result p =>
        obtain ⟨u, st₁⟩ := p
        cases hfe : fuel_error_of u with
        | some e =>
          obtain ⟨rfl, -⟩ := fuel_error_of_some hfe
          exact absurd ⟨st₁, hres⟩ hfx
        | none =>
          simp only [except_bind, hfe]
          rcases walk_agree h xs st₁ with hw | ⟨us, st', e, hw, hfe'⟩
          · left; simp only [stExpect_bind, hw]
          · right
            refine ⟨u :: us, st', e, ?_, ?_⟩
            · simp only [stExpect_bind, hw]; rfl
            · simp only [first_fuel_error, hfe, hfe']

/-- **With the patch, `mapM` of pointwise agreeing closures agrees.** -/
theorem agree_mapM {β α σ : Type} {f g : β → σ → exceptM (t0 α × σ) core_run_cause}
    (h : ∀ x, AgreeF (f x) (g x)) (xs : List β) :
    AgreeF (stExceptUndef_mapM f xs) (stExceptUndef_mapM g xs) := by
  intro st hne
  simp only [stExceptUndef_mapM, stExpect_bind] at hne ⊢
  rcases walk_agree h xs st with hw | ⟨us, st', e, hw, hfe⟩
  · rw [hw]
  · exfalso
    apply hne
    rw [hw]
    have := first_fuel_error_some hfe
    subst this
    exact ⟨st', by simp [except_bind, stExpect_return, except_return, hfe, error0]⟩

end FuelMono

/-- info: 'FuelMono.agree_mapM' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.agree_mapM
