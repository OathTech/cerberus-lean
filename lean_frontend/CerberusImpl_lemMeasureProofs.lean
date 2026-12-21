/-
  CerberusImpl_lemMeasureProofs — the sufficiency theorems of the hand-written MEASURED
  layout wrappers of CerberusImpl.lean (fuel-parameter arc C4, 2026-09-05), the seam
  twins of the generated `fuel_measure` obligations, stated in the same shape
  (`<f>_measure_sufficient : <measure> ≤ lemFuel → f_lemFuel lemFuel … = f …`) and in
  the `CerberusImpl` namespace so scripts/check_fuel_forms.sh classifies the workers
  MEASURED by the same rule as the generated ones.

    memberAlign / offsetsofMembers / offsetsof / sizeofCtype / alignofCtype
      under `CerbTagsWf.Acyclic ambient` (`AcyclicPair ambient tagDefs` for offsetsof)

  MOVED out of CerbMem_lemMeasureProofs.lean by the merge-base bump stage 1
  (2026-10-29) with the layout block itself, as upstream b3e11ea33 moved
  offsetsof/sizeof/alignof from impl_mem.ml into ocaml_implementation.ml; the
  proofs are unchanged (namespace rename only). CerbMem_lemMeasureProofs.lean
  imports this module for the potentials and the layout facts its
  reconstruction proofs use.

  Shape = the C2 template (Core_run_aux_lemMeasureProofs.lean): strong induction on
  the size bound; kernel-only tactics; no option bumps.

  MIRROR-OCAML NOTE: proofs about the Lean total workers; no OCaml text
  corresponds (fuel is a Lean-target artifact).
-/

import CerberusImpl
import CerbMeasureLemmas
import Ctype_lemMeasureProofs
import CerbTagsWf

set_option autoImplicit false

open CerbMeasureLemmas

namespace CerberusImpl

/-! ## C4: the layout oracle under the acyclicity hypothesis

    The five layout workers (memberAlign / offsetsofMembers / offsetsof /
    sizeofCtype / alignofCtype) recurse through tag lookups; the hypothesis
    `CerbTagsWf.Acyclic`/`AcyclicPair` supplies a rank `R` on entries that
    descends along every by-value reference. The proof's POTENTIAL of a ctype
    is its structural size plus, when its head (through arrays/atomics) is a
    tag that resolves, the WEIGHT `W v` of the entries ranked at most that
    entry — so a member's potential is smaller than its struct's by at least
    that struct's own weight term, which is the fuel the hop costs. The five
    measures are then `pot`, `pot + 1`, `mPot + 1`, `membersPot + 2`,
    `oPot`; stability above them is one joint strong induction (the C2/C3
    template); the wrappers' concrete measures (CerbTagsWf.envBound & co.)
    dominate the potentials because every filtered weight is at most the
    whole environment's weight. -/

section Layout
open CerbTagsWf

variable (enumDefs : CerberusImpl.EnumDefs) (ambient tagDefs : CerbTags.TagDefsMap) (R : Entry → Nat) (L : List Entry)

/-- The weight of the entries of `L` ranked at most `v`. -/
def W (v : Entry) : Nat :=
  ((L.filter (fun v' => decide (R v' ≤ R v))).map (fun v' => defSize v'.2 + 2)).sum

/-- The tag potential of a ctype: the weight of the entry its head tag
    resolves to (struct tags in `tagDefs`, union tags in `ambient`). -/
def tp : ctype → Nat
  | Ctype _ (.Struct t) => match lookup tagDefs t with | some v => W R L v | none => 0
  | Ctype _ (.Union0 t) => match lookup ambient t with | some v => W R L v | none => 0
  | Ctype _ (.Array0 c _) => tp c
  | Ctype _ (.Atomic c) => tp c
  | Ctype _ _ => 0

def pot (ty : ctype) : Nat := ctype.lemSize ty + tp ambient tagDefs R L ty

def alignPot : Option alignment → Nat
  | some (AlignType a) => pot ambient tagDefs R L a
  | _ => 0

def mPot (al : Option alignment) (ty : ctype) : Nat :=
  max (pot ambient tagDefs R L ty) (alignPot ambient tagDefs R L al)

def membersPot : List Member → Nat
  | [] => 0
  | mb :: rest => max (mPot ambient tagDefs R L mb.2.2.1 mb.2.2.2.2) (membersPot rest)

/-- The member list `offsetsof` folds over (its `let membrs := …`). -/
def structMembers (membrs : List Member) (flex : Option flexible_array_member) (ignoreFlexible : Bool) : List Member :=
  match flex with
  | none => membrs
  | some (FlexibleArrayMember attrs ident qs ty) =>
    if ignoreFlexible then membrs else membrs ++ [(ident, (attrs, none, qs, ty))]

def oPot (t : sym) (ignoreFlexible : Bool) : Nat :=
  match lookup tagDefs t with
  | some (_, StructDef membrs flex) => membersPot ambient tagDefs R L (structMembers membrs flex ignoreFlexible) + 3
  | _ => 1

/-! ### Weight lemmas -/

theorem W_nil (v : Entry) : W R [] v = 0 := rfl

theorem W_cons (x : Entry) (xs : List Entry) (v : Entry) :
    W R (x :: xs) v = (if R x ≤ R v then defSize x.2 + 2 else 0) + W R xs v := by
  simp only [W, List.filter_cons]
  by_cases h : R x ≤ R v
  · simp [h]
  · simp [h]

theorem W_le_total (v : Entry) : W R L v ≤ (L.map (fun v' => defSize v'.2 + 2)).sum := by
  induction L with
  | nil => simp [W_nil]
  | cons x xs ih =>
    rw [W_cons]; simp only [List.map_cons, List.sum_cons]
    split <;> omega

theorem W_mono {v v' : Entry} (h : R v' ≤ R v) : W R L v' ≤ W R L v := by
  induction L with
  | nil => simp [W_nil]
  | cons x xs ih =>
    rw [W_cons, W_cons]
    by_cases h1 : R x ≤ R v'
    · have h2 : R x ≤ R v := Nat.le_trans h1 h
      simp only [h1, h2, ↓reduceIte]; omega
    · simp only [h1, ↓reduceIte]; split <;> omega

theorem W_self {v : Entry} (hv : v ∈ L) : defSize v.2 + 2 ≤ W R L v := by
  induction L with
  | nil => cases hv
  | cons x xs ih =>
    rw [W_cons]
    rcases List.mem_cons.mp hv with h | hv'
    · rw [h]; simp only [Nat.le_refl, ↓reduceIte]; omega
    · have := ih hv'; split <;> omega

