import Unit.FuelMono.OneStep

/-!
# Ambient-fuel monotonicity: `step_action` and `process_impl_proc`

The other two functions `step_ctx` hands its full-evaluator closure to.
Both are generic in it, so their rows are parametricity statements, proved
by the same tactic as `one_step0_mono`.
-/

namespace FuelMono

open CerbND CerbND.FuelProof FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false

/-- Action steps that are the same but for their evaluation, which agrees. -/
inductive ActStepRel : action_step → action_step → Prop where
  | refl (a : action_step) : ActStepRel a a
  | eval (d : String) {m m' : core_runM (action0 core_run_annotation)} (h : AgreeF m m') :
      ActStepRel (ACTION_EVAL d m) (ACTION_EVAL d m')

/-- **`step_action` is parametric** in its closure. -/
theorem step_action_mono (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition)) (an : List annot)
    {fe fe' : generic_pexpr Unit sym → core_run_state → exceptM (t0 value × core_run_state) core_run_cause}
    (hfe : CloPrem fe fe') (ex : Option Nat) (g : generic_action core_run_annotation Unit sym) :
    ActStepRel (step_action ed td an fe ex g) (step_action ed td an fe' ex g) := by
  rcases g with ⟨loc, aa, act⟩
  simp only [step_action]
  repeat' split
  all_goals first
    | exact .refl _
    | (apply ActStepRel.eval; agree_tac)

/-- **`process_impl_proc` is parametric** in its closure. -/
theorem process_impl_proc_mono {a : Type}
    {fe fe' : generic_pexpr Unit sym → core_run_state → exceptM (t0 value × core_run_state) core_run_cause}
    (hfe : CloPrem fe fe') (wp : List (generic_pexpr Unit sym) → thread_state)
    (we : generic_expr a Unit sym → thread_state) (th : thread_state) (c : implementation_constant)
    (pes : List (generic_pexpr Unit sym)) :
    StepRel (process_impl_proc fe wp we th c pes) (process_impl_proc fe' wp we th c pes) := by
  simp only [process_impl_proc]
  repeat' split
  all_goals first
    | exact .refl _
    | (apply StepRel.runst; agree_tac)
    | (apply StepRel.req; agree_tac)
    | (apply StepRel.ccall; agree_tac)

end FuelMono

/-- info: 'FuelMono.step_action_mono' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.step_action_mono

/-- info: 'FuelMono.process_impl_proc_mono' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.process_impl_proc_mono
