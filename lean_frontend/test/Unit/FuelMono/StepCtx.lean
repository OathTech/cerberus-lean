import Unit.FuelMono.StepAction

namespace FuelMono

open CerbND CerbND.FuelProof FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false
set_option linter.unusedSectionVars false

theorem listRel_map_same {α β : Type} {R : β → β → Prop} {f g : α → β} (h : ∀ x, R (f x) (g x)) :
    ∀ xs : List α, ListRel R (xs.map f) (xs.map g)
  | [] => .nil
  | x :: xs => .cons (h x) (listRel_map_same h xs)

/-- The larger side of a one-step, from an equation for the smaller side's. -/
theorem os_rhs {O O' : List (Fmap sym value) → generic_expr core_run_annotation Unit sym → Option one_step}
    (hos : ∀ env g, OneStepRel (O env g) (O' env g)) {env g v} (h : O env g = v) :
    O' env g = v ∨
      (∃ d m m', v = some (TAU_WITH_RUNSTATE d m) ∧ O' env g = some (TAU_WITH_RUNSTATE d m') ∧ AgreeF m m') ∨
      (∃ d m m', v = some (EVAL d m) ∧ O' env g = some (EVAL d m') ∧ AgreeF m m') := by
  have hr := hos env g
  rw [h] at hr
  generalize O' env g = w at hr ⊢
  cases hr with
  | refl => exact .inl rfl
  | tauR d hm => exact .inr (.inl ⟨d, _, _, rfl, rfl, hm⟩)
  | eval d hm => exact .inr (.inr ⟨d, _, _, rfl, rfl, hm⟩)

/-- The larger side of an action step, from an equation for the smaller side's. -/
theorem as_rhs {A A' : Option Nat → generic_action core_run_annotation Unit sym → action_step}
    (has : ∀ ex g, ActStepRel (A ex g) (A' ex g)) {ex g v} (h : A ex g = v) :
    A' ex g = v ∨
      (∃ d m m', v = ACTION_EVAL d m ∧ A' ex g = ACTION_EVAL d m' ∧ AgreeF m m') := by
  have hr := has ex g
  rw [h] at hr
  generalize A' ex g = w at hr ⊢
  cases hr with
  | refl => exact .inl rfl
  | eval d hm => exact .inr ⟨d, _, _, rfl, rfl, hm⟩

/-- `foldM` of pointwise agreeing steps agrees. -/
theorem agree_foldM {α β σ : Type} {f g : α → β → σ → exceptM (t0 α × σ) core_run_cause}
    (h : ∀ a x, AgreeF (f a x) (g a x)) :
    ∀ (xs : List β) (a : α), AgreeF (stExceptUndef_foldM f a xs) (stExceptUndef_foldM g a xs)
  | [], _ => agreeF_refl _
  | x :: xs, a => by
    simp only [stExceptUndef_foldM]
    exact agree_bind (h a x) fun z => agree_foldM h xs z

/-- Agreement of `step_ctx`'s composite actions over the full evaluator. -/
macro "agree2_tac" hfe:ident : tactic => `(tactic| repeat (first
  | exact agreeF_refl _
  | exact ($hfe).agree _
  | exact ($hfe).map _
  | (apply agree_foldM; intro _ _)
  | apply agree_bind
  | split
  | intro _))

/-- A `one_step0` arm of `step_ctx`: split the smaller side's match, move
the larger side's to the same case (`os_rhs`), close the leaf. -/
macro "os_tac" hos:ident : tactic => `(tactic| (
  split <;> rename_i heq <;>
    rcases os_rhs $hos heq with h' | ⟨d, m, m', hv, h', hm⟩ | ⟨d, m, m', hv, h', hm⟩ <;>
    (try cases hv) <;> rw [h'] <;>
    first
      | exact .refl _
      | exact .runst _ (agree_bind hm fun _ => agreeF_refl _)))

section
variable [CerberusImpl.ImplProfile] [CerbGlobal.Switches]

theorem step_ctx_mono (i j : LemFuel) (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition))
    (hev : ∀ th ext mem file, CloPrem (@evS i _ ed td th ext mem file) (@evS j _ ed td th ext mem file))
    (hfe : ∀ th ext mem file, CloPrem (@fevS i _ ed td th ext mem file) (@fevS j _ ed td th ext mem file)) :
    StepCtxMono i j ed td := by
  intro ms f ce tid p
  obtain ⟨po, th⟩ := p
  unfold step_ctx
  dsimp -zeta only
  extract_lets ev fe ev' fe'
  have hev' : CloPrem ev ev' := hev th ce ms f
  have hfe' : CloPrem fe fe' := hfe th ce ms f
  clear_value ev fe ev' fe'
  apply listRel_map_same
  rintro ⟨ctx, ⟨an, e⟩⟩
  split
  · exact .refl _
  · exact .refl _
  rename_i h0 h1 h2
  cases h2
  clear h0 h1
  dsimp -zeta only
  extract_lets maybe_loc th1 wrap pa cur psym pa'
  have has : ∀ ex g, ActStepRel (step_action ed td an fe ex g) (step_action ed td an fe' ex g) :=
    fun ex g => step_action_mono ed td an hfe' ex g
  have hpa : ∀ ex w g, StepRel (pa ex w g) (pa' ex w g) := by
    intro ex w g
    simp only [pa, pa']
    split
    · rename_i heq
      rcases as_rhs has heq with h' | ⟨d, m, m', hv, h', hm⟩
      · rw [h']; exact .refl _
      · cases hv
    · rename_i heq
      rcases as_rhs has heq with h' | ⟨d, m, m', hv, h', hm⟩
      · rw [h']; exact .refl _
      · cases hv
        rw [h']
        exact .runst _ (agree_bind hm fun _ => agreeF_refl _)
    · rename_i heq
      rcases as_rhs has heq with h' | ⟨d, m, m', hv, h', hm⟩
      · rw [h']; exact .refl _
      · cases hv
  clear_value pa pa'
  have hos : ∀ env g, OneStepRel (one_step0 ev fe env g) (one_step0 ev' fe' env g) :=
    fun env g => one_step0_mono hev' hfe' env g
  cases e
  all_goals (try dsimp -zeta only)
  all_goals first | exact .refl _ | exact hpa _ _ _ | skip
  case Ememop | Ecase | Elet | Eif | Ewseq | Esseq | Esave => os_tac hos
  case Epure pe =>
    rcases pe with ⟨a, u, pe_⟩
    cases pe_ <;> dsimp -zeta only <;> first | exact .refl _ | os_tac hos
  case Ebound e' =>
    rcases e' with ⟨a, e'⟩
    cases e' <;> (try dsimp -zeta only) <;> try first | exact .refl _ | os_tac hos
    case Epure pe =>
      rcases pe with ⟨b, u, pe_⟩
      cases pe_ <;> (try dsimp -zeta only) <;> first | exact .refl _ | os_tac hos
    case Eannot xs e'' =>
      rcases e'' with ⟨b, e''⟩
      cases e'' <;> (try dsimp -zeta only) <;> try first | exact .refl _ | os_tac hos
      case Epure pe =>
        rcases pe with ⟨c, u, pe_⟩
        cases pe_ <;> (try dsimp -zeta only) <;> first | exact .refl _ | os_tac hos
  case Eannot xs e' =>
    rcases e' with ⟨a, e'⟩
    cases e' <;> (try dsimp -zeta only) <;> try first | exact .refl _ | os_tac hos
  case Eccall =>
    exact .ccall _ (by agree2_tac hfe')
  case Eproc a nm pes =>
    cases nm with
    | Sym psym => exact .runst _ (by agree2_tac hfe')
    | Impl c =>
      dsimp -zeta only
      split
      · exact .fs _ _ (by agree2_tac hfe')
      · exact process_impl_proc_mono hfe' _ _ _ _ _
  case Erun =>
    exact .runst _ (by agree2_tac hfe')
  case Eaction pa0 =>
    rcases pa0 with ⟨p, ⟨loc, a, act⟩⟩
    cases act
    case SeqRMW =>
      dsimp -zeta only
      split
      · exact .refl _
      · apply StepRel.req
        apply agreeR_bind (hfe'.agree _); intro c1
        apply agreeR_bind (hfe'.agree _); intro c2
        split
        · apply agreeR_bind (agreeF_refl _); intro n
          apply agreeR_bind (agreeF_refl _); intro r
          apply agreeR_return
          apply ReqRel.rmw
          intro mv
          dsimp only
          apply agree_bind ((hfe _ ce ms f).agree _)
          intro z
          exact agreeF_refl _
        · exact AgreeF.agreeR (agreeF_refl _)
    all_goals (dsimp -zeta only; cases p <;> dsimp -zeta only <;> first | exact hpa _ _ _ | exact .refl _)


/-- **`step_ctx` at two fuels gives related steps** its closure premises discharged by the evaluator's
agreement (`FuelMono.StepFuel.evS_fuel`, `fevS_fuel`) and the `mapM` patch. -/
theorem stepCtxMono (i j : LemFuel) (hij : i.fuel ≤ j.fuel) (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition)) : StepCtxMono i j ed td :=
  step_ctx_mono i j ed td
    (fun th ext mem file => CloPrem.of_agree fun pe => evS_fuel i j hij ed td th ext mem file pe)
    (fun th ext mem file => CloPrem.of_agree fun pe => fevS_fuel i j hij ed td th ext mem file pe)

end
end FuelMono

/-- info: 'FuelMono.stepCtxMono' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.stepCtxMono