/-- The hop inequality: an entry ranked below `v ∈ L` weighs at least `v`'s own term less. -/
theorem W_step {v v' : Entry} (hv : v ∈ L) (h : R v' < R v) : W R L v' + (defSize v.2 + 2) ≤ W R L v := by
  induction L with
  | nil => cases hv
  | cons x xs ih =>
    rw [W_cons, W_cons]
    rcases List.mem_cons.mp hv with hx | hv'
    · rw [hx] at h ⊢
      have h1 : ¬ (R x ≤ R v') := by omega
      simp only [h1, Nat.le_refl, ↓reduceIte]
      have := W_mono R xs (Nat.le_of_lt h)
      omega
    · have := ih hv'
      by_cases h1 : R x ≤ R v'
      · have h2 : R x ≤ R v := by omega
        simp only [h1, h2, ↓reduceIte]; omega
      · simp only [h1, ↓reduceIte]; split <;> omega

/-! ### Potential lemmas -/

theorem pot_pos (ty : ctype) : 1 ≤ pot ambient tagDefs R L ty := by
  unfold pot; have := CerbMeasureLemmas.ctype_lemSize_pos ty; omega

theorem pot_array (an : List annot) (c : ctype) (n : Option Int) :
    pot ambient tagDefs R L (Ctype an (.Array0 c n)) = pot ambient tagDefs R L c + 2 := by
  simp only [pot, tp, ctype.lemSize, ctype_.lemSize]; omega

theorem pot_atomic (an : List annot) (c : ctype) :
    pot ambient tagDefs R L (Ctype an (.Atomic c)) = pot ambient tagDefs R L c + 2 := by
  simp only [pot, tp, ctype.lemSize, ctype_.lemSize]; omega

theorem pot_struct (an : List annot) (t : sym) (v : Entry) (h : lookup tagDefs t = some v) :
    pot ambient tagDefs R L (Ctype an (.Struct t)) = 2 + W R L v := by
  simp only [pot, tp, ctype.lemSize, ctype_.lemSize, h]

theorem pot_struct_none (an : List annot) (t : sym) (h : lookup tagDefs t = none) :
    pot ambient tagDefs R L (Ctype an (.Struct t)) = 2 := by
  simp only [pot, tp, ctype.lemSize, ctype_.lemSize, h]

theorem pot_union (an : List annot) (t : sym) (v : Entry) (h : lookup ambient t = some v) :
    pot ambient tagDefs R L (Ctype an (.Union0 t)) = 2 + W R L v := by
  simp only [pot, tp, ctype.lemSize, ctype_.lemSize, h]

theorem pot_union_none (an : List annot) (t : sym) (h : lookup ambient t = none) :
    pot ambient tagDefs R L (Ctype an (.Union0 t)) = 2 := by
  simp only [pot, tp, ctype.lemSize, ctype_.lemSize, h]

/-- A ctype's tag potential is 0 or the weight of an entry one of its by-value
    references resolves to. -/
theorem tp_spec : ∀ (y : ctype), tp ambient tagDefs R L y = 0 ∨
    ∃ t' ∈ refsOf y, ∃ v' : Entry, (lookup tagDefs t' = some v' ∨ lookup ambient t' = some v') ∧
      tp ambient tagDefs R L y = W R L v'
  | Ctype _ (.Struct t) => by
    simp only [tp, refsOf]
    cases h : lookup tagDefs t with
    | none => exact Or.inl rfl
    | some v => exact Or.inr ⟨t, List.mem_singleton_self t, v, Or.inl h, rfl⟩
  | Ctype _ (.Union0 t) => by
    simp only [tp, refsOf]
    cases h : lookup ambient t with
    | none => exact Or.inl rfl
    | some v => exact Or.inr ⟨t, List.mem_singleton_self t, v, Or.inr h, rfl⟩
  | Ctype _ (.Array0 c _) => by simp only [tp, refsOf]; exact tp_spec c
  | Ctype _ (.Atomic c) => by simp only [tp, refsOf]; exact tp_spec c
  | Ctype _ .Void0 => Or.inl rfl
  | Ctype _ (.Basic _) => Or.inl rfl
  | Ctype _ (.Function _ _ _) => Or.inl rfl
  | Ctype _ (.FunctionNoParams _) => Or.inl rfl
  | Ctype _ (.Pointer _ _) => Or.inl rfl
  | Ctype _ .Byte => Or.inl rfl

theorem le_sum_of_mem {α : Type} (f : α → Nat) {x : α} {l : List α} (h : x ∈ l) : f x ≤ (l.map f).sum := by
  induction l with
  | nil => cases h
  | cons y ys ih =>
    simp only [List.map_cons, List.sum_cons]
    rcases List.mem_cons.mp h with rfl | h'
    · omega
    · have := ih h'; omega

/-- The hypothesis at work: a type a definition makes the recursion enter has
    potential at least two below its entry's weight. -/
theorem pot_member (hR : Ranked (lookup tagDefs) (lookup ambient) R)
    (hLS : ∀ t v, lookup tagDefs t = some v → v ∈ L) (hLU : ∀ t v, lookup ambient t = some v → v ∈ L)
    {t : sym} {v : Entry} (hv : lookup tagDefs t = some v ∨ lookup ambient t = some v)
    {y : ctype} (hy : y ∈ memberTypes v.2) : pot ambient tagDefs R L y + 2 ≤ W R L v := by
  have hvL : v ∈ L := by rcases hv with h | h; exact hLS _ _ h; exact hLU _ _ h
  have hsize : ctype.lemSize y ≤ defSize v.2 := le_sum_of_mem ctype.lemSize hy
  unfold pot
  rcases tp_spec ambient tagDefs R L y with h0 | ⟨t', ht', v', hv', htp⟩
  · have := W_self R L hvL; omega
  · have hmem : t' ∈ refsOfDef v.2 := List.mem_flatMap.mpr ⟨y, hy, ht'⟩
    have hlt := hR t v hv t' hmem v' hv'
    have := W_step R L hvL hlt
    omega

theorem mem_memberTypes1_ty (mb : Member) : mb.2.2.2.2 ∈ memberTypes1 mb := by
  obtain ⟨i, at_, al, q, ty⟩ := mb; simp [memberTypes1]

theorem mem_memberTypes1_align (mb : Member) (a : ctype) (h : mb.2.2.1 = some (AlignType a)) : a ∈ memberTypes1 mb := by
  obtain ⟨i, at_, al, q, ty⟩ := mb; simp only at h; subst h; simp [memberTypes1, alignTypes]

theorem mem_memberTypes_of_struct (membrs : List Member) (flex : Option flexible_array_member) {y : ctype}
    (h : ∃ mb ∈ membrs, y ∈ memberTypes1 mb) : y ∈ memberTypes (StructDef membrs flex) := by
  cases flex with
  | none => simp only [memberTypes]; exact List.mem_flatMap.mpr h
  | some fl => obtain ⟨_, _, _, _⟩ := fl; simp only [memberTypes]; exact List.mem_append.mpr (Or.inl (List.mem_flatMap.mpr h))

theorem mem_memberTypes_of_union (membrs : List Member) {y : ctype}
    (h : ∃ mb ∈ membrs, y ∈ memberTypes1 mb) : y ∈ memberTypes (UnionDef membrs) := by
  simp only [memberTypes]; exact List.mem_flatMap.mpr h

theorem mem_memberTypes_flex (membrs : List Member) (attrs : attributes) (ident : identifier) (qs : qualifiers) (elemTy : ctype) :
    elemTy ∈ memberTypes (StructDef membrs (some (FlexibleArrayMember attrs ident qs elemTy))) := by
  simp [memberTypes]

/-- The alignment potential of a member is bounded like its type's. -/
theorem alignPot_le (hR : Ranked (lookup tagDefs) (lookup ambient) R)
    (hLS : ∀ t v, lookup tagDefs t = some v → v ∈ L) (hLU : ∀ t v, lookup ambient t = some v → v ∈ L)
    {t : sym} {v : Entry} (hv : lookup tagDefs t = some v ∨ lookup ambient t = some v)
    {mb : Member} (hmb : ∀ y ∈ memberTypes1 mb, y ∈ memberTypes v.2) :
    alignPot ambient tagDefs R L mb.2.2.1 + 2 ≤ W R L v := by
  have hvL : v ∈ L := by rcases hv with h | h; exact hLS _ _ h; exact hLU _ _ h
  cases hal : mb.2.2.1 with
  | none => simp only [alignPot]; have := W_self R L hvL; omega
  | some al =>
    cases al with
    | AlignInteger _ => simp only [alignPot]; have := W_self R L hvL; omega
    | AlignType a =>
      simp only [alignPot]
      exact pot_member ambient tagDefs R L hR hLS hLU hv (hmb a (mem_memberTypes1_align mb a hal))

theorem mPot_le (hR : Ranked (lookup tagDefs) (lookup ambient) R)
    (hLS : ∀ t v, lookup tagDefs t = some v → v ∈ L) (hLU : ∀ t v, lookup ambient t = some v → v ∈ L)
    {t : sym} {v : Entry} (hv : lookup tagDefs t = some v ∨ lookup ambient t = some v)
    {mb : Member} (hmb : ∀ y ∈ memberTypes1 mb, y ∈ memberTypes v.2) :
    mPot ambient tagDefs R L mb.2.2.1 mb.2.2.2.2 + 2 ≤ W R L v := by
  have h1 := pot_member ambient tagDefs R L hR hLS hLU hv (hmb _ (mem_memberTypes1_ty mb))
  have h2 := alignPot_le ambient tagDefs R L hR hLS hLU hv hmb
  unfold mPot; omega

theorem mPot_le_membersPot {mb : Member} {members : List Member} (h : mb ∈ members) :
    mPot ambient tagDefs R L mb.2.2.1 mb.2.2.2.2 ≤ membersPot ambient tagDefs R L members := by
  induction members with
  | nil => cases h
  | cons x xs ih =>
    simp only [membersPot]
    rcases List.mem_cons.mp h with rfl | h'
    · omega
    · have := ih h'; omega

theorem membersPot_le (members : List Member) (bound : Nat) (hb : 2 ≤ bound)
    (h : ∀ mb ∈ members, mPot ambient tagDefs R L mb.2.2.1 mb.2.2.2.2 + 2 ≤ bound) :
    membersPot ambient tagDefs R L members + 2 ≤ bound := by
  induction members with
  | nil => simp only [membersPot]; omega
  | cons x xs ih =>
    simp only [membersPot]
    have := h x (List.mem_cons_self ..)
    have := ih (fun mb hmb => h mb (List.mem_cons_of_mem _ hmb))
    omega

/-- Every member the struct fold visits (flexible member appended or not)
    has its types among the definition's `memberTypes`. -/
theorem structMembers_types (membrs : List Member) (flex : Option flexible_array_member) (flag : Bool)
    {mb : Member} (h : mb ∈ structMembers membrs flex flag) :
    ∀ y ∈ memberTypes1 mb, y ∈ memberTypes (StructDef membrs flex) := by
  intro y hy
  cases flex with
  | none => exact mem_memberTypes_of_struct membrs none ⟨mb, h, hy⟩
  | some fl =>
    obtain ⟨attrs, ident, qs, elemTy⟩ := fl
    simp only [structMembers] at h
    split at h
    · exact mem_memberTypes_of_struct membrs _ ⟨mb, h, hy⟩
    · rcases List.mem_append.mp h with h' | h'
      · exact mem_memberTypes_of_struct membrs _ ⟨mb, h', hy⟩
      · simp only [List.mem_singleton] at h'
        subst h'
        simp only [memberTypes1, alignTypes, List.mem_cons, List.not_mem_nil, or_false] at hy
        rw [hy]
        exact mem_memberTypes_flex membrs attrs ident qs elemTy

end Layout

section LayoutStable
open CerbTagsWf

variable (enumDefs : CerberusImpl.EnumDefs) (ambient tagDefs : CerbTags.TagDefsMap) (R : Entry → Nat) (L : List Entry)

theorem lookup_of_entry {m : CerbTags.TagDefsMap} {t s : sym} {v : Entry}
    (h : lookupEntry m t = some (s, v)) : lookup m t = some v := by
  simp [lookup, h]

theorem oPot_of_struct {t : sym} {l : CerbLocation.Loc} {membrs : List Member} {flex : Option flexible_array_member}
    (h : lookup tagDefs t = some (l, StructDef membrs flex)) (flag : Bool) :
    oPot ambient tagDefs R L t flag = membersPot ambient tagDefs R L (structMembers membrs flex flag) + 3 := by
  simp [oPot, h]

theorem oPot_of_union {t : sym} {l : CerbLocation.Loc} {membrs : List Member}
    (h : lookup tagDefs t = some (l, UnionDef membrs)) (flag : Bool) : oPot ambient tagDefs R L t flag = 1 := by
  simp [oPot, h]

theorem oPot_of_none {t : sym} (h : lookup tagDefs t = none) (flag : Bool) : oPot ambient tagDefs R L t flag = 1 := by
  simp [oPot, h]

theorem oPot_pos (t : sym) (flag : Bool) : 1 ≤ oPot ambient tagDefs R L t flag := by
  unfold oPot; split <;> omega

theorem pot_mkArray (c : ctype) :
    pot ambient tagDefs R L (mkCtype (.Array0 c none)) = pot ambient tagDefs R L c + 2 := by
  unfold mkCtype; exact pot_array ambient tagDefs R L [] c none

/-- Stability of the five layout workers above their potentials: one joint
    strong induction on the bound `k` (the C2/C3 template, five parts). -/
theorem layout_stable_aux
    (hR : Ranked (lookup tagDefs) (lookup ambient) R)
    (hLS : ∀ t v, lookup tagDefs t = some v → v ∈ L) (hLU : ∀ t v, lookup ambient t = some v → v ∈ L)
    (k : Nat) :
    (∀ (ty : ctype) (f g : Nat), pot ambient tagDefs R L ty ≤ k →
        pot ambient tagDefs R L ty ≤ f → pot ambient tagDefs R L ty ≤ g →
        alignofCtype_lemFuel f enumDefs ambient tagDefs ty = alignofCtype_lemFuel g enumDefs ambient tagDefs ty) ∧
    (∀ (ty : ctype) (f g : Nat), pot ambient tagDefs R L ty + 1 ≤ k →
        pot ambient tagDefs R L ty + 1 ≤ f → pot ambient tagDefs R L ty + 1 ≤ g →
        sizeofCtype_lemFuel f enumDefs ambient tagDefs ty = sizeofCtype_lemFuel g enumDefs ambient tagDefs ty) ∧
    (∀ (al : Option alignment) (ty : ctype) (f g : Nat), mPot ambient tagDefs R L al ty + 1 ≤ k →
        mPot ambient tagDefs R L al ty + 1 ≤ f → mPot ambient tagDefs R L al ty + 1 ≤ g →
        memberAlign_lemFuel f enumDefs ambient tagDefs al ty = memberAlign_lemFuel g enumDefs ambient tagDefs al ty) ∧
    (∀ (members : List Member) (f g : Nat), membersPot ambient tagDefs R L members + 2 ≤ k →
        membersPot ambient tagDefs R L members + 2 ≤ f → membersPot ambient tagDefs R L members + 2 ≤ g →
        offsetsofMembers_lemFuel f enumDefs ambient tagDefs members = offsetsofMembers_lemFuel g enumDefs ambient tagDefs members) ∧
    (∀ (t : sym) (flag : Bool) (f g : Nat), oPot ambient tagDefs R L t flag ≤ k →
        oPot ambient tagDefs R L t flag ≤ f → oPot ambient tagDefs R L t flag ≤ g →
        offsetsof_lemFuel f enumDefs ambient tagDefs t flag = offsetsof_lemFuel g enumDefs ambient tagDefs t flag) := by
  induction k with
  | zero =>
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro ty f g hk _ _; have := pot_pos ambient tagDefs R L ty; omega
    · intro ty f g hk _ _; omega
    · intro al ty f g hk _ _; omega
    · intro members f g hk _ _; omega
    · intro t flag f g hk _ _; have := oPot_pos ambient tagDefs R L t flag; omega
  | succ k ih =>
    obtain ⟨ihA, ihZ, ihM, ihOM, ihO⟩ := ih
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · -- alignofCtype
      intro ty f g hk hf hg
      have hpos := pot_pos ambient tagDefs R L ty
      cases f with
      | zero => omega
      | succ f =>
      cases g with
      | zero => omega
      | succ g =>
      obtain ⟨an, ty_⟩ := ty
      cases ty_ <;> simp only [alignofCtype_lemFuel]
      case Basic bty => cases bty <;> rfl
      case Array0 c n =>
        rw [pot_array] at hk hf hg
        exact ihA c f g (by omega) (by omega) (by omega)
      case Atomic c =>
        rw [pot_atomic] at hk hf hg
        exact ihA c f g (by omega) (by omega) (by omega)
      case Struct t =>
        split
        · rename_i s l membrs flex heq
          have hl : lookup tagDefs t = some (l, StructDef membrs flex) := lookup_of_entry heq
          rw [pot_struct ambient tagDefs R L an t _ hl] at hk hf hg
          have hcong : ∀ (acc : Nat) (memb : Member), memb ∈ membrs →
              max (memberAlign_lemFuel f enumDefs ambient tagDefs memb.2.2.1 memb.2.2.2.2) acc =
              max (memberAlign_lemFuel g enumDefs ambient tagDefs memb.2.2.1 memb.2.2.2.2) acc := by
            intro acc memb hmemb
            have hm := mPot_le ambient tagDefs R L hR hLS hLU (Or.inl hl)
              (fun y hy => mem_memberTypes_of_struct membrs flex ⟨memb, hmemb, hy⟩)
            rw [ihM memb.2.2.1 memb.2.2.2.2 f g (by omega) (by omega) (by omega)]
          cases flex with
          | none =>
            simp only
            exact lfoldl_congr membrs _ _ hcong _
          | some fl =>
            obtain ⟨attrs, ident, qs, elemTy⟩ := fl
            simp only
            have hm := pot_member ambient tagDefs R L hR hLS hLU (Or.inl hl)
              (mem_memberTypes_flex membrs attrs ident qs elemTy)
            rw [ihA (mkCtype (.Array0 elemTy none)) f g (by rw [pot_mkArray]; omega)
              (by rw [pot_mkArray]; omega) (by rw [pot_mkArray]; omega)]
            exact lfoldl_congr membrs _ _ hcong _
        · rfl
      case Union0 t =>
        split
        · rename_i s l membrs heq
          have hl : lookup ambient t = some (l, UnionDef membrs) := lookup_of_entry heq
          rw [pot_union ambient tagDefs R L an t _ hl] at hk hf hg
          apply lfoldl_congr
          intro acc memb hmemb
          obtain ⟨ident, at_, al, q, ty⟩ := memb
          dsimp only
          have hm := mPot_le ambient tagDefs R L hR hLS hLU (Or.inr hl)
            (fun y hy => mem_memberTypes_of_union membrs ⟨(ident, (at_, al, q, ty)), hmemb, hy⟩)
          simp only at hm
          rw [ihM al ty f g (by omega) (by omega) (by omega)]
        · rfl
    · -- sizeofCtype
      intro ty f g hk hf hg
      cases f with
      | zero => omega
      | succ f =>
      cases g with
      | zero => omega
      | succ g =>
      obtain ⟨an, ty_⟩ := ty
      cases ty_ <;> simp only [sizeofCtype_lemFuel]
      case Basic bty => cases bty <;> rfl
      case Array0 c n =>
        cases n with
        | none => rfl
        | some n =>
          simp only
          rw [pot_array] at hk hf hg
          rw [ihZ c f g (by omega) (by omega) (by omega)]
      case Atomic c =>
        rw [pot_atomic] at hk hf hg
        exact ihZ c f g (by omega) (by omega) (by omega)
      case Struct t =>
        have hA := ihA (Ctype an (.Struct t)) f g (by omega) (by omega) (by omega)
        rw [hA]
        have hO : offsetsof_lemFuel f enumDefs ambient tagDefs t true = offsetsof_lemFuel g enumDefs ambient tagDefs t true := by
          rcases hl : lookup tagDefs t with _ | ⟨l, d⟩
          · rw [pot_struct_none ambient tagDefs R L an t hl] at hk hf hg
            exact ihO t true f g (by rw [oPot_of_none ambient tagDefs R L hl]; omega)
              (by rw [oPot_of_none ambient tagDefs R L hl]; omega) (by rw [oPot_of_none ambient tagDefs R L hl]; omega)
          · rw [pot_struct ambient tagDefs R L an t _ hl] at hk hf hg
            cases d with
            | StructDef membrs flex =>
              have hmp := membersPot_le ambient tagDefs R L (structMembers membrs flex true) (W R L (l, StructDef membrs flex))
                (by have := W_self R L (hLS _ _ hl); omega)
                (fun mb hmb => mPot_le ambient tagDefs R L hR hLS hLU (Or.inl hl) (structMembers_types membrs flex true hmb))
              exact ihO t true f g (by rw [oPot_of_struct ambient tagDefs R L hl]; omega)
                (by rw [oPot_of_struct ambient tagDefs R L hl]; omega) (by rw [oPot_of_struct ambient tagDefs R L hl]; omega)
            | UnionDef membrs =>
              exact ihO t true f g (by rw [oPot_of_union ambient tagDefs R L hl]; omega)
                (by rw [oPot_of_union ambient tagDefs R L hl]; omega) (by rw [oPot_of_union ambient tagDefs R L hl]; omega)
        rw [hO]
      case Union0 t =>
        split
        · rename_i s l membrs heq
          have hl : lookup ambient t = some (l, UnionDef membrs) := lookup_of_entry heq
          rw [pot_union ambient tagDefs R L an t _ hl] at hk hf hg
          have hfold : ∀ (init : Nat × Nat), membrs.foldl (fun (acc : Nat × Nat) memb =>
              let (accSize, accAlign) := acc
              let (_, (_, alignOpt, _, ty)) := memb
              (max accSize (sizeofCtype_lemFuel f enumDefs ambient tagDefs ty),
               max accAlign (memberAlign_lemFuel f enumDefs ambient tagDefs alignOpt ty))) init =
            membrs.foldl (fun (acc : Nat × Nat) memb =>
              let (accSize, accAlign) := acc
              let (_, (_, alignOpt, _, ty)) := memb
              (max accSize (sizeofCtype_lemFuel g enumDefs ambient tagDefs ty),
               max accAlign (memberAlign_lemFuel g enumDefs ambient tagDefs alignOpt ty))) init := by
            apply lfoldl_congr
            intro acc memb hmemb
            obtain ⟨accSize, accAlign⟩ := acc
            obtain ⟨ident, at_, al, q, ty⟩ := memb
            dsimp only
            have hm := mPot_le ambient tagDefs R L hR hLS hLU (Or.inr hl)
              (fun y hy => mem_memberTypes_of_union membrs ⟨(ident, (at_, al, q, ty)), hmemb, hy⟩)
            simp only at hm
            have hp : pot ambient tagDefs R L ty ≤ mPot ambient tagDefs R L al ty := Nat.le_max_left _ _
            rw [ihZ ty f g (by omega) (by omega) (by omega), ihM al ty f g (by omega) (by omega) (by omega)]
          rw [hfold]
        · rfl
    · -- memberAlign
      intro al ty f g hk hf hg
      cases f with
      | zero => omega
      | succ f =>
      cases g with
      | zero => omega
      | succ g =>
      cases al with
      | none =>
        simp only [memberAlign_lemFuel, mPot, alignPot, Nat.max_zero] at *
        exact ihA ty f g (by omega) (by omega) (by omega)
      | some al =>
        cases al with
        | AlignInteger n => simp only [memberAlign_lemFuel]
        | AlignType a =>
          simp only [memberAlign_lemFuel, mPot, alignPot] at *
          have := Nat.le_max_right (pot ambient tagDefs R L ty) (pot ambient tagDefs R L a)
          exact ihA a f g (by omega) (by omega) (by omega)
    · -- offsetsofMembers
      intro members f g hk hf hg
      cases f with
      | zero => omega
      | succ f =>
      cases g with
      | zero => omega
      | succ g =>
      simp only [offsetsofMembers_lemFuel]
      have hfold : ∀ (init : List (identifier × ctype × Nat) × Nat), members.foldl (fun (acc : List (identifier × ctype × Nat) × Nat) memb =>
          let (xs, lastOffset) := acc
          let (ident, (_, alignOpt, _, ty)) := memb
          let size := sizeofCtype_lemFuel f enumDefs ambient tagDefs ty
          let align := memberAlign_lemFuel f enumDefs ambient tagDefs alignOpt ty
          let x := lastOffset % align
          let pad := if x == 0 then 0 else align - x
          ((ident, ty, lastOffset + pad) :: xs, lastOffset + pad + size)) init =
        members.foldl (fun (acc : List (identifier × ctype × Nat) × Nat) memb =>
          let (xs, lastOffset) := acc
          let (ident, (_, alignOpt, _, ty)) := memb
          let size := sizeofCtype_lemFuel g enumDefs ambient tagDefs ty
          let align := memberAlign_lemFuel g enumDefs ambient tagDefs alignOpt ty
          let x := lastOffset % align
          let pad := if x == 0 then 0 else align - x
          ((ident, ty, lastOffset + pad) :: xs, lastOffset + pad + size)) init := by
        apply lfoldl_congr
        intro acc memb hmemb
        obtain ⟨xs, lastOffset⟩ := acc
        obtain ⟨ident, at_, al, q, ty⟩ := memb
        dsimp only
        have hm := mPot_le_membersPot ambient tagDefs R L hmemb
        simp only at hm
        have hp : pot ambient tagDefs R L ty ≤ mPot ambient tagDefs R L al ty := Nat.le_max_left _ _
        rw [ihZ ty f g (by omega) (by omega) (by omega), ihM al ty f g (by omega) (by omega) (by omega)]
      rw [hfold]
    · -- offsetsof
      intro t flag f g hk hf hg
      have hpos := oPot_pos ambient tagDefs R L t flag
      cases f with
      | zero => omega
      | succ f =>
      cases g with
      | zero => omega
      | succ g =>
      simp only [offsetsof_lemFuel]
      split
      · rfl
      · rename_i s l membrs flex heq
        have hl : lookup tagDefs t = some (l, StructDef membrs flex) := lookup_of_entry heq
        rw [oPot_of_struct ambient tagDefs R L hl flag] at hk hf hg
        show offsetsofMembers_lemFuel f enumDefs ambient tagDefs (structMembers membrs flex flag) =
          offsetsofMembers_lemFuel g enumDefs ambient tagDefs (structMembers membrs flex flag)
        exact ihOM _ f g (by omega) (by omega) (by omega)
      · rfl

end LayoutStable

/-! ### The concrete measures dominate the potentials, and THE OBLIGATIONS -/

section LayoutObligations
open CerbTagsWf

/-- The entries of a map, in spine order (what both lookups return elements of). -/
def entries (m : CerbTags.TagDefsMap) : List Entry := (fmapElements m).map Prod.snd

/-- Dropping the stored key gives the same answer as the map library,
    including on trees with nonstandard comparators. -/
theorem lookup_eq_fmapLookupBy (m : CerbTags.TagDefsMap) (t : sym) :
    lookup m t = fmapLookupBy symbol_compare t m := by
  cases m with
  | empty => rfl
  | mk cmp tree =>
    change (lookupNode cmp t tree).map Prod.snd = Pmap.find? cmp t tree
    induction tree with
    | Empty => rfl
    | Node l k v r _ il ir =>
      simp only [lookupNode, Pmap.find?]
      cases cmp t k <;> first | rfl | exact il | exact ir

private theorem bindingsAux_append (tree : Pmap sym Entry) (xs ys : List (sym × Entry)) :
    Pmap.bindingsAux (xs ++ ys) tree = Pmap.bindingsAux xs tree ++ ys := by
  induction tree generalizing xs with
  | Empty => rfl
  | Node l k v r _ il ir =>
    rw [Pmap.bindingsAux, ir]
    exact il ((k, v) :: Pmap.bindingsAux xs r)

private theorem bindings_node (l r : Pmap sym Entry) (k : sym) (v : Entry) (n : Nat) :
    Pmap.bindings (.Node l k v r n) = Pmap.bindings l ++ (k, v) :: Pmap.bindings r :=
  bindingsAux_append l [] ((k, v) :: Pmap.bindings r)

private theorem lookupNode_mem {cmp : sym → sym → LemOrdering} {t : sym} {tree : Pmap sym Entry}
    {kv : sym × Entry} (h : lookupNode cmp t tree = some kv) : kv ∈ Pmap.bindings tree := by
  induction tree with
  | Empty => cases h
  | Node l k v r n il ir =>
    rw [bindings_node, List.mem_append, List.mem_cons]
    rw [lookupNode] at h
    split at h
    · cases h; exact .inr (.inl rfl)
    · exact .inl (il h)
    · exact .inr (.inr (ir h))

theorem lookup_mem_entries {m : CerbTags.TagDefsMap} {t : sym} {v : Entry} (h : lookup m t = some v) :
    v ∈ entries m := by
  obtain ⟨kv, hk, hv⟩ := Option.map_eq_some_iff.mp h
  refine List.mem_map.mpr ⟨kv, ?_, hv⟩
  cases m with
  | empty => cases hk
  | mk cmp tree => exact lookupNode_mem (cmp := cmp) (t := t) (tree := tree) hk

private theorem sum_bindings (tree : Pmap sym Entry) :
    ((Pmap.bindings tree).map (fun p => defSize p.2.2 + 2)).sum = pmapWeight tree := by
  induction tree with
  | Empty => rfl
  | Node l k v r n il ir =>
    rw [bindings_node, List.map_append, List.sum_append, il, List.map_cons, List.sum_cons, ir,
      pmapWeight, ← Nat.add_assoc]

theorem sum_entries (m : CerbTags.TagDefsMap) :
    ((entries m).map (fun v : Entry => defSize v.2 + 2)).sum = defsWeight m := by
  simp only [entries, fmapElements, List.map_map, Function.comp_def]
  exact sum_bindings m.rep

theorem W_le_defsWeight (m : CerbTags.TagDefsMap) (R : Entry → Nat) (v : Entry) :
    W R (entries m) v ≤ defsWeight m := by
  have := W_le_total R (entries m) v; rw [sum_entries] at this; exact this

theorem W_le_defsWeight2 (m1 m2 : CerbTags.TagDefsMap) (R : Entry → Nat) (v : Entry) :
    W R (entries m1 ++ entries m2) v ≤ defsWeight m1 + defsWeight m2 := by
  have := W_le_total R (entries m1 ++ entries m2) v
  rw [List.map_append, List.sum_append, sum_entries, sum_entries] at this; exact this

/-- A ctype's tag potential is at most the weight bound of the list. -/
theorem tp_le (ambient tagDefs : CerbTags.TagDefsMap) (R : Entry → Nat) (L : List Entry) (bound : Nat)
    (hW : ∀ v, W R L v ≤ bound) (ty : ctype) : tp ambient tagDefs R L ty ≤ bound := by
  rcases tp_spec ambient tagDefs R L ty with h0 | ⟨_, _, v', _, htp⟩
  · omega
  · rw [htp]; exact hW v'

theorem pot_le (ambient tagDefs : CerbTags.TagDefsMap) (R : Entry → Nat) (L : List Entry) (bound : Nat)
    (hW : ∀ v, W R L v ≤ bound) (ty : ctype) : pot ambient tagDefs R L ty ≤ ctype.lemSize ty + bound := by
  unfold pot; have := tp_le ambient tagDefs R L bound hW ty; omega

/-- The wrapper can omit the environment exactly when no by-value tag
    can contribute to the potential. -/
theorem pot_lt_envBound (m : CerbTags.TagDefsMap) (R : Entry → Nat) (ty : ctype) :
    pot m m R (entries m) ty + 1 ≤ envBound m ty := by
  unfold pot envBound
  refine Nat.add_le_add (Nat.add_le_add (Nat.le_refl _) ?_) (Nat.le_refl _)
  rcases tp_spec m m R (entries m) ty with hz | ⟨t, ht, v, _, hv⟩
  · rw [hz]; exact Nat.zero_le _
  · rw [hv]
    cases he : refsOf ty with
    | nil => simp [he] at ht
    | cons => exact W_le_defsWeight m R v

theorem alignPot_le_size (ambient tagDefs : CerbTags.TagDefsMap) (R : Entry → Nat) (L : List Entry) (bound : Nat)
    (hW : ∀ v, W R L v ≤ bound) (al : Option alignment) :
    alignPot ambient tagDefs R L al ≤ alignSize al + bound := by
  cases al with
  | none => simp [alignPot]
  | some al =>
    cases al with
    | AlignInteger _ => simp [alignPot]
    | AlignType a =>
      simp only [alignPot, alignSize, alignTypes, List.map_cons, List.map_nil, List.sum_cons, List.sum_nil]
      have := pot_le ambient tagDefs R L bound hW a; omega

theorem mPot_le_size (ambient tagDefs : CerbTags.TagDefsMap) (R : Entry → Nat) (L : List Entry) (bound : Nat)
    (hW : ∀ v, W R L v ≤ bound) (al : Option alignment) (ty : ctype) :
    mPot ambient tagDefs R L al ty ≤ ctype.lemSize ty + alignSize al + bound := by
  have h1 := pot_le ambient tagDefs R L bound hW ty
  have h2 := alignPot_le_size ambient tagDefs R L bound hW al
  unfold mPot; omega

theorem membersPot_le_size (ambient tagDefs : CerbTags.TagDefsMap) (R : Entry → Nat) (L : List Entry) (bound : Nat)
    (hW : ∀ v, W R L v ≤ bound) (members : List Member) :
    membersPot ambient tagDefs R L members ≤ membersSize members + bound := by
  induction members with
  | nil => simp [membersPot]
  | cons mb rest ih =>
    simp only [membersPot, membersSize, List.map_cons, List.sum_cons] at *
    have := mPot_le_size ambient tagDefs R L bound hW mb.2.2.1 mb.2.2.2.2
    omega

/-- Every type an entry of `m` makes the recursion enter has size at most that
    entry's `defSize`, and the entry's term is inside `defsWeight m`. -/
theorem defSize_le_defsWeight {m : CerbTags.TagDefsMap} {t : sym} {v : Entry} (h : lookup m t = some v) :
    defSize v.2 + 2 ≤ defsWeight m := by
  have h2 : defSize v.2 + 2 ≤ ((entries m).map (fun v : Entry => defSize v.2 + 2)).sum :=
    le_sum_of_mem (fun v : Entry => defSize v.2 + 2) (lookup_mem_entries h)
  rw [sum_entries] at h2; exact h2

/-- A member's potential (a MAX of its type's and its `_Alignas` type's) is
    bounded by its entry's `defSize` plus the weight bound. -/
theorem mPot_le_entry (ambient tagDefs : CerbTags.TagDefsMap) (R : Entry → Nat) (L : List Entry) (bound : Nat)
    (hW : ∀ v, W R L v ≤ bound) {v : Entry} {mb : Member}
    (hmb : ∀ y ∈ memberTypes1 mb, y ∈ memberTypes v.2) :
    mPot ambient tagDefs R L mb.2.2.1 mb.2.2.2.2 ≤ defSize v.2 + bound := by
  have h1 := pot_le ambient tagDefs R L bound hW mb.2.2.2.2
  have h1' : ctype.lemSize mb.2.2.2.2 ≤ defSize v.2 := le_sum_of_mem ctype.lemSize (hmb _ (mem_memberTypes1_ty mb))
  unfold mPot
  cases hal : mb.2.2.1 with
  | none => simp only [alignPot]; omega
  | some al =>
    cases al with
    | AlignInteger _ => simp only [alignPot]; omega
    | AlignType a =>
      simp only [alignPot]
      have h2 := pot_le ambient tagDefs R L bound hW a
      have h2' : ctype.lemSize a ≤ defSize v.2 := le_sum_of_mem ctype.lemSize (hmb a (mem_memberTypes1_align mb a hal))
      omega

theorem membersPot_le_entry (ambient tagDefs : CerbTags.TagDefsMap) (R : Entry → Nat) (L : List Entry) (bound : Nat)
    (hW : ∀ v, W R L v ≤ bound) {l : CerbLocation.Loc} {membrs : List Member} {flex : Option flexible_array_member} (flag : Bool) :
    membersPot ambient tagDefs R L (structMembers membrs flex flag) ≤ defSize (StructDef membrs flex) + bound := by
  suffices hs : ∀ (ms : List Member), (∀ mb ∈ ms, ∀ y ∈ memberTypes1 mb, y ∈ memberTypes (l, StructDef membrs flex).2) →
      membersPot ambient tagDefs R L ms ≤ defSize (StructDef membrs flex) + bound from
    hs _ (fun mb hmb => structMembers_types membrs flex flag hmb)
  intro ms hms
  induction ms with
  | nil => simp [membersPot]
  | cons mb rest ih =>
    simp only [membersPot]
    have h1 := mPot_le_entry ambient tagDefs R L bound hW (v := (l, StructDef membrs flex)) (hms mb (List.mem_cons_self ..))
    simp only at h1
    have := ih (fun mb' h' => hms mb' (List.mem_cons_of_mem _ h'))
    omega

