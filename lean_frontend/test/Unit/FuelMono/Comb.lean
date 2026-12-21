import Unit.FuelMono.Glue

/-!
# Ambient-fuel monotonicity: the nondeterminism monad's combinators

The list maps: `nd_mapM`, `nd_sequence_`, `nd_mapM_`,
`nd_foldlM` and `bindExhaustive` are `nd_bind`s over a list, so they are
monotone by `LeR.bindI` and a list induction; `pick` builds one `NDnd`
node whose children return the list's elements, so related lists give
related nodes. Payload relations that some of them need to be reflexive
are so where they are used (`Eq`, `StepRel`).
-/

namespace FuelMono

open CerbND CerbND.FuelProof

set_option autoImplicit false

section
variable {a b info err cs st : Type}

/-- `lemSeq` is its second argument. -/
@[simp] theorem lemSeq_eq {α β : Type} (x : Unit → α) (y : Unit → β) : lemSeq x y = y () := rfl

/-- **`pick` of related lists.** -/
theorem pick_mono [Constraints cs] [Lem_Show.Show info] [Inhabited st] {R : a → a → Prop}
    (hR : ∀ v, R v v) (i : info) : ∀ {xs ys : List a}, ListRel R xs ys →
      LeR R (pick (cs := cs) (err := err) (st := st) i xs) (pick i ys)
  | _, _, .nil => LeR.refl hR _
  | _, _, .cons (x := x) (y := y) hxy .nil => by
    simp only [pick, lemSeq_eq]
    intro d s
    cases d with
    | zero => trivial
    | succ d => exact .active s hxy
  | _, _, .cons (x := x) (y := y) hxy (.cons (x := x') (y := y') hxy' hr) => by
    simp only [pick, lemSeq_eq]
    intro d s
    cases d with
    | zero => trivial
    | succ d =>
      refine .nd i s (.cons ⟨rfl, return_mono hxy d s⟩ ?_)
      exact listRel_map2 _ _ (fun _ _ h => ⟨rfl, return_mono h d s⟩) (.cons hxy' hr)

variable (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
include hij

/-- `bindExhaustive` is `nd_bind`. -/
theorem bindExhaustive_mono {R : a → a → Prop} {S : b → b → Prop}
    {x x' : ndM a info err cs st} {f f' : a → ndM b info err cs st} (hx : LeR R x x')
    (hf : ∀ v w, R v w → LeR S (f v) (f' w)) :
    LeR S (@bindExhaustive _ _ _ _ _ _ i x f) (@bindExhaustive _ _ _ _ _ _ j x' f') := by
  simp only [bindExhaustive, lemSeq_eq]
  exact LeR.bindI i j hij hx hf

/-- **`nd_mapM` of related lists**, its function monotone on related
elements. -/
theorem nd_mapM_mono {c : Type} {S : c → c → Prop} {R : b → b → Prop}
    {f g : c → ndM b info err cs st} (hf : ∀ x y, S x y → LeR R (f x) (g y)) :
    ∀ {xs ys : List c}, ListRel S xs ys →
      LeR (ListRel R) (@nd_mapM _ _ _ _ _ _ i f xs) (@nd_mapM _ _ _ _ _ _ j g ys)
  | _, _, .nil => return_mono .nil
  | _, _, .cons (x := x) (y := y) hxy hr => by
    have ih := nd_mapM_mono hf hr
    simp only [nd_mapM, lemListFoldr, List.foldr_toArray, List.map_cons, List.foldr_cons] at ih ⊢
    exact LeR.bindI i j hij (hf x y hxy) fun v w hvw =>
      LeR.bindI i j hij ih fun vs ws hvs => return_mono (.cons hvw hvs)

/-- `nd_sequence_` of related lists of computations. -/
theorem nd_sequence__mono {e : Type} {R : e → e → Prop} :
    ∀ {ms ms' : List (ndM e info err cs st)}, ListRel (LeR R) ms ms' →
      LeR Eq (@nd_sequence_ _ _ _ _ _ i ms) (@nd_sequence_ _ _ _ _ _ j ms')
  | _, _, .nil => LeR.rfl' _
  | _, _, .cons hm hr => by
    have ih := nd_sequence__mono hr
    simp only [nd_sequence_, lemListFoldr, List.foldr_toArray, List.foldr_cons] at ih ⊢
    exact LeR.bindI i j hij hm fun _ _ _ => ih

/-- `nd_mapM_` of related lists, its function monotone on related elements. -/
theorem nd_mapM__mono {c e : Type} {S : c → c → Prop} {R : e → e → Prop}
    {f g : c → ndM e info err cs st} (hf : ∀ x y, S x y → LeR R (f x) (g y))
    {xs ys : List c} (h : ListRel S xs ys) :
    LeR Eq (@nd_mapM_ _ _ _ _ _ _ i f xs) (@nd_mapM_ _ _ _ _ _ _ j g ys) := by
  simp only [nd_mapM_]
  exact nd_sequence__mono i j hij (listRel_map2 _ _ hf h)

/-- `nd_foldlM` with a step function monotone on related accumulators. -/
theorem nd_foldlM_mono {c : Type} {R : a → a → Prop} {f g : a → c → ndM a info err cs st}
    (hf : ∀ v w x, R v w → LeR R (f v x) (g w x)) :
    ∀ (xs : List c) {v w : a}, R v w →
      LeR R (@nd_foldlM _ _ _ _ _ _ i f v xs) (@nd_foldlM _ _ _ _ _ _ j g w xs)
  | [], _, _, h => return_mono h
  | x :: xs, v, w, h => by
    simp only [nd_foldlM]
    exact LeR.bindI i j hij (hf v w x h) fun _ _ h' => nd_foldlM_mono hf xs h'

end

end FuelMono
