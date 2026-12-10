import Unit.FuelMono.AgreeR
import Unit.FuelMono.Pmap

/-!
# Ambient-fuel monotonicity: one driver loop level

`drive_nonmemory_steps_aux2` is the driver's inner loop: for each runnable
thread, compute its pending steps (`step_ctx`, pure), advance the first
step that can advance (`advance_step`, in the monad), and repeat; a thread
with nothing to advance is parked in the accumulator with its steps. Its
counter starts at the ambient fuel and is spent one per round; at zero it
is the fuel kill.

**The step relation.** At two fuels, `step_ctx` gives the same steps except
for the actions inside them, which are closures over the evaluator and
agree (`AgreeF`: the larger one gives the smaller one's result unless that
was the fuel error). `StepRel` says exactly that, and is reflexive. It
decides nothing the driver looks at: `can_advance` reads only the
constructor and data fields (`can_advance_rel`).

**The loop** (`dns_mono`): monotone in the counter, in the ambient
instance, and in the accumulator (related maps), on two premises, proved
in their own modules:
- `StepCtxMono`: `step_ctx` at two fuels gives related step lists;
- `AdvanceMono`: `advance_step` is monotone on related steps.
This is how each level of the driver composes: a premise per callee
that reads the fuel, one induction over the counter.
-/

namespace FuelMono

open CerbND CerbND.FuelProof FuelMono.StepFuel FuelMono.EvFuel

set_option autoImplicit false

