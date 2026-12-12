import CerbCall

/-!
# The evaluator at two ambient fuels

A step of the driver evaluates pure expressions with the closures
`step_ctx` builds (`FuelMono.StepFuel.evS`, `fevS`), so relating a run at
one ambient fuel to a run at a larger one needs the evaluator to give the
same result at both unless the smaller one ran out.

cerberus-lean reads the ambient fuel in 13 workers (its fuel register);
every other fuel'd worker takes a fuel derived from a measure of its input.
The pure evaluator reads it in two:
- `eval_pexpr_aux2`: a step-until-value loop with the ambient fuel as
  its round counter;
- `full_eval_pexpr`: a loop over `eval_pexpr_aux2`, again with the ambient
  fuel as its counter.

Their exhaustion is observable: the evaluator's fuel error.

Proved here:
- `step_eval_pexpr` does not depend on the fuel instance at all
  (`stepEval_inst`). Its `[LemFuel]` binder reaches only
  `arrayShiftPtrval` and `memberShiftPtrval`, whose layout callees are
  measured, so they are equal at any two instances by `rfl`.
- `eval_pexpr_aux2` is independent of the instance at a fixed counter
  (`aux2_inst`), and monotone in its counter: a result that is not the
  fuel error is the result at every larger counter (`aux2_mono`).
- Together: at a larger ambient fuel the evaluation is the same, unless
  it was the fuel error (`aux2_fuel`).
- `full_eval_pexpr`, likewise (`full_fuel`).
-/

namespace FuelMono.EvFuel

/-- The pure evaluator's fuel error. -/
abbrev FuelErr {α : Type} : exceptM (t0 α) core_run_cause :=
  Result (Error CerbFuel.fuelExhaustedLoc CerbFuel.fuelExhaustedMsg)

/-- The stateful evaluator's fuel error, at any state. -/
def IsFuelErrS {α σ : Type} (x : exceptM (t0 α × σ) core_run_cause) : Prop :=
  ∃ st, x = Result (Error CerbFuel.fuelExhaustedLoc CerbFuel.fuelExhaustedMsg, st)

theorem eub_congr {a b c : Type} (m : exceptM (t0 c) b) (f g : c → exceptM (t0 a) b)
    (P : exceptM (t0 a) b → Prop) (hP : P (exception_undef_bind m f))
    (h : ∀ z, m = Result (Defined z) → P (f z) → g z = f z) :
    exception_undef_bind m g = exception_undef_bind m f := by
  cases m with
  | Result t =>
    cases t with
    | Defined z => exact h z rfl hP
    | Undef l u => rfl
    | Error l s => rfl
  | Exception e => rfl

