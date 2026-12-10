import CerbNDFuelProofs

/-!
# Ambient-fuel monotonicity, the tree layer

More ambient fuel never loses a completed result. The driver's computations are values of the
nondeterminism monad `ndM`, built under an ambient fuel; the claim is
stated on them as trees.

**The relation.** `LeR R x y`: `y` is `x` with some fuel-killed nodes
replaced by arbitrary subtrees, and the payloads of completed nodes related
by `R`. Every other node keeps its kind, its info, its state and its
children, in order. With `R = Eq` it is `CerbNDFuelProofs`'s `FuelProof.Refines` at
every depth (`refR_eq_refines`), whose runner theorem (`run_refines`)
gives `ResultsRefine` of the result lists: the completed results in order,
each fuel kill replaced by a block. So a completed result at a fuel is a
result at every larger one (`run_mem`).

**Why a payload relation.** Inside the driver, payloads are not always
plain data: the non-memory loop returns the threads' pending steps, whose
actions are closures over the evaluator, and the evaluator at a larger fuel
agrees with the smaller one only where the smaller did not run out
(`FuelMono.StepFuel.AgreeF`). `Refines` compares payloads by
equality; `LeR` takes the relation as a parameter, and the driver's top
level uses `Eq`.

**What composes.** `nd_bind` at counters `b ≤ b'` (the ambient fuel, at two
instances), with related operands and continuations related on related
values (`bind_mono`). This is the one combinator through which most of the
readers of the ambient fuel reachable from `drive` reach it.
-/

namespace FuelMono

open CerbND CerbND.FuelProof

set_option autoImplicit false

section
variable {a info err cs st : Type}

