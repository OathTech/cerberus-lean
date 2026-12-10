import Unit.FuelMono.Tree

/-!
# Ambient-fuel monotonicity: the glue rows

Most of the readers of the ambient fuel reach the fuel only through `nd_bind`:
binds of fuel-free computations whose continuations differ between the
two instances only in further binds. One tactic (`mono_tac`) proves them:
apply `LeR.bindI` at every bind, split equal discriminants, close equal
leaves by reflexivity.
-/

namespace FuelMono

open CerbND CerbND.FuelProof

set_option autoImplicit false
set_option linter.unusedSectionVars false

/-- A computation that dispatches on the state to related computations. -/
theorem leR_dispatch {a info err cs st : Type} {R : a → a → Prop}
    {F G : st → ndM a info err cs st} (h : ∀ s, LeR R (F s) (G s)) :
    LeR R (ND fun s => node (F s) s) (ND fun s => node (G s) s) := by
  intro d s
  cases d with
  | zero => trivial
  | succ d => exact h s (d + 1) s

/-- Monotonicity of a computation built from `nd_bind`s of equal pieces. -/
macro "mono_tac" : tactic => `(tactic| repeat' (first
  | exact LeR.rfl' _
  | (apply LeR.bindI <;> try assumption)
  | (intro _ _ h; subst h)
  | split))

section
variable [CerberusImpl.ImplProfile] [CerbGlobal.Switches]
variable (i j : LemFuel) (hij : i.fuel ≤ j.fuel)
include hij

theorem allocateRegion_mono (n : Nat) (pref : prefix0) (a s : CerbMem.IntegerValue) :
    LeR Eq (@CerbMem.allocateRegion i n pref a s) (@CerbMem.allocateRegion j n pref a s) := by
  simp only [CerbMem.allocateRegion]
  mono_tac

theorem allocateObject_mono (ed td n pref a ty ro io) :
    LeR Eq (@CerbMem.allocateObject i _ _ ed td n pref a ty ro io)
      (@CerbMem.allocateObject j _ _ ed td n pref a ty ro io) := by
  simp only [CerbMem.allocateObject]
  mono_tac

theorem nePtrval_mono (loc pv1 pv2) :
    LeR Eq (@CerbMem.nePtrval i _ loc pv1 pv2) (@CerbMem.nePtrval j _ loc pv1 pv2) := by
  simp only [CerbMem.nePtrval]
  mono_tac

end

end FuelMono

/-- info: 'FuelMono.allocateObject_mono' depends on axioms: [propext, Classical.choice, Quot.sound] -/
#guard_msgs in #print axioms FuelMono.allocateObject_mono
