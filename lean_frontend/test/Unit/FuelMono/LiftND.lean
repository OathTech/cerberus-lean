import Unit.FuelMono.Comb

/-!
# Ambient-fuel monotonicity: `liftND` and `liftMem`

`liftND get put li le n` runs a computation `n` over an inner state (the
memory state, for `liftMem`) inside the driver's state: each node of `n`,
run from `get s`, becomes a node of the lifted tree whose state is
`put s s'`, its children lifted in turn (`liftAction`, mutually
recursive, both on the ambient fuel's counter). At counter 0 either is the
fuel kill.

**Monotone** (`liftND_mono`) in the counter and in the lifted tree, for a
lens that gives back what was put (`get (put s m) = m`; `liftMem`'s does,
by `rfl`). The relation's children are related at the node's state, so
the induction carries the state: lifted trees are related at `s` when the
inner ones are at `get s`.
-/

namespace FuelMono

open CerbND CerbND.FuelProof

set_option autoImplicit false

section
variable {a cs err1 err2 info1 info2 st1 st2 : Type}

theorem liftND_rel {R : a → a → Prop} (get2 : st2 → st1) (put1 : st2 → st1 → st2)
    (li : info1 → info2) (le : err1 → err2) (hgp : ∀ s m, get2 (put1 s m) = m) :
    ∀ (d k k' : Nat), k ≤ k' → ∀ (x y : ndM a info1 err1 cs st1) (s : st2),
      RefR R d x y (get2 s) →
      RefR R d (liftND_lemFuel k get2 put1 li le x) (liftND_lemFuel k' get2 put1 li le y) s := by
  intro d
  induction d with
  | zero => intro _ _ _ _ _ _ _; trivial
  | succ d ih =>
    intro k k' hk x y s h
    cases k with
    | zero => exact ActR.fuel s _
    | succ c =>
      obtain ⟨c', rfl⟩ : ∃ c', k' = c' + 1 := ⟨k' - 1, by omega⟩
      have hc : c ≤ c' := by omega
      cases x with | ND m =>
      cases y with | ND m' =>
      change ActR R (RefR R d) (m (get2 s)) (m' (get2 s)) at h
      generalize hp : m (get2 s) = p at h
      generalize hq : m' (get2 s) = q at h
      -- the lifted node, from the inner node
      have hl : ∀ (n : Nat) (mm : st1 → nd_action a info1 err1 cs st1 × st1) (pp : _ × st1),
          mm (get2 s) = pp → node (liftND_lemFuel (n + 1) get2 put1 li le (ND mm)) s =
            (liftAction_lemFuel n get2 put1 li le pp.1, put1 s pp.2) := by
        intro n mm pp hm
        simp only [liftND_lemFuel, node, hm]
      change ActR R (RefR R d) (node (liftND_lemFuel (c + 1) get2 put1 li le (ND m)) s)
        (node (liftND_lemFuel (c' + 1) get2 put1 li le (ND m')) s)
      rw [hl c m p hp, hl c' m' q hq]
      cases c with
      | zero => exact ActR.fuel _ _
      | succ c₀ =>
        obtain ⟨c₀', rfl⟩ : ∃ c₀', c' = c₀' + 1 := ⟨c' - 1, by omega⟩
        cases h with
        | fuel u rhs =>
          simp only [liftAction_lemFuel]
          exact ActR.fuel _ _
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

/-- **`liftND` is monotone** in the ambient fuel and its tree. -/
theorem liftND_mono {R : a → a → Prop} (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
    (get2 : st2 → st1) (put1 : st2 → st1 → st2) (li : info1 → info2) (le : err1 → err2)
    (hgp : ∀ s m, get2 (put1 s m) = m) {x y : ndM a info1 err1 cs st1} (h : LeR R x y) :
    LeR R (@liftND _ _ _ _ _ _ _ _ i get2 put1 li le x) (@liftND _ _ _ _ _ _ _ _ j get2 put1 li le y) :=
  fun d s => liftND_rel get2 put1 li le hgp d _ _ hij x y s (h d _)

end

/-- **`liftMem` is monotone.** -/
theorem liftMem_mono {a : Type} {R : a → a → Prop} (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
    {x y : ndM a String mem_error (mem_constraint CerbMem.IntegerValue) CerbMem.MemState}
    (h : LeR R x y) : LeR R (@liftMem a i x) (@liftMem a j y) :=
  liftND_mono i j hij _ _ _ _ (fun _ _ => rfl) h

end FuelMono

/-- info: 'FuelMono.liftMem_mono' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.liftMem_mono
