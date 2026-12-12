import Unit.FuelMono.DataFuel
import Unit.FuelMono.Comb
import Unit.FuelMono.Lift
import Unit.FuelMono.MemGlue

/-!
# Ambient-fuel monotonicity: printf

printf, under `LeP FuelDatum Eq`: the conversions'
evaluator (`print_eval_conv_aux`) returns the fuel error as data, which
`bind_defined` and `convert` pass on, and `drive_fs_step` turns into the
fuel kill (`FuelMono.Driver`).
-/

namespace FuelMono

open CerbND CerbND.FuelProof FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false
set_option linter.unusedSectionVars false

/-- The evaluator's fuel error, as printf's data. -/
def FuelDatum {α : Type} (x : Sum (CerbLocation.Loc × cause) (t0 α)) : Prop :=
  x = Sum.inr (Error CerbFuel.fuelExhaustedLoc CerbFuel.fuelExhaustedMsg)

section
variable {a info err cs st : Type}

theorem fuel_absorbs {G : a → Prop} {x : ndM a info err cs st}
    (h : ∀ s, ∃ s', node x s = (NDkilled fuelExhaustedKill, s')) : Absorbs G x :=
  fun s => .inr (h s)

/-- `msum` of related alternatives. -/
theorem msum_monoP [Constraints cs] [Lem_Show.Show info] [Inhabited st] {F : a → Prop}
    {R : a → a → Prop} (hR : ∀ v, R v v) (i : info) :
    ∀ {xs ys : List (info × ndM a info err cs st)},
      ListRel (fun x y => x.1 = y.1 ∧ LeP F R x.2 y.2) xs ys → LeP F R (msum i xs) (msum i ys)
  | _, _, .nil => (LeR.refl hR _).toP
  | _, _, .cons hxy .nil => by simp only [msum]; exact hxy.2
  | _, _, .cons hxy (.cons hxy' hr) => by
    simp only [msum, lemSeq_eq]
    intro d s
    cases d with
    | zero => trivial
    | succ d =>
      refine .nd i s (.cons ⟨hxy.1, hxy.2 d s⟩ (.cons ⟨hxy'.1, hxy'.2 d s⟩ ?_))
      exact listRel_imp (fun _ _ h => ⟨h.1, h.2 d s⟩) hr
end

section
variable [CerberusImpl.ImplProfile]
variable (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
include hij

/-- **printf's conversion evaluator** at two fuels: the same, or the
smaller side's fuel error (as a kill or as the datum). -/
theorem print_eval_conv_aux_mono (ed td dr th) : ∀ (k k' : Nat), k ≤ k' → ∀ pe,
    LeP FuelDatum Eq (@print_eval_conv_aux_lemFuel i _ k ed td dr th pe)
      (@print_eval_conv_aux_lemFuel j _ k' ed td dr th pe) := by
  intro k
  induction k with
  | zero =>
    intro k' _ pe
    exact absorbs_le (fuel_absorbs fun s => ⟨s, rfl⟩) _
  | succ k ih =>
    intro k' hk pe
    obtain ⟨c', rfl⟩ : ∃ c', k' = c' + 1 := ⟨k' - 1, by omega⟩
    simp only [print_eval_conv_aux_lemFuel]
    by_cases hf : @eval_pexpr_aux2 i _ ed td (CerbLocation.other "Driver.print_eval_conv_aux") none
        dr.core_extern th.env (some dr.layout_state) dr.core_file pe = FuelErr
    · rw [hf]
      refine absorbs_le ?_ _
      exact fun s => .inl ⟨_, s, rfl, rfl⟩
    · rw [aux2_fuel i j hij _ _ _ _ _ _ _ _ _ hf]
      split
      · exact returnP (.inr rfl)
      · refine msum_monoP (fun _ => rfl) _ (listRel_map2 _ _ ?_ (listRel_refl (fun _ => rfl) _))
        rintro ⟨c, p⟩ _ rfl
        refine ⟨rfl, LeP.bindI i j hij (F := fun _ => False) (LeR.rfl' _).toP ?_ fun _ h => h.elim⟩
        rintro _ _ rfl
        exact ih c' (by omega) _
      · exact (LeR.rfl' _).toP
      · exact returnP (.inr rfl)
      · exact returnP (.inr rfl)
      · exact returnP (.inr rfl)

end

/-- printf's glue under the fuel datum: binds (payloads equal; the datum
passed on as the datum), equal discriminants, equal leaves. -/
macro "monoP" : tactic => `(tactic| repeat' (first
  | with_reducible exact (LeR.rfl' _).toP
  | (refine LeP.bindI (F := FuelDatum) (R := Eq) _ _ (by assumption) ?_ ?_ ?_)
  | (refine LeP.bindI (F := fun _ => False) (R := Eq) _ _ (by assumption) ?_ ?_ (fun _ h => h.elim))
  | (intro _ hv; cases hv; dsimp only; exact fun s => .inl ⟨_, _, rfl, rfl⟩)
  | (intro _ _ h; subst h)
  | split))

section
variable [CerberusImpl.ImplProfile] [CerbGlobal.Switches]
variable (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
include hij

theorem load_character_array_aux_mono (ed td loc ty) : ∀ (k k' : Nat), k ≤ k' → ∀ pv prec acc,
    LeR Eq (@load_character_array_aux_lemFuel i _ _ k ed td loc ty pv prec acc)
      (@load_character_array_aux_lemFuel j _ _ k' ed td loc ty pv prec acc) := by
  intro k
  induction k with
  | zero => intro _ _ _ _ _; exact leR_of_fuel fun s => ⟨s, rfl⟩
  | succ k ih =>
    intro k' hk pv prec acc
    obtain ⟨c', rfl⟩ : ∃ c', k' = c' + 1 := ⟨k' - 1, by omega⟩
    simp only [load_character_array_aux_lemFuel, lemSeq_eq]
    vest_simp i j
    split
    · exact LeR.rfl' _
    · refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
      intro _ _ h; subst h
      simp only [CerbMem.caseMemValue, CerbMem.caseIntegerValue]
      repeat' (first | exact LeR.rfl' _ | split)
      all_goals
        refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
        intro _ _ h; subst h
        exact ih c' (by omega) _ _ _

/-- The conversions' evaluator closures at two fuels. -/
abbrev ConvRel (ec ec' : ctype → CerbMem.MemValue → CerbMem.memM (Sum error (t0 value))) : Prop :=
  ∀ ty mv, LeP FuelDatum Eq (ec ty mv) (ec' ty mv)

theorem convert_mono (ed td loc) {ec ec'} (hec : ConvRel ec ec') (prec lm cs fl args) :
    LeP FuelDatum Eq (@convert i _ _ ed td loc ec prec lm cs fl args)
      (@convert j _ _ ed td loc ec' prec lm cs fl args) := by
  simp only [convert]
  vest_simp i j
  monoP
  all_goals first
    | exact hec _ _
    | exact (load_character_array_aux_mono i j hij _ _ _ _ _ _ hij _ _ _).toP
    | exact (LeR.rfl' _).toP

theorem load_star_argument_mono (ed td loc args) :
    LeP FuelDatum Eq (@load_star_argument i _ _ ed td loc args)
      (@load_star_argument j _ _ ed td loc args) := by
  simp only [load_star_argument]
  vest_simp i j
  monoP
  all_goals exact (LeR.rfl' _).toP

theorem printf_aux_mono (ed td loc) {ec ec'} (hec : ConvRel ec ec') :
    ∀ (fs : List format_) (acc args), LeP FuelDatum Eq (@printf_aux i _ _ ed td loc ec acc fs args)
      (@printf_aux j _ _ ed td loc ec' acc fs args)
  | [], _, _ => by simp only [printf_aux]; exact returnP (.inr rfl)
  | .F_text str :: fs, acc, args => by
    simp only [printf_aux]; exact printf_aux_mono ed td loc hec fs _ _
  | .F_conv cp :: fs, acc, args => by
    simp only [printf_aux, bind_defined]
    monoP
    all_goals first
      | exact load_star_argument_mono i j hij _ _ _ _
      | exact convert_mono i j hij _ _ _ hec _ _ _ _ _
      | exact printf_aux_mono ed td loc hec fs _ _
      | exact (LeR.rfl' _).toP

theorem store_chars_in_array_mono (ed td z) : ∀ (cs : List Char) (pv : CerbMem.PointerValue),
    LeR Eq (@store_chars_in_array i _ _ ed td z pv cs) (@store_chars_in_array j _ _ ed td z pv cs)
  | [], _ => by
    simp only [store_chars_in_array]
    vest_simp i j
    mono2
  | c :: cs, pv => by
    simp only [store_chars_in_array]
    vest_simp i j
    refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
    intro _ _ h; subst h
    refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
    · split <;> exact LeR.rfl' _
    · intro _ _ h; subst h
      exact store_chars_in_array_mono ed td z cs _

theorem printf_mono (ed td loc) {ec ec'} (hec : ConvRel ec ec') (fmt args) :
    LeP FuelDatum Eq (@printf i _ _ ed td loc ec fmt args) (@printf j _ _ ed td loc ec' fmt args) := by
  simp only [printf]
  split
  · exact printf_aux_mono i j hij ed td loc hec _ _ _
  · exact returnP (.inr rfl)

theorem vprintf_mono (ed td loc) {ec ec'} (hec : ConvRel ec ec') (fmt ap) :
    LeP FuelDatum Eq (@vprintf i _ _ ed td loc ec fmt ap) (@vprintf j _ _ ed td loc ec' fmt ap) := by
  simp only [vprintf]
  split
  · refine LeP.bindI (F := fun _ => False) (R := Eq) _ _ hij (LeR.rfl' _).toP ?_ (fun _ h => h.elim)
    intro _ _ h; subst h
    exact printf_aux_mono i j hij ed td loc hec _ _ _
  · exact returnP (.inr rfl)

theorem vsnprintf_mono (ed td loc) {ec ec'} (hec : ConvRel ec ec') (p n fmt ap) :
    LeP FuelDatum Eq (@vsnprintf i _ _ ed td loc ec p n fmt ap)
      (@vsnprintf j _ _ ed td loc ec' p n fmt ap) := by
  simp only [vsnprintf, bind_defined]
  monoP
  all_goals first
    | exact printf_aux_mono i j hij ed td loc hec _ _ _
    | exact (store_chars_in_array_mono i j hij _ _ _ _ _).toP
    | exact (LeR.rfl' _).toP

end

end FuelMono

section
variable [CerberusImpl.ImplProfile]

/-- **printf's conversion evaluator** at two fuels. -/
theorem printf_eval_conv_mono (i j : LemFuel) (hij : i.fuel ≤ j.fuel) (ed td dr th) :
    FuelMono.ConvRel (@printf_eval_conv i _ ed td dr th) (@printf_eval_conv j _ ed td dr th) := by
  intro ty mv
  simp only [printf_eval_conv, FuelMono.lemSeq_eq]
  exact FuelMono.print_eval_conv_aux_mono i j hij ed td dr th _ _ hij _

end
