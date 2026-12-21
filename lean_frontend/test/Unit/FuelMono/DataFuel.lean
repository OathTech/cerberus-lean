import Unit.FuelMono.LiftND

/-!
# Ambient-fuel monotonicity with the fuel error as data

printf's conversions evaluate their arguments with the pure evaluator
(`print_eval_conv_aux`), whose fuel error comes back as **data**:
`Sum.inr (Error fuelLoc fuelMsg)`. It travels through printf's binds
(`bind_defined` passes it on) until `drive_fs_step` turns it into the kill
`Error0 fuelLoc fuelMsg`, the fuel kill. In between, the two fuels' trees
are not related by `LeR`: after the datum the smaller side just returns
it, while the larger side, whose evaluation finished, goes on printing.

`LeP F R` is `LeR R` with one more case: a completed node of the smaller
side whose payload satisfies `F` (is the fuel datum) may correspond to any
subtree (`ActP.fdata`), as a fuel-killed node may. It composes by bind
when the continuation maps an `F` payload to an `G` payload or to the fuel
kill (`bindP`, `Absorbs`), and with `G` false it is `LeR` again
(`LeP.toLeR`). `liftND` carries it (`liftNDP`).
-/

namespace FuelMono

open CerbND CerbND.FuelProof

set_option autoImplicit false

section
variable {a info err cs st : Type}

/-- `ActR` and the fuel datum. -/
inductive ActP (F : a → Prop) (R : a → a → Prop)
    (K : ndM a info err cs st → ndM a info err cs st → st → Prop) :
    nd_action a info err cs st × st → nd_action a info err cs st × st → Prop where
  | fuel (s : st) (rhs) : ActP F R K (NDkilled fuelExhaustedKill, s) rhs
  | fdata {v : a} (hv : F v) (s : st) (rhs) : ActP F R K (NDactive v, s) rhs
  | active {v w : a} (s : st) (h : R v w) : ActP F R K (NDactive v, s) (NDactive w, s)
  | killed (r : kill_reason err) (s : st) : ActP F R K (NDkilled r, s) (NDkilled r, s)
  | nd (i : info) (s : st) {xs ys}
      (h : ListRel (fun x y => x.1 = y.1 ∧ K x.2 y.2 s) xs ys) :
      ActP F R K (NDnd i xs, s) (NDnd i ys, s)
  | guard (i : info) (c : cs) (s : st) {x y} (h : K x y s) :
      ActP F R K (NDguard i c x, s) (NDguard i c y, s)
  | branch (i : info) (c : cs) (s : st) {x₁ y₁ x₂ y₂} (h₁ : K x₁ y₁ s) (h₂ : K x₂ y₂ s) :
      ActP F R K (NDbranch i c x₁ x₂, s) (NDbranch i c y₁ y₂, s)
  | step (i : info) (s : st) {xs ys}
      (h : ListRel (fun x y => x.1 = y.1 ∧ K x.2 y.2 s) xs ys) :
      ActP F R K (NDstep i xs, s) (NDstep i ys, s)

def RefP (F : a → Prop) (R : a → a → Prop) : Nat → ndM a info err cs st → ndM a info err cs st → st → Prop
  | 0, _, _, _ => True
  | n + 1, x, y, s => ActP F R (RefP F R n) (node x s) (node y s)

/-- **The tree relation with the fuel datum.** -/
def LeP (F : a → Prop) (R : a → a → Prop) (x y : ndM a info err cs st) : Prop :=
  ∀ d s, RefP F R d x y s

theorem refP_of_refR {F : a → Prop} {R : a → a → Prop} : ∀ (d : Nat) (x y : ndM a info err cs st) (s : st),
    RefR R d x y s → RefP F R d x y s := by
  intro d
  induction d with
  | zero => intro _ _ _ _; trivial
  | succ d ih =>
    intro x y s h
    change ActR R (RefR R d) (node x s) (node y s) at h
    change ActP F R (RefP F R d) (node x s) (node y s)
    generalize node x s = p at h ⊢
    generalize node y s = q at h ⊢
    cases h with
    | fuel u _ => exact .fuel u _
    | active u hv => exact .active u hv
    | killed r u => exact .killed r u
    | nd i u hl => exact .nd i u (listRel_imp (fun _ _ h => ⟨h.1, ih _ _ _ h.2⟩) hl)
    | guard i c u hc => exact .guard i c u (ih _ _ _ hc)
    | branch i c u h₁ h₂ => exact .branch i c u (ih _ _ _ h₁) (ih _ _ _ h₂)
    | step i u hl => exact .step i u (listRel_imp (fun _ _ h => ⟨h.1, ih _ _ _ h.2⟩) hl)