/-! ### THE OBLIGATIONS (the seam twins of the generated `assuming` shape:
    parameters, `(lemHyp : H)`, `(lemFuel : Nat)`, `(lemMeasureLe : μ ≤ lemFuel)`,
    conclusion `worker lemFuel … = wrapper …`) -/

theorem alignofCtype_measure_sufficient (enumDefs : CerberusImpl.EnumDefs) (ambient : CerbTags.TagDefsMap) (cty : ctype)
    (lemHyp : CerbTagsWf.Acyclic ambient) (lemFuel : Nat)
    (lemMeasureLe : CerbTagsWf.envBound ambient cty ≤ lemFuel) :
    alignofCtype_lemFuel lemFuel enumDefs ambient ambient cty = alignofCtype enumDefs ambient cty := by
  obtain ⟨R, hR⟩ := lemHyp
  have hp := pot_lt_envBound ambient R cty
  have h := (layout_stable_aux enumDefs ambient ambient R (entries ambient) hR (fun _ _ h => lookup_mem_entries h)
    (fun _ _ h => lookup_mem_entries h) (pot ambient ambient R (entries ambient) cty)).1
  exact h cty lemFuel (envBound ambient cty) (Nat.le_refl _) (by omega) (by omega)

theorem sizeofCtype_measure_sufficient (enumDefs : CerberusImpl.EnumDefs) (ambient : CerbTags.TagDefsMap) (cty : ctype)
    (lemHyp : CerbTagsWf.Acyclic ambient) (lemFuel : Nat)
    (lemMeasureLe : CerbTagsWf.envBound ambient cty ≤ lemFuel) :
    sizeofCtype_lemFuel lemFuel enumDefs ambient ambient cty = sizeofCtype enumDefs ambient cty := by
  obtain ⟨R, hR⟩ := lemHyp
  have hp := pot_lt_envBound ambient R cty
  have h := (layout_stable_aux enumDefs ambient ambient R (entries ambient) hR (fun _ _ h => lookup_mem_entries h)
    (fun _ _ h => lookup_mem_entries h) (pot ambient ambient R (entries ambient) cty + 1)).2.1
  exact h cty lemFuel (envBound ambient cty) (Nat.le_refl _) (by omega) (by omega)

