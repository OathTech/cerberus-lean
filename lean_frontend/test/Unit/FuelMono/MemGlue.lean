import Unit.FuelMono.Vest

namespace FuelMono

open CerbND CerbND.FuelProof

set_option autoImplicit false
set_option linter.unusedSectionVars false

/-- Monotonicity of glue: binds (payloads equal), `liftMem`, equal
discriminants, equal leaves. -/
macro "mono2" : tactic => `(tactic| repeat' (first
  | exact LeR.rfl' _
  | (apply liftMem_mono <;> try assumption)
  | (refine LeR.bindI (R := Eq) _ _ (by assumption) ?_ ?_)
  | (intro _ _ h; subst h)
  | split))

/-- A node of related trees, as the relation's next layer. -/
theorem actR_of_leR {a info err cs st : Type} {R : a → a → Prop} {x y : ndM a info err cs st}
    (h : LeR R x y) (d : Nat) (s : st) : ActR R (RefR R d) (node x s) (node y s) := h (d + 1) s

/-- The relation's next layer of equal nodes. -/
theorem actR_eq {a info err cs st : Type} (d : Nat) (p : nd_action a info err cs st × st) :
    ActR Eq (RefR Eq d) p p :=
  actR_refl (fun _ => rfl) (fun x s => refR_refl (fun _ => rfl) d x s) p

/-- Two `ND` values split out of related trees: their nodes are related. -/
theorem actR_of_eq {a info err cs st : Type} {R : a → a → Prop} {x y : ndM a info err cs st}
    {f g : st → nd_action a info err cs st × st} (hx : x = ND f) (hy : y = ND g) (h : LeR R x y)
    (d : Nat) (s : st) : ActR R (RefR R d) (f s) (g s) := by
  have := h (d + 1) s
  subst hx hy
  exact this

section
variable [CerberusImpl.ImplProfile] [CerbGlobal.Switches]
variable (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
include hij

theorem getBytes_mono (ed td loc) : ∀ (k : Nat) (pv : CerbMem.PointerValue) (acc : List Int),
    LeR Eq (@CerbMem.memcmpM.getBytes i _ _ ed td loc pv acc k)
      (@CerbMem.memcmpM.getBytes j _ _ ed td loc pv acc k)
  | 0, _, _ => LeR.rfl' _
  | k + 1, pv, acc => by
    simp only [CerbMem.memcmpM.getBytes]
    refine LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) ?_
    intro _ _ h; subst h
    split
    · exact LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) fun _ _ h => h ▸ getBytes_mono ed td loc k _ _
    · exact LeR.rfl' _

theorem memcpy_aux_mono (ed td loc dst src) : ∀ (k : Nat) (n : Int),
    LeR Eq (@CerbMem.memcpyM.aux i _ _ ed td loc dst src k n)
      (@CerbMem.memcpyM.aux j _ _ ed td loc dst src k n)
  | 0, _ => LeR.rfl' _
  | k + 1, n => by
    simp only [CerbMem.memcpyM.aux]
    mono2
    exact memcpy_aux_mono ed td loc dst src k _

theorem memcpyM_mono (ed td loc dst src sz) :
    LeR Eq (@CerbMem.memcpyM i _ _ ed td loc dst src sz) (@CerbMem.memcpyM j _ _ ed td loc dst src sz) := by
  simp only [CerbMem.memcpyM]
  split
  · exact LeR.rfl' _
  · exact memcpy_aux_mono i j hij ed td loc dst src _ _

theorem memcmpM_mono (ed td loc p1 p2 sz) :
    LeR Eq (@CerbMem.memcmpM i _ _ ed td loc p1 p2 sz) (@CerbMem.memcmpM j _ _ ed td loc p1 p2 sz) := by
  simp only [CerbMem.memcmpM]
  exact LeR.bindI (R := Eq) _ _ hij (getBytes_mono i j hij ed td loc _ _ _) fun _ _ h => h ▸
    LeR.bindI (R := Eq) _ _ hij (getBytes_mono i j hij ed td loc _ _ _) fun _ _ h => h ▸ LeR.rfl' _

theorem validForDerefPtrval_mono (ed td ty pv) :
    LeR Eq (@CerbMem.validForDerefPtrval i ed td ty pv) (@CerbMem.validForDerefPtrval j ed td ty pv) := by
  have hw : @CerbMem.isWellAlignedPtrval i = @CerbMem.isWellAlignedPtrval j := rfl
  intro d st
  cases d with
  | zero => trivial
  | succ d =>
    rcases pv with ⟨prov, base⟩
    cases prov <;> cases base <;> simp only [RefR, node, CerbMem.validForDerefPtrval, hw] <;>
      try exact actR_eq d _
    split
    rename_i f heq
    split
    rename_i g heq'
    refine actR_of_eq heq heq' ?_ d st
    split
    · exact LeR.rfl' _
    · exact LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) (fun _ _ h => h ▸ LeR.rfl' _)

theorem reallocM_mono (ed td loc tid al ptr sz) :
    LeR Eq (@CerbMem.reallocM i _ _ ed td loc tid al ptr sz)
      (@CerbMem.reallocM j _ _ ed td loc tid al ptr sz) := by
  rcases ptr with ⟨prov, base⟩
  cases prov <;> cases base
  all_goals try (simp only [CerbMem.reallocM]; first
    | exact allocateRegion_mono i j hij _ _ _ _
    | exact LeR.rfl' _)
  intro d st
  cases d with
  | zero => trivial
  | succ d =>
    simp only [RefR, node, CerbMem.reallocM]
    repeat' (first | exact actR_eq d _ | split)
    all_goals
      rename_i f heq _ g heq'
      refine actR_of_eq heq heq' ?_ d st
      refine LeR.bindI (R := Eq) _ _ hij (allocateRegion_mono i j hij _ _ _ _) ?_
      intro _ _ h; subst h
      refine LeR.bindI (R := Eq) _ _ hij (memcpyM_mono i j hij _ _ _ _ _ _) ?_
      intro _ _ h; subst h
      exact LeR.bindI (R := Eq) _ _ hij (LeR.rfl' _) fun _ _ _ => LeR.rfl' _

end
end FuelMono