theorem LeR.toP {F : a → Prop} {R : a → a → Prop} {x y : ndM a info err cs st} (h : LeR R x y) :
    LeP F R x y := fun d s => refP_of_refR d x y s (h d s)

theorem refR_of_refP {R : a → a → Prop} : ∀ (d : Nat) (x y : ndM a info err cs st) (s : st),
    RefP (fun _ => False) R d x y s → RefR R d x y s := by
  intro d
  induction d with
  | zero => intro _ _ _ _; trivial
  | succ d ih =>
    intro x y s h
    change ActP (fun _ => False) R (RefP (fun _ => False) R d) (node x s) (node y s) at h
    change ActR R (RefR R d) (node x s) (node y s)
    generalize node x s = p at h ⊢
    generalize node y s = q at h ⊢
    cases h with
    | fuel u _ => exact .fuel u _
    | fdata hv => exact hv.elim
    | active u hv => exact .active u hv
    | killed r u => exact .killed r u
    | nd i u hl => exact .nd i u (listRel_imp (fun _ _ h => ⟨h.1, ih _ _ _ h.2⟩) hl)
    | guard i c u hc => exact .guard i c u (ih _ _ _ hc)
    | branch i c u h₁ h₂ => exact .branch i c u (ih _ _ _ h₁) (ih _ _ _ h₂)
    | step i u hl => exact .step i u (listRel_imp (fun _ _ h => ⟨h.1, ih _ _ _ h.2⟩) hl)

/-- With no fuel datum, the relation is `LeR`. -/
theorem LeP.toLeR {R : a → a → Prop} {x y : ndM a info err cs st} (h : LeP (fun _ => False) R x y) :
    LeR R x y := fun d s => refR_of_refP d x y s (h d s)

/-- A return of related payloads, or of the fuel datum. -/
theorem returnP {F : a → Prop} {R : a → a → Prop} {v w : a} (h : F v ∨ R v w) :
    LeP (info := info) (err := err) (cs := cs) (st := st) F R (nd_return v) (nd_return w) := by
  intro d s
  cases d with
  | zero => trivial
  | succ d =>
    rcases h with h | h
    · exact .fdata h s _
    · exact .active s h

/-- A computation that, from every state, is one completed node with the
fuel datum `G`, or the fuel kill: it may stand for anything. -/
def Absorbs (G : a → Prop) (m : ndM a info err cs st) : Prop :=
  ∀ s, (∃ v s', G v ∧ node m s = (NDactive v, s')) ∨ ∃ s', node m s = (NDkilled fuelExhaustedKill, s')

theorem absorbs_le {G : a → Prop} {R : a → a → Prop} {m : ndM a info err cs st} (h : Absorbs G m)
    (y : ndM a info err cs st) : LeP G R m y := by
  intro d s
  cases d with
  | zero => trivial
  | succ d =>
    change ActP G R (RefP G R d) (node m s) (node y s)
    rcases h s with ⟨v, s', hv, he⟩ | ⟨s', he⟩
    · rw [he]; exact .fdata hv s' _
    · rw [he]; exact .fuel s' _

end

section
variable {a b info err cs st : Type}