theorem memberAlign_measure_sufficient (enumDefs : CerberusImpl.EnumDefs) (ambient : CerbTags.TagDefsMap) (alignOpt : Option alignment) (ty : ctype)
    (lemHyp : CerbTagsWf.Acyclic ambient) (lemFuel : Nat)
    (lemMeasureLe : CerbTagsWf.memberBound ambient alignOpt ty ≤ lemFuel) :
    memberAlign_lemFuel lemFuel enumDefs ambient ambient alignOpt ty = memberAlign enumDefs ambient alignOpt ty := by
  obtain ⟨R, hR⟩ := lemHyp
  have hW := W_le_defsWeight ambient R
  have hp := mPot_le_size ambient ambient R (entries ambient) _ hW alignOpt ty
  have h := (layout_stable_aux enumDefs ambient ambient R (entries ambient) hR (fun _ _ h => lookup_mem_entries h)
    (fun _ _ h => lookup_mem_entries h) (mPot ambient ambient R (entries ambient) alignOpt ty + 1)).2.2.1
  exact h alignOpt ty lemFuel (memberBound ambient alignOpt ty) (Nat.le_refl _)
    (by unfold memberBound at lemMeasureLe; omega) (by unfold memberBound; omega)

theorem offsetsofMembers_measure_sufficient (enumDefs : CerberusImpl.EnumDefs) (ambient : CerbTags.TagDefsMap)
    (members : List (identifier × (attributes × Option alignment × qualifiers × ctype)))
    (lemHyp : CerbTagsWf.Acyclic ambient) (lemFuel : Nat)
    (lemMeasureLe : CerbTagsWf.membersBound ambient members ≤ lemFuel) :
    offsetsofMembers_lemFuel lemFuel enumDefs ambient ambient members = offsetsofMembers enumDefs ambient members := by
  obtain ⟨R, hR⟩ := lemHyp
  have hW := W_le_defsWeight ambient R
  have hp := membersPot_le_size ambient ambient R (entries ambient) _ hW members
  have h := (layout_stable_aux enumDefs ambient ambient R (entries ambient) hR (fun _ _ h => lookup_mem_entries h)
    (fun _ _ h => lookup_mem_entries h) (membersPot ambient ambient R (entries ambient) members + 2)).2.2.2.1
  exact h members lemFuel (membersBound ambient members) (Nat.le_refl _)
    (by unfold membersBound at lemMeasureLe; omega) (by unfold membersBound; omega)