theorem seub_congr {a b c d e : Type} (m : e → exceptM (t0 d × a) c) (f g : d → a → exceptM (t0 b × a) c)
    (st : e) (P : exceptM (t0 b × a) c → Prop) (hP : P (stExceptUndef_bind m f st))
    (h : ∀ z st', m st = Result (Defined z, st') → P (f z st') → g z st' = f z st') :
    stExceptUndef_bind m g st = stExceptUndef_bind m f st := by
  simp only [stExceptUndef_bind] at hP ⊢
  split
  · rename_i z st' hm
    rw [hm] at hP
    exact h z st' hm hP
  all_goals rfl

/-- The layout-shifting operations do not read the fuel instance. -/
theorem arrayShift_inst (a b : LemFuel) : @CerbMem.arrayShiftPtrval a = @CerbMem.arrayShiftPtrval b := rfl
theorem memberShift_inst (a b : LemFuel) : @CerbMem.memberShiftPtrval a = @CerbMem.memberShiftPtrval b := rfl

/-- **One evaluation step does not depend on the fuel instance.** -/
theorem sep_inst (a b : LemFuel) [CerberusImpl.ImplProfile] (k : Nat) :
    @step_eval_pexpr_lemFuel a _ k = @step_eval_pexpr_lemFuel b _ k := by
  induction k with
  | zero => rfl
  | succ k ih =>
    funext ed td n l pl ce env ms f hc pe
    simp only [step_eval_pexpr_lemFuel, ih, arrayShift_inst a b, memberShift_inst a b]

theorem stepEval_inst (a b : LemFuel) [CerberusImpl.ImplProfile] (ed td n l pl ce env ms f hc pe) :
    @step_eval_pexpr a _ ed td n l pl ce env ms f hc pe = @step_eval_pexpr b _ ed td n l pl ce env ms f hc pe := by
  simp only [step_eval_pexpr, sep_inst a b]

/-- **`eval_pexpr_aux2` at a fixed counter does not depend on the instance.** -/
theorem aux2_inst (a b : LemFuel) [CerberusImpl.ImplProfile] (k : Nat) (ed td l pl ce env ms f pe) :
    @eval_pexpr_aux2_lemFuel a _ k ed td l pl ce env ms f pe =
      @eval_pexpr_aux2_lemFuel b _ k ed td l pl ce env ms f pe := by
  induction k generalizing pe with
  | zero => rfl
  | succ k ih =>
    simp only [eval_pexpr_aux2_lemFuel, lemSeq, ih, stepEval_inst a b]

/-- One more round changes nothing, unless the result was the fuel error. -/
theorem aux2_succ [LemFuel] [CerberusImpl.ImplProfile] (ed td l pl ce env ms f) :
    ∀ k pe, eval_pexpr_aux2_lemFuel k ed td l pl ce env ms f pe ≠ FuelErr →
      eval_pexpr_aux2_lemFuel (k + 1) ed td l pl ce env ms f pe =
        eval_pexpr_aux2_lemFuel k ed td l pl ce env ms f pe := by
  intro k
  induction k with
  | zero => intro pe h; exact absurd rfl h
  | succ k ih =>
    intro pe hne
    simp only [eval_pexpr_aux2_lemFuel, lemSeq] at hne ⊢
    generalize pull_constrained 0 pe = q at hne ⊢
    rcases q with ⟨an, u, pe_⟩
    cases pe_
    case PEconstrained => rfl
    all_goals
      refine eub_congr _ _ _ (· ≠ FuelErr) hne fun z _ hz => ?_
      try dsimp only at hz ⊢
      split
      · rfl
      · rename_i hv
        simp only [hv] at hz
        exact ih z hz

/-- **`eval_pexpr_aux2` is monotone in its counter.** -/
theorem aux2_mono [LemFuel] [CerberusImpl.ImplProfile] (ed td l pl ce env ms f pe) {k k' : Nat}
    (hk : k ≤ k') (hne : eval_pexpr_aux2_lemFuel k ed td l pl ce env ms f pe ≠ FuelErr) :
    eval_pexpr_aux2_lemFuel k' ed td l pl ce env ms f pe = eval_pexpr_aux2_lemFuel k ed td l pl ce env ms f pe := by
  induction hk with
  | refl => rfl
  | step _ ih => rw [aux2_succ _ _ _ _ _ _ _ _ _ _ (by rw [ih]; exact hne), ih]

/-- **The evaluator at a larger ambient fuel**: the same result, unless it
was the fuel error. -/
theorem aux2_fuel (a b : LemFuel) [CerberusImpl.ImplProfile] (hab : a.fuel ≤ b.fuel) (ed td l pl ce env ms f pe)
    (hne : @eval_pexpr_aux2 a _ ed td l pl ce env ms f pe ≠ FuelErr) :
    @eval_pexpr_aux2 b _ ed td l pl ce env ms f pe = @eval_pexpr_aux2 a _ ed td l pl ce env ms f pe := by
  simp only [eval_pexpr_aux2] at hne ⊢
  rw [aux2_inst b a]
  exact @aux2_mono a _ ed td l pl ce env ms f pe _ _ hab hne

/-- **`full_eval_pexpr` at a larger ambient fuel and counter**: the same
result, unless it was the fuel error. -/
theorem full_fuel {β : Type} (a b : LemFuel) [CerberusImpl.ImplProfile] (hab : a.fuel ≤ b.fuel)
    (ed td th ce ms f) :
    ∀ k k', k ≤ k' → ∀ pe (st : β),
      ¬ IsFuelErrS (@full_eval_pexpr_lemFuel β a _ k ed td th ce ms f pe st) →
      @full_eval_pexpr_lemFuel β b _ k' ed td th ce ms f pe st =
        @full_eval_pexpr_lemFuel β a _ k ed td th ce ms f pe st := by
  intro k
  induction k with
  | zero => intro k' _ pe st h; exact absurd ⟨st, rfl⟩ h
  | succ k ih =>
    intro k' hk pe st hne
    obtain ⟨j, rfl⟩ : ∃ j, k' = j + 1 := ⟨k' - 1, by omega⟩
    simp only [full_eval_pexpr_lemFuel, E.eval_pexpr20] at hne ⊢
    have key := fun cl h => aux2_fuel a b hab ed td th.current_loc cl ce th.env (some ms) f pe h
    rw [key _ ?hne2]
    case hne2 =>
      intro hf
      rw [hf] at hne
      exact hne ⟨st, rfl⟩
    refine seub_congr _ _ _ st (fun x => ¬ IsFuelErrS x) hne fun z st' _ hz => ?_
    cases z with
    | inl pe' => exact ih j (by omega) pe' st' hz
    | inr v => rfl

end FuelMono.EvFuel

/-- info: 'FuelMono.EvFuel.aux2_fuel' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.EvFuel.aux2_fuel

/-- info: 'FuelMono.EvFuel.full_fuel' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.EvFuel.full_fuel