/-- **Bind with the fuel datum**: the continuations related on related
values, and an `F` payload mapped to a `G` payload or the fuel kill. -/
theorem bindP {F : a → Prop} {G : b → Prop} {R : a → a → Prop} {S : b → b → Prop}
    {f f' : a → ndM b info err cs st} (hf : ∀ v w, R v w → LeP G S (f v) (f' w))
    (hF : ∀ v, F v → Absorbs G (f v)) :
    ∀ (d bf bf' : Nat) (x x' : ndM a info err cs st) (s : st), bf ≤ bf' → RefP F R d x x' s →
      RefP G S d (nd_bind_lemFuel bf x f) (nd_bind_lemFuel bf' x' f') s := by
  intro d
  induction d with
  | zero => intro _ _ _ _ _ _ _; trivial
  | succ d ih =>
    intro bf bf' x x' s hb h
    cases bf with
    | zero => exact ActP.fuel s _
    | succ c =>
      obtain ⟨c', rfl⟩ : ∃ c', bf' = c' + 1 := ⟨bf' - 1, by omega⟩
      have hc : c ≤ c' := by omega
      cases x with | ND g =>
      cases x' with | ND g' =>
      change ActP F R (RefP F R d) (g s) (g' s) at h
      generalize hp : g s = p at h
      generalize hq : g' s = q at h
      cases h with
      | fuel u rhs =>
        simp only [RefP, nd_bind_lemFuel, node, hp]
        exact .fuel u _
      | fdata hv u rhs =>
        rename_i v
        simp only [RefP, nd_bind_lemFuel, node, hp]
        have hab := hF v hv u
        cases hfv : f v with | ND nx =>
        rw [hfv] at hab
        simp only [node] at hab
        rcases hab with ⟨v', s', hv', he⟩ | ⟨s', he⟩
        · dsimp only; rw [he]; exact .fdata hv' s' _
        · dsimp only; rw [he]; exact .fuel s' _
      | active u hvw =>
        rename_i v w
        have hk := hf v w hvw (d + 1) u
        cases hfv : f v with | ND next =>
        cases hfw : f' w with | ND next' =>
        simp only [RefP, node, hfv, hfw] at hk
        simp only [RefP, nd_bind_lemFuel, node, hp, hq, hfv, hfw]
        exact hk
      | killed r u =>
        simp only [RefP, nd_bind_lemFuel, node, hp, hq]
        exact .killed r u
      | nd i u hl =>
        simp only [RefP, nd_bind_lemFuel, node, hp, hq]
        refine .nd i u (listRel_map2 _ _ ?_ hl)
        rintro ⟨i₁, m₁⟩ ⟨i₂, m₂⟩ ⟨he, hm⟩
        exact ⟨he, ih c c' m₁ m₂ u hc hm⟩
      | guard i c₀ u hc₀ =>
        simp only [RefP, nd_bind_lemFuel, node, hp, hq]
        exact .guard i c₀ u (ih c c' _ _ u hc hc₀)
      | branch i c₀ u h₁ h₂ =>
        simp only [RefP, nd_bind_lemFuel, node, hp, hq]
        exact .branch i c₀ u (ih c c' _ _ u hc h₁) (ih c c' _ _ u hc h₂)
      | step i u hl =>
        simp only [RefP, nd_bind_lemFuel, node, hp, hq]
        refine .step i u (listRel_map2 _ _ ?_ hl)
        rintro ⟨i₁, m₁⟩ ⟨i₂, m₂⟩ ⟨he, hm⟩
        exact ⟨he, ih c c' m₁ m₂ u hc hm⟩

theorem LeP.bindI {F : a → Prop} {G : b → Prop} {R : a → a → Prop} {S : b → b → Prop}
    (i j : LemFuel) (hij : i.fuel ≤ j.fuel) {x x' : ndM a info err cs st}
    {f f' : a → ndM b info err cs st} (hx : LeP F R x x')
    (hf : ∀ v w, R v w → LeP G S (f v) (f' w)) (hF : ∀ v, F v → Absorbs G (f v)) :
    LeP G S (@nd_bind _ _ _ _ _ _ i x f) (@nd_bind _ _ _ _ _ _ j x' f') :=
  fun d s => bindP hf hF d _ _ x x' s hij (hx d s)

end

section
variable {a cs err1 err2 info1 info2 st1 st2 : Type}

theorem liftND_relP {F : a → Prop} {R : a → a → Prop} (get2 : st2 → st1) (put1 : st2 → st1 → st2)
    (li : info1 → info2) (le : err1 → err2) (hgp : ∀ s m, get2 (put1 s m) = m) :
    ∀ (d k k' : Nat), k ≤ k' → ∀ (x y : ndM a info1 err1 cs st1) (s : st2),
      RefP F R d x y (get2 s) →
      RefP F R d (liftND_lemFuel k get2 put1 li le x) (liftND_lemFuel k' get2 put1 li le y) s := by
  intro d
  induction d with
  | zero => intro _ _ _ _ _ _ _; trivial
  | succ d ih =>
    intro k k' hk x y s h
    cases k with
    | zero => exact ActP.fuel s _
    | succ c =>
      obtain ⟨c', rfl⟩ : ∃ c', k' = c' + 1 := ⟨k' - 1, by omega⟩
      have hc : c ≤ c' := by omega
      cases x with | ND m =>
      cases y with | ND m' =>
      change ActP F R (RefP F R d) (m (get2 s)) (m' (get2 s)) at h
      generalize hp : m (get2 s) = p at h
      generalize hq : m' (get2 s) = q at h
      -- the lifted node, from the inner node
      have hl : ∀ (n : Nat) (mm : st1 → nd_action a info1 err1 cs st1 × st1) (pp : _ × st1),
          mm (get2 s) = pp → node (liftND_lemFuel (n + 1) get2 put1 li le (ND mm)) s =
            (liftAction_lemFuel n get2 put1 li le pp.1, put1 s pp.2) := by
        intro n mm pp hm
        simp only [liftND_lemFuel, node, hm]
      change ActP F R (RefP F R d) (node (liftND_lemFuel (c + 1) get2 put1 li le (ND m)) s)
        (node (liftND_lemFuel (c' + 1) get2 put1 li le (ND m')) s)
      rw [hl c m p hp, hl c' m' q hq]
      cases c with
      | zero => exact ActP.fuel _ _
      | succ c₀ =>
        obtain ⟨c₀', rfl⟩ : ∃ c₀', c' = c₀' + 1 := ⟨c' - 1, by omega⟩
        cases h with
        | fuel u rhs =>
          simp only [liftAction_lemFuel]
          exact ActP.fuel _ _
        | fdata hv u rhs => exact .fdata hv _ _
        | active u hvw => exact .active _ hvw
        | killed r u => exact .killed _ _
        | nd i u hl' =>
          simp only [liftAction_lemFuel]
          refine .nd _ _ (listRel_map2 _ _ ?_ hl')
          rintro ⟨i₁, m₁⟩ ⟨i₂, m₂⟩ ⟨he, hm⟩
          simp only at he hm
          subst he
          exact ⟨rfl, ih _ _ (by omega) m₁ m₂ _ (by rw [hgp]; exact hm)⟩
        | guard i c₁ u hc₁ =>
          simp only [liftAction_lemFuel]
          exact .guard _ _ _ (ih _ _ (by omega) _ _ _ (by rw [hgp]; exact hc₁))
        | branch i c₁ u h₁ h₂ =>
          simp only [liftAction_lemFuel]
          exact .branch _ _ _ (ih _ _ (by omega) _ _ _ (by rw [hgp]; exact h₁))
            (ih _ _ (by omega) _ _ _ (by rw [hgp]; exact h₂))
        | step i u hl' =>
          simp only [liftAction_lemFuel]
          refine .step _ _ (listRel_map2 _ _ ?_ hl')
          rintro ⟨i₁, m₁⟩ ⟨i₂, m₂⟩ ⟨he, hm⟩
          simp only at he hm
          subst he
          exact ⟨rfl, ih _ _ (by omega) m₁ m₂ _ (by rw [hgp]; exact hm)⟩

end

theorem liftMemP {a : Type} {F : a → Prop} {R : a → a → Prop} (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
    {x y : ndM a String mem_error (mem_constraint CerbMem.IntegerValue) CerbMem.MemState}
    (h : LeP F R x y) : LeP F R (@liftMem a i x) (@liftMem a j y) :=
  fun d s => liftND_relP _ _ _ _ (fun _ _ => rfl) d _ _ hij x y s (h d _)

end FuelMono
