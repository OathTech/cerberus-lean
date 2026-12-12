import Unit.FuelMono.Printf
import Unit.FuelMono.StepCtx

namespace FuelMono

open CerbND CerbND.FuelProof FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false
set_option linter.unusedSectionVars false

/-- `mono2` with the memory rows. -/
macro "mono3" : tactic => `(tactic| repeat' (first
  | with_reducible exact LeR.rfl' _
  | (apply liftMem_mono <;> try assumption)
  | (apply validForDerefPtrval_mono <;> assumption)
  | (apply memcpyM_mono <;> assumption)
  | (apply memcmpM_mono <;> assumption)
  | (apply getBytes_mono <;> assumption)
  | (apply reallocM_mono <;> assumption)
  | (apply allocateRegion_mono <;> assumption)
  | (apply allocateObject_mono <;> assumption)
  | (refine LeR.bindI (R := Eq) _ _ (by assumption) ?_ ?_)
  | (intro _ _ h; subst h)
  | split))

section
variable {α β : Type}

theorem bindingsAux_rel {R : β → β → Prop} :
    ∀ {m m' : Pmap α β}, PmapRel R m m' → ∀ {acc acc' : List (α × β)},
      ListRel (fun p q => p.1 = q.1 ∧ R p.2 q.2) acc acc' →
      ListRel (fun p q => p.1 = q.1 ∧ R p.2 q.2) (Pmap.bindingsAux acc m) (Pmap.bindingsAux acc' m')
  | _, _, .empty, _, _, h => by simp only [Pmap.bindingsAux]; exact h
  | _, _, .node x hgt hl hd hr, _, _, h => by
    simp only [Pmap.bindingsAux]
    exact bindingsAux_rel hl (.cons ⟨rfl, hd⟩ (bindingsAux_rel hr h))

/-- The elements of related maps. -/
theorem fmapElements_rel {R : β → β → Prop} {m m' : Fmap α β} (h : FmapRel R m m') :
    ListRel (fun p q => p.1 = q.1 ∧ R p.2 q.2) (fmapElements m) (fmapElements m') := by
  cases h with
  | empty => exact .nil
  | mk c hm => exact bindingsAux_rel hm .nil
end

/-- A thread's picked step, at two fuels. -/
def TidStep : Nat × Option core_step2 → Nat × Option core_step2 → Prop
  | (t, some a), (t', some b) => t = t' ∧ StepRel a b
  | (t, none), (t', none) => t = t'
  | _, _ => False

theorem tidStep_refl : ∀ p, TidStep p p
  | (_, some a) => ⟨rfl, .refl a⟩
  | (_, none) => rfl

theorem blocked_rel {s s' : core_step2} (h : StepRel s s') :
    (s == Step_blocked2) = (s' == Step_blocked2) := by
  cases h <;> rfl

theorem listRel_filter {α : Type} {R : α → α → Prop} {p : α → Bool} (hp : ∀ x y, R x y → p x = p y) :
    ∀ {xs ys : List α}, ListRel R xs ys → ListRel R (xs.filter p) (ys.filter p)
  | _, _, .nil => .nil
  | _, _, .cons (x := x) (y := y) hxy hr => by
    simp only [List.filter_cons, hp x y hxy]
    split
    · exact .cons hxy (listRel_filter hp hr)
    · exact listRel_filter hp hr

theorem listRel_length {α β : Type} {R : α → β → Prop} {xs ys} (h : ListRel R xs ys) :
    xs.length = ys.length := by
  induction h with
  | nil => rfl
  | cons _ _ ih => simp [ih]

section
variable [CerberusImpl.ImplProfile] [CerbGlobal.Switches]
variable (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
include hij

theorem perform_memop_request2_mono (ed td loc mo cvals tid mk) :
    LeR Eq (@perform_memop_request2 i _ _ ed td loc mo cvals tid mk)
      (@perform_memop_request2 j _ _ ed td loc mo cvals tid mk) := by
  simp only [perform_memop_request2]
  try vest_simp i j
  mono3

theorem action_request_sequential2_mono (ed td loc tid aid) {r r' : action_request2 thread_state}
    (h : ReqRel r r') :
    LeR Eq (@action_request_sequential2 i _ _ ed td loc tid aid r)
      (@action_request_sequential2 j _ _ ed td loc tid aid r') := by
  cases h with
  | refl r =>
    simp only [action_request_sequential2]
    try vest_simp i j
    mono3
  | rmw ty ptr hk mk =>
    simp only [action_request_sequential2]
    refine LeR.bindI (R := Eq) _ _ hij (liftMem_mono i j hij (LeR.rfl' _)) ?_
    intro _ _ h; subst h
    refine LeR.bindI (R := Eq) _ _ hij (liftCore_run_mono i j hij (hk _)) ?_
    intro _ _ h; subst h
    try vest_simp i j
    mono3

theorem perform_action_request2_mono (ed td wc loc tid) {r r' : action_request2 thread_state}
    (h : ReqRel r r') :
    LeR Eq (@perform_action_request2 i _ _ ed td wc loc tid r)
      (@perform_action_request2 j _ _ ed td wc loc tid r') := by
  simp only [perform_action_request2, lemSeq_eq]
  split
  · exact LeR.rfl' _
  · refine LeR.bindI (R := Eq) _ _ hij (liftCore_run_mono i j hij (agreeF_refl _)) ?_
    intro _ _ h; subst h
    exact action_request_sequential2_mono i j hij ed td loc tid _ h

theorem advance_req_mono (ed td tid d l t u) {m m' : core_runM (action_request2 thread_state)}
    (hm : AgreeR ReqRel m m') :
    LeR Eq (@advance_step i _ _ ed td tid (Step_action_request2 d l t u m))
      (@advance_step j _ _ ed td tid (Step_action_request2 d l t u m')) := by
  simp only [advance_step]
  refine LeR.bindI (R := Eq) _ _ hij ?_ (fun _ _ _ => LeR.rfl' _)
  split
  · exact LeR.rfl' _
  · exact LeR.bindI _ _ hij (liftCore_run_monoR ReqRel.refl i j hij hm)
      fun _ _ h => perform_action_request2_mono i j hij ed td _ _ _ h

/-- **`advance_step` is monotone on related steps** -/
theorem advanceMono (ed td) : AdvanceMono i j ed td := by
  intro tid s s' h
  cases h with
  | refl s =>
    cases s
    case Step_action_request2 d l t u m =>
      exact advance_req_mono i j hij ed td tid d l t u (AgreeF.agreeR (agreeF_refl _))
    case Step_with_runstate2 k m => exact advance_runst_mono i j hij ed td tid k (agreeF_refl _)
    case Step_memop_request2 =>
      simp only [advance_step]
      refine LeR.bindI (R := Eq) _ _ hij ?_ (fun _ _ _ => LeR.rfl' _)
      split
      · exact LeR.rfl' _
      · exact perform_memop_request2_mono i j hij _ _ _ _ _ _ _
    all_goals simp only [advance_step]
    all_goals try vest_simp i j
    all_goals try mono3
  | ccall t hm => exact LeR.rfl' _
  | runst k hm => exact advance_runst_mono i j hij ed td tid k hm
  | req d l t u hm => exact advance_req_mono i j hij ed td tid d l t u hm
  | fs t th hm => exact LeR.rfl' _

theorem drive_fs_step_mono (ed td tid th dr op) :
    LeR Eq (@drive_fs_step i _ _ ed td tid th dr op) (@drive_fs_step j _ _ ed td tid th dr op) := by
  unfold drive_fs_step
  extract_lets alignof tsi tsp tsv up1 se r3 sb sbt uso use dom ss s1 l1 dc um sd s1' l1' sint uint
    ushort sll ull sst se' r3' sb' sbt' um' sd' sst'
  have hse : ∀ e, LeR Eq (se e) (se' e) := by
    intro e; simp only [se, se']; vest_simp i j; exact liftMem_mono i j hij (LeR.rfl' _)
  clear_value se se'
  have hr3 : ∀ x, LeR Eq (r3 x) (r3' x) := by
    intro x; simp only [r3, r3']; mono3; all_goals first | exact store_chars_in_array_mono i j hij _ _ _ _ _ | exact hse _
  clear_value r3 r3'
  have hsb : ∀ x y, LeR Eq (sb x y) (sb' x y) := by
    intro x y; simp only [sb, sb']; try vest_simp i j
    mono3; all_goals first | exact store_chars_in_array_mono i j hij _ _ _ _ _ | exact hse _ | exact hr3 _
  clear_value sb sb'
  have hsbt : ∀ x y z, LeR Eq (sbt x y z) (sbt' x y z) := by
    intro x y z; simp only [sbt, sbt']; try vest_simp i j
    mono3; all_goals first | exact store_chars_in_array_mono i j hij _ _ _ _ _ | exact hse _ | exact hr3 _ | exact hsb _ _
  clear_value sbt sbt'
  have hum : ∀ x, LeR Eq (um x) (um' x) := by
    intro x; simp only [um, um']; try vest_simp i j
    refine LeR.bindI (R := Eq) _ _ hij (allocateObject_mono i j hij _ _ _ _ _ _ _ _) ?_
    intro _ _ h; subst h
    exact LeR.bindI (R := Eq) _ _ hij (store_chars_in_array_mono i j hij _ _ _ _ _) fun _ _ _ => LeR.rfl' _
  clear_value um um'
  have hsd : ∀ x, LeR Eq (sd x) (sd' x) := by
    intro x; simp only [sd, sd']; try vest_simp i j
    mono3; all_goals first | exact store_chars_in_array_mono i j hij _ _ _ _ _ | exact hse _ | exact hr3 _ | exact hsb _ _ | exact hsbt _ _ _ | exact hum _
  clear_value sd sd'
  have hst : ∀ x y, LeR Eq (sst x y) (sst' x y) := by
    intro x y; simp only [sst, sst']; try vest_simp i j
    mono3; all_goals first | exact store_chars_in_array_mono i j hij _ _ _ _ _ | exact hse _ | exact hr3 _ | exact hsb _ _ | exact hsbt _ _ _ | exact hum _ | exact hsd _
  clear_value sst sst'
  cases op
  case FS_PRINTF | FS_VPRINTF | FS_VSNPRINTF =>
    dsimp -zeta only
    refine (LeP.bindI (F := FuelDatum) (G := fun _ => False) (R := Eq) _ _ hij
      (liftMemP i j hij ?_) ?_ ?_).toLeR
    · first
        | exact printf_mono i j hij _ _ _ (printf_eval_conv_mono i j hij _ _ _ _) _ _
        | exact vprintf_mono i j hij _ _ _ (printf_eval_conv_mono i j hij _ _ _ _) _ _
        | exact vsnprintf_mono i j hij _ _ _ (printf_eval_conv_mono i j hij _ _ _ _) _ _ _ _
    · intro _ _ h; subst h
      apply LeR.toP
      mono3
      all_goals first | exact hr3 _ | exact LeR.rfl' _
    · intro _ hv; cases hv
      exact fun s => .inr ⟨s, rfl⟩
  all_goals dsimp -zeta only
  all_goals try vest_simp i j
  all_goals mono3
  all_goals first | exact store_chars_in_array_mono i j hij _ _ _ _ _ | exact hse _ | exact hr3 _ | exact hsb _ _ | exact hsbt _ _ _ | exact hum _ | exact hsd _ | exact hst _ _

theorem process_core_step2_mono (ed td wc) {k k' : Bool → ndM Unit step_kind driver_error
      (mem_constraint CerbMem.IntegerValue) driver_state} (hk : ∀ b, LeR Eq (k b) (k' b))
    {s s' : core_step2} (h : StepRel s s') :
    LeR Eq (@process_core_step2 i _ _ ed td wc k s) (@process_core_step2 j _ _ ed td wc k' s') := by
  have req : ∀ d l t u {m m'}, AgreeR ReqRel m m' →
      LeR Eq (@process_core_step2 i _ _ ed td wc k (Step_action_request2 d l t u m))
        (@process_core_step2 j _ _ ed td wc k' (Step_action_request2 d l t u m')) := by
    intro d l t u m m' hm
    simp only [process_core_step2]
    refine LeR.bindI _ _ hij (liftCore_run_monoR ReqRel.refl i j hij hm) ?_
    intro _ _ hr
    exact LeR.bindI (R := Eq) _ _ hij (perform_action_request2_mono i j hij ed td _ _ _ hr)
      fun _ _ _ => hk _
  have ccall : ∀ t {m m'}, AgreeF m m' →
      LeR Eq (@process_core_step2 i _ _ ed td wc k (Step_ccall2 t m))
        (@process_core_step2 j _ _ ed td wc k' (Step_ccall2 t m')) := by
    intro t m m' hm
    simp only [process_core_step2]
    refine LeR.bindI (R := Eq) _ _ hij (liftCore_run_mono i j hij hm) ?_
    intro _ _ h; subst h
    exact LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) fun _ _ _ => hk _
  have fs : ∀ t th {m m'}, AgreeF m m' →
      LeR Eq (@process_core_step2 i _ _ ed td wc k (Step_fs2 t th m))
        (@process_core_step2 j _ _ ed td wc k' (Step_fs2 t th m')) := by
    intro t th m m' hm
    simp only [process_core_step2]
    refine LeR.bindI (R := Eq) _ _ hij (liftCore_run_mono i j hij hm) ?_
    intro _ _ h; subst h
    split
    · exact LeR.rfl' _
    · refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
      intro _ _ h; subst h
      exact LeR.bindI (R := Eq) _ _ hij (drive_fs_step_mono i j hij _ _ _ _ _ _) fun _ _ _ => hk _
  cases h with
  | ccall t hm => exact ccall t hm
  | req d l t u hm => exact req d l t u hm
  | fs t th hm => exact fs t th hm
  | runst kd hm => simp only [process_core_step2]; exact LeR.rfl' _
  | refl s =>
    cases s
    case Step_ccall2 t m => exact ccall t (agreeF_refl _)
    case Step_action_request2 d l t u m => exact req d l t u (AgreeF.agreeR (agreeF_refl _))
    case Step_fs2 t th m => exact fs t th (agreeF_refl _)
    case Step_memop_request2 =>
      simp only [process_core_step2]
      exact LeR.bindI (R := Eq) _ _ hij (perform_memop_request2_mono i j hij _ _ _ _ _ _ _)
        fun _ _ _ => hk _
    case Step_done2 cv =>
      simp only [process_core_step2]
      refine LeR.bindI (R := Eq) _ _ hij (LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _)
        fun _ _ _ => LeR.rfl' _) ?_
      intro _ _ h; subst h
      split
      · split
        · exact LeR.rfl' _
        · exact LeR.rfl' _
      · refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
        · split
          · apply liftMem_mono i j hij
            refine LeR.bindI (R := Eq) _ _ hij (allocateObject_mono i j hij _ _ _ _ _ _ _ _) ?_
            intro _ _ h; subst h
            vest_simp i j
            exact LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) fun _ _ _ => LeR.rfl' _
          · exact LeR.rfl' _
        · intro _ _ h; subst h
          exact LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) fun _ _ _ => hk _
    all_goals simp only [process_core_step2]; exact LeR.rfl' _

/-- **`new_drive_core_threads`**: each thread's picked step, related. -/
theorem new_drive_core_threads_mono (ed td) :
    LeR (ListRel TidStep) (@new_drive_core_threads i _ _ ed td ()) (@new_drive_core_threads j _ _ ed td ()) := by
  simp only [new_drive_core_threads, lemSeq_eq]
  refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
  intro _ _ h; subst h
  refine LeR.bindI _ _ hij (dns_mono_amb i j hij ed td (stepCtxMono i j hij ed td) (advanceMono i j hij ed td)
    (FmapRel.refl stepsRel_refl _) _) ?_
  intro m m' hm
  refine nd_mapM_mono i j hij ?_ (fmapElements_rel hm)
  rintro ⟨t, ss⟩ ⟨t', ss'⟩ ⟨ht, hss⟩
  simp only at ht hss
  subst ht
  refine LeR.bindI _ _ hij (pick_mono StepRel.refl _ hss) ?_
  intro a b hab
  exact return_mono ⟨rfl, hab⟩

/-- **The driver's outer loop is monotone** in its counter and the ambient
instance. -/
theorem driver2_mono (ed td) : ∀ (k k' : Nat), k ≤ k' → ∀ wc,
    LeR Eq (@driver2_lemFuel i _ _ k ed td wc) (@driver2_lemFuel j _ _ k' ed td wc) := by
  intro k
  induction k with
  | zero => intro _ _ _; exact leR_of_fuel fun s => ⟨s, rfl⟩
  | succ k ih =>
    intro k' hk wc
    obtain ⟨c', rfl⟩ : ∃ c', k' = c' + 1 := ⟨k' - 1, by omega⟩
    have hk' : ∀ b, LeR Eq (@driver2_lemFuel i _ _ k ed td b) (@driver2_lemFuel j _ _ c' ed td b) :=
      fun b => ih c' (by omega) b
    simp only [driver2_lemFuel, lemSeq_eq]
    refine LeR.bindI _ _ hij (new_drive_core_threads_mono i j hij ed td) ?_
    intro ts ts' hts
    refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
    intro _ _ h; subst h
    split
    · refine bindExhaustive_mono i j hij (pick_mono tidStep_refl _ hts) ?_
      rintro ⟨t, _ | a⟩ ⟨t', _ | b⟩ hab <;> simp only [TidStep] at hab
      · exact LeR.rfl' _
      · exact process_core_step2_mono i j hij ed td wc hk' hab.2
    · have hf := listRel_filter (p := fun (p : Nat × Option core_step2) => match p with
        | (_, so) => !(Lem_Maybe.maybeEqualBy (fun x y => x == y) so (some Step_blocked2))) ?_ hts
      refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
      · rw [listRel_length hf]
        exact LeR.rfl' _
      · intro _ _ h; subst h
        refine LeR.bindI _ _ hij (pick_mono tidStep_refl _ hf) ?_
        rintro ⟨t, _ | a⟩ ⟨t', _ | b⟩ hab <;> simp only [TidStep] at hab
        · exact LeR.rfl' _
        · exact process_core_step2_mono i j hij ed td wc hk' hab.2
      · rintro ⟨t, _ | a⟩ ⟨t', _ | b⟩ hab <;> simp only [TidStep] at hab
        · rfl
        · obtain ⟨rfl, hab⟩ := hab
          simp only [Lem_Maybe.maybeEqualBy, blocked_rel hab]

theorem driver2_amb (ed td wc) :
    LeR Eq (@driver2 i _ _ ed td wc) (@driver2 j _ _ ed td wc) := by
  simp only [driver2]
  exact driver2_mono i j hij ed td _ _ hij wc

theorem driver_globals_mono (ed td wc f) :
    LeR Eq (@driver_globals i _ _ ed td wc f) (@driver_globals j _ _ ed td wc f) := by
  simp only [driver_globals, driver_spawn_thread, get_thread_states, lemSeq_eq]
  refine LeR.bindI (R := Eq) _ _ hij ?_ ?_
  · mono3
  intro _ _ h; subst h
  refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
  intro _ _ h; subst h
  refine LeR.bindI (R := Eq) _ _ hij ?_ (fun _ _ _ => LeR.rfl' _)
  refine nd_mapM__mono (R := Eq) i j hij ?_ (listRel_refl (R := Eq) (fun _ => rfl) _)
  rintro _ _ rfl
  mono3
  all_goals exact driver2_amb i j hij _ _ _

omit hij in
theorem hack_inst (a b : LemFuel) :
    ∀ (k : Nat) (ed td ce env ms f sm pe), @hack_lemFuel a _ k ed td ce env ms f sm pe =
      @hack_lemFuel b _ k ed td ce env ms f sm pe
  | 0, _, _, _, _, _, _, _, _ => rfl
  | k + 1, ed, td, ce, env, ms, f, sm, pe => by
    simp only [hack_lemFuel, lemSeq_eq, stepEval_inst a b]
    split
    · split
      · rfl
      · exact hack_inst a b k _ _ _ _ _ _ _ _
    · rfl

omit hij in
theorem finalize_inst (a b : LemFuel) :
    @finalize a = @finalize b := by
  funext ip ed td d dr
  simp only [finalize, hack]
  split
  · rw [hack_inst a b]
  · rfl

/-- **`CerbCall.driveCall` is monotone** in the ambient fuel: the driver's `--call`
entry (a named function on given argument values), for every program, function and
arguments. -/
theorem driveCall_mono (ed td dg f fname args) :
    LeR Eq (@CerbCall.driveCall i _ _ ed td dg f fname args)
      (@CerbCall.driveCall j _ _ ed td dg f fname args) := by
  simp only [CerbCall.driveCall, CerbCall.allocErrno, CerbCall.callFinish, get_thread_states]
  refine LeR.bindI (R := Eq) _ _ hij (driver_globals_mono i j hij _ _ _ _) ?_
  intro _ _ h; subst h
  vest_simp i j
  rw [finalize_inst i j]
  mono3
  all_goals exact driver2_amb i j hij _ _ _

end
end FuelMono
