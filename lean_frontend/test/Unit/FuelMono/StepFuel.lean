import Unit.FuelMono.EvFuel

/-!
# A step at two ambient fuels

`step_ctx` reads the ambient fuel only through the two evaluator closures
it hands to `one_step0` and its own special redexes (`evS`, `fevS`;
checked over its 534 lines of generated code: no other `[LemFuel]`
function occurs in it, in `one_step0`, in `step_action` or in
`call_proc`). Both closures give the same result at a larger fuel unless
it was the fuel error (`evS_fuel`, `fevS_fuel`, from `FuelMono.EvFuel`). So a
step of the original at fuel `a` is the same step at any fuel `b ≥ a`.

The agreement relation `AgreeF f g` (`g` gives `f`'s result wherever `f`'s
is not the fuel error) is preserved by the state-exception monad's bind
(`agree_bind`). That is what carries the closures' agreement into the
actions `one_step0` builds.
-/

namespace FuelMono.StepFuel
open FuelMono.EvFuel

/-- `step_ctx`'s one-step evaluator of the thread `th` (`eval_pexpr1` there). -/
def evS [LemFuel] [CerberusImpl.ImplProfile] (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition)) (th : thread_state)
    (ext : Fmap sym sym) (mem : CerbMem.MemState) (file : file core_run_annotation)
    (pe : generic_pexpr Unit sym) :
    core_run_state → exceptM (t0 (generic_pexpr Unit sym) × core_run_state) core_run_cause :=
  stExceptUndef_bind (E.eval_pexpr20 ed td th ext mem file pe)
    (fun (x : Sum (generic_pexpr Unit sym) value) => match x with
      | Sum.inl pe' => stExceptUndef_return pe'
      | Sum.inr cval => stExceptUndef_return (mk_value_pe cval))

/-- `step_ctx`'s full evaluator of the thread `th` (`full_eval_pexpr'` there). -/
abbrev fevS [LemFuel] [CerberusImpl.ImplProfile] (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition)) (th : thread_state)
    (ext : Fmap sym sym) (mem : CerbMem.MemState) (file : file core_run_annotation)
    (pe : generic_pexpr Unit sym) : core_run_state → exceptM (t0 value × core_run_state) core_run_cause :=
  full_eval_pexpr ed td th ext mem file pe

/-- `y` gives `x`'s result unless `x` is the fuel error. -/
def Agree {α σ : Type} (x y : exceptM (t0 α × σ) core_run_cause) : Prop := ¬ IsFuelErrS x → y = x

/-- Pointwise agreement of two stateful computations. -/
def AgreeF {α σ : Type} (f g : σ → exceptM (t0 α × σ) core_run_cause) : Prop := ∀ st, Agree (f st) (g st)

theorem agreeF_refl {α σ : Type} (f : σ → exceptM (t0 α × σ) core_run_cause) : AgreeF f f :=
  fun _ _ => rfl

/-- Agreement is preserved by bind. -/
theorem agree_bind {α β σ : Type} {A B : σ → exceptM (t0 α × σ) core_run_cause}
    {ka kb : α → σ → exceptM (t0 β × σ) core_run_cause} (hA : AgreeF A B) (hk : ∀ z, AgreeF (ka z) (kb z)) :
    AgreeF (stExceptUndef_bind A ka) (stExceptUndef_bind B kb) := by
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
  all_goals rfl

/-- **The full evaluator at a larger fuel.** -/
theorem fevS_fuel (a b : LemFuel) [CerberusImpl.ImplProfile] (hab : a.fuel ≤ b.fuel) (ed td th ext mem file pe) :
    AgreeF (@fevS a _ ed td th ext mem file pe) (@fevS b _ ed td th ext mem file pe) := by
  intro st h
  exact full_fuel a b hab ed td th ext mem file a.fuel b.fuel hab pe st h

/-- **The one-step evaluator at a larger fuel.** -/
theorem evS_fuel (a b : LemFuel) [CerberusImpl.ImplProfile] (hab : a.fuel ≤ b.fuel) (ed td th ext mem file pe) :
    AgreeF (@evS a _ ed td th ext mem file pe) (@evS b _ ed td th ext mem file pe) := by
  intro st h
  simp only [evS, E.eval_pexpr20] at h ⊢
  have key := fun cl hc => aux2_fuel a b hab ed td th.current_loc cl ext th.env (some mem) file pe hc
  rw [key _ ?hne]
  case hne =>
    intro hf
    rw [hf] at h
    exact h ⟨st, rfl⟩

end FuelMono.StepFuel
