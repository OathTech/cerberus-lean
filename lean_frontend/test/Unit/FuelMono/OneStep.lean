import Unit.FuelMono.Loop
import Unit.FuelMono.MapM

/-!
# Ambient-fuel monotonicity: `one_step0`

`step_ctx` reaches the fuel
only through the two evaluator closures it builds and hands to
`one_step0` (and to `step_action`, `process_impl_proc` and three of its own
arms). `one_step0` is generic in the closures, so its row is a
parametricity statement: closures that agree give related one-steps.

**`mapM`.** Three of `one_step0`'s arms evaluate a list with
`stExceptUndef_mapM`. With the fuel error stopping the walk
(`FuelMono.MapM`), `mapM` of pointwise agreeing closures agrees (`FuelMono.agree_mapM`),
so the closure premises (`CloPrem`) follow from pointwise agreement alone
(`CloPrem.of_agree`). The pilot needed the closures to keep the state and
raise no exception; the evaluator raises exceptions on ill-formed Core.

**The proof** is one tactic over the whole definition: split every match
(the two sides have the same discriminants: syntax, not evaluation
results) and close each leaf with the constructors and the agreement
lemmas (`one_step0_mono`).
-/

namespace FuelMono

open CerbND CerbND.FuelProof FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false

/-- One-steps that are the same but for their actions, which agree. -/
inductive OneStepRel : Option one_step → Option one_step → Prop where
  | refl (o : Option one_step) : OneStepRel o o
  | tauR (d : String) {m m' : core_runM (List (Fmap sym value) × expr core_run_annotation)}
      (h : AgreeF m m') : OneStepRel (some (TAU_WITH_RUNSTATE d m)) (some (TAU_WITH_RUNSTATE d m'))
  | eval (d : String) {m m' : core_runM (expr core_run_annotation)} (h : AgreeF m m') :
      OneStepRel (some (EVAL d m)) (some (EVAL d m'))

/-- `mapM` of two closures agrees: with the `mapM` patch, whenever the
closures agree pointwise (`agree_mapM`). -/
def MapAgree {β α σ : Type} (f g : β → σ → exceptM (t0 α × σ) core_run_cause) : Prop :=
  ∀ xs, AgreeF (stExceptUndef_mapM f xs) (stExceptUndef_mapM g xs)

/-- The closure premises of a parametric function: pointwise agreement, and
`mapM` agreement of the closure and of it followed by any return. -/
structure CloPrem {α : Type} (f g : generic_pexpr Unit sym → core_run_state →
    exceptM (t0 α × core_run_state) core_run_cause) : Prop where
  agree : ∀ x, AgreeF (f x) (g x)
  map : MapAgree f g
  mapRet : ∀ {γ δ : Type} (π : γ → generic_pexpr Unit sym) (k : γ → α → δ),
    MapAgree (fun x => stExceptUndef_bind (f (π x)) fun v => stExceptUndef_return (k x v))
      (fun x => stExceptUndef_bind (g (π x)) fun v => stExceptUndef_return (k x v))

/-- Pointwise agreeing closures meet the premises (with the `mapM` patch). -/
theorem CloPrem.of_agree {α : Type} {f g : generic_pexpr Unit sym → core_run_state →
    exceptM (t0 α × core_run_state) core_run_cause} (h : ∀ x, AgreeF (f x) (g x)) : CloPrem f g :=
  ⟨h, agree_mapM h, fun π _ => agree_mapM fun x => agree_bind (h (π x)) fun _ => agreeF_refl _⟩

/-- The leaf tactic: agreement of composite actions. -/
macro "agree_tac" : tactic => `(tactic| repeat (first
  | exact agreeF_refl _
  | (apply CloPrem.agree; assumption)
  | (apply CloPrem.map; assumption)
  | (apply CloPrem.mapRet; assumption)
  | apply agree_bind
  | intro _))

/-- **`one_step0` is parametric** in its closures: closures meeting the
premises give related one-steps. -/
theorem one_step0_mono {ev ev' : generic_pexpr Unit sym →
      stExceptUndefM (generic_pexpr Unit sym) core_run_state core_run_cause}
    {fe fe' : generic_pexpr Unit sym → core_run_state → exceptM (t0 value × core_run_state) core_run_cause}
    (hev : CloPrem ev ev') (hfe : CloPrem fe fe') (env : List (Fmap sym value))
    (g : generic_expr core_run_annotation Unit sym) :
    OneStepRel (one_step0 ev fe env g) (one_step0 ev' fe' env g) := by
  rcases g with ⟨an, e⟩
  simp only [one_step0]
  repeat' split
  all_goals first
    | exact .refl _
    | (apply OneStepRel.eval; agree_tac)
    | (apply OneStepRel.tauR; agree_tac)

end FuelMono

/-- info: 'FuelMono.one_step0_mono' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.one_step0_mono