/-- One layer of the relation: a fuel kill on the left may become anything;
completed payloads are related by `R`; every other node is matched exactly,
its children (run from the node's state) related by `K`. -/
inductive ActR (R : a → a → Prop) (K : ndM a info err cs st → ndM a info err cs st → st → Prop) :
    nd_action a info err cs st × st → nd_action a info err cs st × st → Prop where
  | fuel (s : st) (rhs) : ActR R K (NDkilled fuelExhaustedKill, s) rhs
  | active {v w : a} (s : st) (h : R v w) : ActR R K (NDactive v, s) (NDactive w, s)
  | killed (r : kill_reason err) (s : st) : ActR R K (NDkilled r, s) (NDkilled r, s)
  | nd (i : info) (s : st) {xs ys}
      (h : ListRel (fun x y => x.1 = y.1 ∧ K x.2 y.2 s) xs ys) :
      ActR R K (NDnd i xs, s) (NDnd i ys, s)
  | guard (i : info) (c : cs) (s : st) {x y} (h : K x y s) :
      ActR R K (NDguard i c x, s) (NDguard i c y, s)
  | branch (i : info) (c : cs) (s : st) {x₁ y₁ x₂ y₂} (h₁ : K x₁ y₁ s) (h₂ : K x₂ y₂ s) :
      ActR R K (NDbranch i c x₁ x₂, s) (NDbranch i c y₁ y₂, s)
  | step (i : info) (s : st) {xs ys}
      (h : ListRel (fun x y => x.1 = y.1 ∧ K x.2 y.2 s) xs ys) :
      ActR R K (NDstep i xs, s) (NDstep i ys, s)

/-- The relation to a finite depth. -/
def RefR (R : a → a → Prop) : Nat → ndM a info err cs st → ndM a info err cs st → st → Prop
  | 0, _, _, _ => True
  | n + 1, x, y, s => ActR R (RefR R n) (node x s) (node y s)

/-- **The tree relation**: at every depth and from every state. -/
def LeR (R : a → a → Prop) (x y : ndM a info err cs st) : Prop := ∀ d s, RefR R d x y s

theorem listRel_imp {α β : Type} {R S : α → β → Prop} (h : ∀ x y, R x y → S x y) {xs ys}
    (hr : ListRel R xs ys) : ListRel S xs ys := by
  induction hr with
  | nil => exact .nil
  | cons hxy _ ih => exact .cons (h _ _ hxy) ih

theorem listRel_map2 {α β γ δ : Type} {R : α → β → Prop} {S : γ → δ → Prop} (f : α → γ)
    (g : β → δ) (h : ∀ x y, R x y → S (f x) (g y)) {xs ys} (hr : ListRel R xs ys) :
    ListRel S (xs.map f) (ys.map g) := by
  induction hr with
  | nil => exact .nil
  | cons hxy _ ih => exact .cons (h _ _ hxy) ih

theorem listRel_refl {α : Type} {R : α → α → Prop} (h : ∀ x, R x x) (xs : List α) :
    ListRel R xs xs := by
  induction xs with
  | nil => exact .nil
  | cons x _ ih => exact .cons (h x) ih

/-- With equality on payloads, the relation is `FuelProof.Refines`. -/
theorem refR_eq_refines : ∀ (d : Nat) (x y : ndM a info err cs st) (s : st),
    RefR Eq d x y s → Refines d x y s := by
  intro d
  induction d with
  | zero => intro _ _ _ _; trivial
  | succ d ih =>
    intro x y s h
    change ActionRefines (Refines d) (node x s) (node y s)
    change ActR Eq (RefR Eq d) (node x s) (node y s) at h
    generalize node x s = p at h ⊢
    generalize node y s = q at h ⊢
    cases h with
    | fuel u _ => exact .fuel u _
    | active u hv => subst hv; exact .active _ u
    | killed r u => exact .killed r u
    | nd i u hl => exact .nd i u (listRel_imp (fun _ _ h => ⟨h.1, ih _ _ _ h.2⟩) hl)
    | guard i c u hc => exact .guard i c u (ih _ _ _ hc)
    | branch i c u h₁ h₂ => exact .branch i c u (ih _ _ _ h₁) (ih _ _ _ h₂)
    | step i u hl => exact .step i u (listRel_imp (fun _ _ h => ⟨h.1, ih _ _ _ h.2⟩) hl)

theorem actR_refl {R : a → a → Prop} (hR : ∀ v, R v v)
    {K : ndM a info err cs st → ndM a info err cs st → st → Prop} (hK : ∀ x s, K x x s)
    (p : nd_action a info err cs st × st) : ActR R K p p := by
  rcases p with ⟨act, s⟩
  cases act with
  | NDactive v => exact .active s (hR v)
  | NDkilled r => exact .killed r s
  | NDnd i xs => exact .nd i s (listRel_refl (fun x => ⟨rfl, hK x.2 s⟩) xs)
  | NDguard i c x => exact .guard i c s (hK x s)
  | NDbranch i c x y => exact .branch i c s (hK x s) (hK y s)
  | NDstep i xs => exact .step i s (listRel_refl (fun x => ⟨rfl, hK x.2 s⟩) xs)

theorem refR_refl {R : a → a → Prop} (hR : ∀ v, R v v) :
    ∀ (d : Nat) (x : ndM a info err cs st) (s : st), RefR R d x x s := by
  intro d
  induction d with
  | zero => intro _ _; trivial
  | succ d ih => intro x s; exact actR_refl hR ih (node x s)

theorem LeR.refl {R : a → a → Prop} (hR : ∀ v, R v v) (x : ndM a info err cs st) : LeR R x x :=
  fun d s => refR_refl hR d x s

theorem LeR.rfl' (x : ndM a info err cs st) : LeR Eq x x := LeR.refl (fun _ => rfl) x

/-- A one-node computation that completes with related values. -/
theorem leR_of_active {R : a → a → Prop} {f g : st → a × st}
    (h : ∀ s, (g s).2 = (f s).2 ∧ R (f s).1 (g s).1) :
    LeR R (info := info) (err := err) (cs := cs) (ND fun s => (NDactive (f s).1, (f s).2))
      (ND fun s => (NDactive (g s).1, (g s).2)) := by
  intro d s
  cases d with
  | zero => trivial
  | succ d =>
    change ActR R (RefR R d) (NDactive (f s).1, (f s).2) (NDactive (g s).1, (g s).2)
    rw [(h s).1]
    exact .active _ (h s).2

theorem return_mono {R : a → a → Prop} {v w : a} (h : R v w) :
    LeR R (info := info) (err := err) (cs := cs) (st := st) (nd_return v) (nd_return w) := by
  intro d s
  cases d with
  | zero => trivial
  | succ d => exact .active s h

/-- `nd_read` of two readers whose values are related at every state. -/
theorem read_mono {R : a → a → Prop} {f g : st → a} (h : ∀ s, R (f s) (g s)) :
    LeR R (info := info) (err := err) (cs := cs) (nd_read f) (nd_read g) := by
  intro d s
  cases d with
  | zero => trivial
  | succ d => exact .active s (h s)

end

section
variable {a b info err cs st : Type}

/-- **`nd_bind` is monotone**: in its counter (the ambient fuel), in its
operand, and in its continuation (related on related values). -/
theorem bind_mono {R : a → a → Prop} {S : b → b → Prop}
    {f f' : a → ndM b info err cs st} (hf : ∀ v w, R v w → LeR S (f v) (f' w)) :
    ∀ (d bf bf' : Nat) (x x' : ndM a info err cs st) (s : st), bf ≤ bf' → RefR R d x x' s →
      RefR S d (nd_bind_lemFuel bf x f) (nd_bind_lemFuel bf' x' f') s := by
  intro d
  induction d with
  | zero => intro _ _ _ _ _ _ _; trivial
  | succ d ih =>
    intro bf bf' x x' s hb h
    cases bf with
    | zero => exact ActR.fuel s _
    | succ c =>
      obtain ⟨c', rfl⟩ : ∃ c', bf' = c' + 1 := ⟨bf' - 1, by omega⟩
      have hc : c ≤ c' := by omega
      cases x with | ND g =>
      cases x' with | ND g' =>
      change ActR R (RefR R d) (g s) (g' s) at h
      generalize hp : g s = p at h
      generalize hq : g' s = q at h
      cases h with
      | fuel u rhs =>
        simp only [RefR, nd_bind_lemFuel, node, hp]
        exact .fuel u _
      | active u hvw =>
        rename_i v w
        have hk := hf v w hvw (d + 1) u
        cases hfv : f v with | ND next =>
        cases hfw : f' w with | ND next' =>
        simp only [RefR, node, hfv, hfw] at hk
        simp only [RefR, nd_bind_lemFuel, node, hp, hq, hfv, hfw]
        exact hk
      | killed r u =>
        simp only [RefR, nd_bind_lemFuel, node, hp, hq]
        exact .killed r u
      | nd i u hl =>
        simp only [RefR, nd_bind_lemFuel, node, hp, hq]
        refine .nd i u (listRel_map2 _ _ ?_ hl)
        rintro ⟨i₁, m₁⟩ ⟨i₂, m₂⟩ ⟨he, hm⟩
        exact ⟨he, ih c c' m₁ m₂ u hc hm⟩
      | guard i c₀ u hc₀ =>
        simp only [RefR, nd_bind_lemFuel, node, hp, hq]
        exact .guard i c₀ u (ih c c' _ _ u hc hc₀)
      | branch i c₀ u h₁ h₂ =>
        simp only [RefR, nd_bind_lemFuel, node, hp, hq]
        exact .branch i c₀ u (ih c c' _ _ u hc h₁) (ih c c' _ _ u hc h₂)
      | step i u hl =>
        simp only [RefR, nd_bind_lemFuel, node, hp, hq]
        refine .step i u (listRel_map2 _ _ ?_ hl)
        rintro ⟨i₁, m₁⟩ ⟨i₂, m₂⟩ ⟨he, hm⟩
        exact ⟨he, ih c c' m₁ m₂ u hc hm⟩

/-- `bind_mono` on whole trees. -/
theorem LeR.bind {R : a → a → Prop} {S : b → b → Prop} {bf bf' : Nat} (hb : bf ≤ bf')
    {x x' : ndM a info err cs st} {f f' : a → ndM b info err cs st} (hx : LeR R x x')
    (hf : ∀ v w, R v w → LeR S (f v) (f' w)) :
    LeR S (nd_bind_lemFuel bf x f) (nd_bind_lemFuel bf' x' f') :=
  fun d s => bind_mono hf d bf bf' x x' s hb (hx d s)

/-- The same, through the ambient instances (`nd_bind` reads its counter
from the instance). -/
theorem LeR.bindI {R : a → a → Prop} {S : b → b → Prop} (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
    {x x' : ndM a info err cs st} {f f' : a → ndM b info err cs st} (hx : LeR R x x')
    (hf : ∀ v w, R v w → LeR S (f v) (f' w)) :
    LeR S (@nd_bind _ _ _ _ _ _ i x f) (@nd_bind _ _ _ _ _ _ j x' f') :=
  LeR.bind hij hx hf

end

section
variable {a info err cs st : Type}

/-- Completed results survive `ResultsRefine`. -/
theorem results_mem {xs ys : List (nd_status a err st × List String × st)}
    (h : ResultsRefine xs ys) {o} (ho : o ∈ xs) (hnf : ¬ IsFuel o) : o ∈ ys := by
  induction h with
  | nil => exact ho
  | keep o' h ih =>
    rcases List.mem_cons.1 ho with rfl | ho
    · exact List.mem_cons_self
    · exact List.mem_cons_of_mem _ (ih ho)
  | fuel o' hf block h ih =>
    rcases List.mem_cons.1 ho with rfl | ho
    · exact absurd hf hnf
    · exact List.mem_append_right _ (ih ho)

/-- **The runner**: at a larger counter, on a larger tree, the completed
results in order, each fuel kill replaced by a block. -/
theorem run_mono {n k : Nat} (hn : n ≤ k) {x y : ndM a info err cs st} (h : LeR Eq x y) (s : st) :
    ResultsRefine (runNDFuel n x s) (runNDFuel k y s) :=
  run_refines hn (refR_eq_refines n x y s (h n s))

/-- **Membership**: a completed result at `n` is a result at every `k ≥ n`. -/
theorem run_mem {n k : Nat} (hn : n ≤ k) {x y : ndM a info err cs st} (h : LeR Eq x y) (s : st)
    {o} (ho : o ∈ runNDFuel n x s) (hnf : ¬ IsFuel o) : o ∈ runNDFuel k y s :=
  results_mem (run_mono hn h s) ho hnf

end

end FuelMono

/-- info: 'FuelMono.run_mem' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.run_mem

/-- info: 'FuelMono.bind_mono' depends on axioms: [propext, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.bind_mono
