import CerbNDFuelProofs

/-!
# Maps with related values

The driver's non-memory loop accumulates each thread's pending steps in an
`Fmap` (an AVL tree, `Pmap`). At two fuels the steps are related, not equal
(their actions are closures over the evaluator), so the two maps are
related: the same shape, keys and heights, the values related. Insertion
compares keys and heights only, so it preserves the relation (`add_rel`).
-/

namespace FuelMono

set_option autoImplicit false

variable {α β : Type}

/-- Two maps of the same shape, keys and heights, with related values. -/
inductive PmapRel (R : β → β → Prop) : Pmap α β → Pmap α β → Prop where
  | empty : PmapRel R .Empty .Empty
  | node {l l' r r' : Pmap α β} (x : α) {d d' : β} (h : Nat) (hl : PmapRel R l l') (hd : R d d')
      (hr : PmapRel R r r') : PmapRel R (.Node l x d r h) (.Node l' x d' r' h)

/-- Two `Fmap`s whose trees are related (and comparators equal). -/
inductive FmapRel (R : β → β → Prop) : Fmap α β → Fmap α β → Prop where
  | empty : FmapRel R .empty .empty
  | mk (c : α → α → LemOrdering) {m m' : Pmap α β} (h : PmapRel R m m') :
      FmapRel R (.mk c m) (.mk c m')

theorem PmapRel.refl {R : β → β → Prop} (hR : ∀ v, R v v) : ∀ m : Pmap α β, PmapRel R m m
  | .Empty => .empty
  | .Node l x _ r h => .node x h (PmapRel.refl hR l) (hR _) (PmapRel.refl hR r)

theorem PmapRel.height_eq {R : β → β → Prop} {m m' : Pmap α β} (h : PmapRel R m m') :
    m.height = m'.height := by
  cases h <;> rfl

theorem create_rel {R : β → β → Prop} {l l' r r' : Pmap α β} (x : α) {d d' : β}
    (hl : PmapRel R l l') (hd : R d d') (hr : PmapRel R r r') :
    PmapRel R (Pmap.create l x d r) (Pmap.create l' x d' r') := by
  simp only [Pmap.create, hl.height_eq, hr.height_eq]
  exact .node x _ hl hd hr

theorem bal_rel {R : β → β → Prop} (hR : ∀ v, R v v) {l l' r r' : Pmap α β} (x : α) {d d' : β}
    (hl : PmapRel R l l') (hd : R d d') (hr : PmapRel R r r') :
    PmapRel R (Pmap.bal l x d r) (Pmap.bal l' x d' r') := by
  unfold Pmap.bal
  simp only [hl.height_eq, hr.height_eq]
  split
  · cases hl with
    | empty => exact PmapRel.refl hR _
    | node lv h₀ hll hld hlr =>
      simp only [hll.height_eq, hlr.height_eq]
      split
      · exact create_rel _ hll hld (create_rel _ hlr hd hr)
      · cases hlr with
        | empty => exact PmapRel.refl hR _
        | node lrv h₁ hlrl hlrd hlrr =>
          exact create_rel _ (create_rel _ hll hld hlrl) hlrd (create_rel _ hlrr hd hr)
  · split
    · cases hr with
      | empty => exact PmapRel.refl hR _
      | node rv h₀ hrl hrd hrr =>
        simp only [hrl.height_eq, hrr.height_eq]
        split
        · exact create_rel _ (create_rel _ hl hd hrl) hrd hrr
        · cases hrl with
          | empty => exact PmapRel.refl hR _
          | node rlv h₁ hrll hrld hrlr =>
            exact create_rel _ (create_rel _ hl hd hrll) hrld (create_rel _ hrlr hrd hrr)
    · exact .node x _ hl hd hr

/-- **Insertion preserves the relation.** -/
theorem add_rel {R : β → β → Prop} (hR : ∀ v, R v v) (cmp : α → α → LemOrdering) (x : α)
    {d d' : β} (hd : R d d') : ∀ {m m' : Pmap α β}, PmapRel R m m' →
      PmapRel R (Pmap.add cmp x d m) (Pmap.add cmp x d' m')
  | _, _, .empty => .node x 1 .empty hd .empty
  | _, _, .node v h hl hv hr => by
    simp only [Pmap.add]
    split
    · exact .node x h hl hd hr
    · exact bal_rel hR v (add_rel hR cmp x hd hl) hv hr
    · exact bal_rel hR v hl hv (add_rel hR cmp x hd hr)

theorem fmapAdd_rel {R : β → β → Prop} (hR : ∀ v, R v v) (cmp : α → α → LemOrdering) (x : α)
    {d d' : β} (hd : R d d') {m m' : Fmap α β} (h : FmapRel R m m') :
    FmapRel R (fmapAddBy cmp x d m) (fmapAddBy cmp x d' m') := by
  cases h with
  | empty => exact .mk cmp (add_rel hR cmp x hd .empty)
  | mk c h => exact .mk c (add_rel hR c x hd h)

theorem FmapRel.refl {R : β → β → Prop} (hR : ∀ v, R v v) : ∀ m : Fmap α β, FmapRel R m m
  | .empty => .empty
  | .mk c m => .mk c (PmapRel.refl hR m)

end FuelMono

/-- info: 'FuelMono.fmapAdd_rel' does not depend on any axioms -/
#guard_msgs in #print axioms FuelMono.fmapAdd_rel