/-- Two requests that are the same but for a read-modify-write's update,
an evaluator call (`step_ctx`'s `SeqRMW` arm), which agrees. -/
inductive ReqRel : action_request2 thread_state → action_request2 thread_state → Prop where
  | refl (r : action_request2 thread_state) : ReqRel r r
  | rmw (ty : ctype) (ptr : CerbMem.PointerValue)
      {k k' : CerbMem.MemValue → core_runM CerbMem.MemValue} (h : ∀ mv, AgreeF (k mv) (k' mv))
      (mk : Nat → CerbMem.Footprint → CerbMem.MemValue → CerbMem.MemValue → thread_state) :
      ReqRel (SeqRMWRequest2 ty ptr k mk) (SeqRMWRequest2 ty ptr k' mk)

/-- Two steps that are the same but for their actions, which agree (a
request's up to `ReqRel`). -/
inductive StepRel : core_step2 → core_step2 → Prop where
  | refl (s : core_step2) : StepRel s s
  | ccall (t : thread_id) {m m' : core_runM thread_state} (h : AgreeF m m') :
      StepRel (Step_ccall2 t m) (Step_ccall2 t m')
  | runst (k : runstate_step_kind) {m m' : core_runM thread_state} (h : AgreeF m m') :
      StepRel (Step_with_runstate2 k m) (Step_with_runstate2 k m')
  | req (d : String) (l : CerbLocation.Loc) (t : thread_id) (u : Bool)
      {m m' : core_runM (action_request2 thread_state)} (h : AgreeR ReqRel m m') :
      StepRel (Step_action_request2 d l t u m) (Step_action_request2 d l t u m')
  | fs (t : thread_id) (th : thread_state) {m m' : core_runM fs_oper_or_done} (h : AgreeF m m') :
      StepRel (Step_fs2 t th m) (Step_fs2 t th m')

abbrev StepsRel : List core_step2 → List core_step2 → Prop := ListRel StepRel

/-- The loop's accumulator at two fuels. -/
abbrev AccRel : Fmap thread_id (List core_step2) → Fmap thread_id (List core_step2) → Prop :=
  FmapRel StepsRel

theorem stepsRel_refl (xs : List core_step2) : StepsRel xs xs := listRel_refl StepRel.refl xs

theorem can_advance_rel {s s' : core_step2} (h : StepRel s s') : can_advance s = can_advance s' := by
  cases h <;> rfl

/-- `find_can_advance` picks corresponding steps. -/
theorem find_rel : ∀ {xs ys : List core_step2}, StepsRel xs ys →
    (find_can_advance xs = none ∧ find_can_advance ys = none) ∨
      ∃ s s', find_can_advance xs = some s ∧ find_can_advance ys = some s' ∧ StepRel s s'
  | _, _, .nil => .inl ⟨rfl, rfl⟩
  | _, _, .cons (x := x) (y := y) hxy hr => by
    simp only [find_can_advance, ← can_advance_rel hxy]
    cases can_advance x with
    | true => exact .inr ⟨x, y, rfl, rfl, hxy⟩
    | false => exact find_rel hr

section
variable [CerberusImpl.ImplProfile] [CerbGlobal.Switches]

/-- `step_ctx` at two fuels: related steps. -/
def StepCtxMono (i j : LemFuel) (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition)) : Prop :=
  ∀ ms f ce tid p, StepsRel (@step_ctx i _ ed td ms f ce tid p) (@step_ctx j _ ed td ms f ce tid p)

/-- `advance_step`'s row: monotone on related steps. -/
def AdvanceMono (i j : LemFuel) (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition)) : Prop :=
  ∀ tid s s', StepRel s s' →
    LeR Eq (@advance_step i _ _ ed td tid s) (@advance_step j _ _ ed td tid s')

/-- **The non-memory loop is monotone** in its counter, the ambient
instance and its accumulator. -/
theorem dns_mono (i j : LemFuel) (hij : i.fuel ≤ j.fuel) (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition)) (hsc : StepCtxMono i j ed td)
    (hadv : AdvanceMono i j ed td) :
    ∀ k k', k ≤ k' → ∀ acc acc', AccRel acc acc' → ∀ xs : List Nat,
      LeR AccRel (@drive_nonmemory_steps_aux2_lemFuel i _ _ k ed td acc xs)
        (@drive_nonmemory_steps_aux2_lemFuel j _ _ k' ed td acc' xs) := by
  intro k
  induction k with
  | zero =>
    intro k' _ acc acc' _ xs
    exact leR_of_fuel fun s => ⟨s, rfl⟩
  | succ k ih =>
    intro k' hk acc acc' hacc xs
    obtain ⟨c', rfl⟩ : ∃ c', k' = c' + 1 := ⟨k' - 1, by omega⟩
    have hc : k ≤ c' := by omega
    cases xs with
    | nil => exact return_mono hacc
    | cons tid xs' =>
      simp only [drive_nonmemory_steps_aux2_lemFuel]
      refine LeR.bindI i j hij (R := StepsRel) (read_mono fun dr => hsc _ _ _ _ _) ?_
      intro steps steps' hst
      rcases find_rel hst with ⟨h₁, h₂⟩ | ⟨s, s', h₁, h₂, hss⟩
      · simp only [h₁, h₂]
        exact ih c' hc _ _ (fmapAdd_rel stepsRel_refl _ _ hst hacc) xs'
      · simp only [h₁, h₂]
        refine LeR.bindI i j hij (hadv tid s s' hss) ?_
        rintro w _ rfl
        exact ih c' hc _ _ hacc _

/-- The loop as the driver calls it, at the ambient fuel. -/
theorem dns_mono_amb (i j : LemFuel) (hij : i.fuel ≤ j.fuel) (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition)) (hsc : StepCtxMono i j ed td)
    (hadv : AdvanceMono i j ed td) {acc acc'} (hacc : AccRel acc acc') (xs : List Nat) :
    LeR AccRel (@drive_nonmemory_steps_aux2 i _ _ ed td acc xs)
      (@drive_nonmemory_steps_aux2 j _ _ ed td acc' xs) :=
  dns_mono i j hij ed td hsc hadv _ _ hij _ _ hacc xs

/-- `advance_step`'s evaluation arm: a runstate step's action, through
`liftCore_run` (the bridge), then bookkeeping that does not read the fuel. -/
theorem advance_runst_mono (i j : LemFuel) (hij : i.fuel ≤ j.fuel) (ed : Fmap sym integerType)
    (td : Fmap sym (CerbLocation.Loc × tag_definition)) (tid : thread_id) (k : runstate_step_kind)
    {m m' : core_runM thread_state} (h : AgreeF m m') :
    LeR Eq (@advance_step i _ _ ed td tid (Step_with_runstate2 k m))
      (@advance_step j _ _ ed td tid (Step_with_runstate2 k m')) := by
  simp only [advance_step]
  refine LeR.bindI i j hij (LeR.rfl' _) ?_
  rintro u _ rfl
  refine LeR.bindI i j hij (liftCore_run_mono i j hij h) ?_
  rintro th _ rfl
  exact LeR.bindI i j hij (LeR.rfl' _) fun _ _ _ => LeR.rfl' _

end

end FuelMono

/-- info: 'FuelMono.dns_mono' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.dns_mono

/-- info: 'FuelMono.advance_runst_mono' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.advance_runst_mono