theorem offsetsof_measure_sufficient (enumDefs : CerberusImpl.EnumDefs) (ambient tagDefs : CerbTags.TagDefsMap) (tagSym : sym) (ignoreFlexible : Bool)
    (lemHyp : CerbTagsWf.AcyclicPair ambient tagDefs) (lemFuel : Nat)
    (lemMeasureLe : CerbTagsWf.offsetsofBound ambient tagDefs ≤ lemFuel) :
    offsetsof_lemFuel lemFuel enumDefs ambient tagDefs tagSym ignoreFlexible = offsetsof enumDefs ambient tagDefs tagSym ignoreFlexible := by
  obtain ⟨R, hR⟩ := lemHyp
  have hW := W_le_defsWeight2 ambient tagDefs R
  have hLS : ∀ t v, lookup tagDefs t = some v → v ∈ entries ambient ++ entries tagDefs :=
    fun _ _ h => List.mem_append.mpr (Or.inr (lookup_mem_entries h))
  have hLU : ∀ t v, lookup ambient t = some v → v ∈ entries ambient ++ entries tagDefs :=
    fun _ _ h => List.mem_append.mpr (Or.inl (lookup_mem_entries h))
  have hp : oPot ambient tagDefs R (entries ambient ++ entries tagDefs) tagSym ignoreFlexible ≤ offsetsofBound ambient tagDefs := by
    simp only [offsetsofBound]
    rcases hl : lookup tagDefs tagSym with _ | ⟨l, d⟩
    · rw [oPot_of_none ambient tagDefs R _ hl]; omega
    · cases d with
      | StructDef membrs flex =>
        rw [oPot_of_struct ambient tagDefs R _ hl]
        have h1 := membersPot_le_entry ambient tagDefs R (entries ambient ++ entries tagDefs) _ hW (l := l) (membrs := membrs) (flex := flex) ignoreFlexible
        have h2 := defSize_le_defsWeight hl
        simp only at h2
        omega
      | UnionDef membrs => rw [oPot_of_union ambient tagDefs R _ hl]; omega
  have h := (layout_stable_aux enumDefs ambient tagDefs R (entries ambient ++ entries tagDefs) hR hLS hLU
    (oPot ambient tagDefs R (entries ambient ++ entries tagDefs) tagSym ignoreFlexible)).2.2.2.2
  exact h tagSym ignoreFlexible lemFuel (offsetsofBound ambient tagDefs) (Nat.le_refl _) (by omega) hp

end LayoutObligations

end CerberusImpl
