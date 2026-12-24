import Translation
import Core_run_aux

/-! The equations used to interpret typed Ail and start programs without
global objects must reduce on open inputs. Keep these proofs on the
generated definitions, independently of a particular CLI profile or fuel. -/

namespace TranslationEquations

section Types

variable [CerberusImpl.ImplProfile] (e : Fmap sym integerType)
    (t : Fmap sym (CerbLocation.Loc × tag_definition)) (l : CerbLocation.Loc) (i : implementation)

def success {α : Type} (x : α) : errorM α := .ErrorM fun s => .inr (x, s)

theorem basic (b : genBasicType) :
    interpret_genType e t l i (.GenBasic b) =
      bind3 (interpret_genBasicType e t l i b) (fun b => success (.Ctype [.Aloc l] (.Basic b))) :=
  rfl

theorem concrete (n : integerType) :
    interpret_genIntegerType e t l i (.Concrete n) = success n :=
  rfl

theorem promote (x : genIntegerType) :
    interpret_genIntegerType e t l i (.Promote x) =
      bind3 (interpret_genIntegerType e t l i x) (fun n => success (integer_promotion e t i n)) :=
  rfl

theorem usual (x y : genIntegerType) :
    interpret_genIntegerType e t l i (.Usual x y) =
      bind3 (interpret_genIntegerType e t l i x) fun a =>
      bind3 (interpret_genIntegerType e t l i y) fun b =>
      success (usual_arithmetic_integer e t i a b) :=
  rfl

-- The induction step for nested sums of signed int expressions.
theorem signed_add (x y : genIntegerType)
    (hx : interpret_genIntegerType e t l i x = success (.Signed .Int_))
    (hy : interpret_genIntegerType e t l i y = success (.Signed .Int_)) :
    interpret_genIntegerType e t l i (.Usual (.Promote x) (.Promote y)) =
      success (.Signed .Int_) := by
  rw [usual, promote, promote, hx, hy]
  rfl

end Types

theorem empty_order (acc : List sym) (graph : List (sym × Fset sym)) :
    topo_order acc (empty_dep []) graph = acc :=
  rfl

theorem empty_merge {a b : Type} : @merge_globs a b [] [] [] = [] :=
  rfl

section Startup

variable [LemFuel] [CerberusImpl.ImplProfile] (e : Fmap sym integerType)
    (t : Fmap sym (CerbLocation.Loc × tag_definition)) (seed : Nat)
    (libs : Fmap String sym × Fmap sym (generic_fun_map_decl Unit Unit))
    (cfg : elab_config) (im : Fmap implementation_constant (generic_impl_decl Unit))

-- An arbitrary program may define functions even when it has no global objects.
theorem no_globals (prog : Option sym × sigma genTypeCategory)
    (h : (runElabM_errors cfg (translate_program e t (mk_translation_stdlib libs) prog)
      (elab_initial_state seed)).1.2.2.1 = []) :
    (convert_file (translate e t seed libs cfg im prog).1).globs = [] := by
  cases libs
  simp only [translate, convert_file, h, empty_merge, List.map_nil]

theorem empty_start :
    (convert_file (translate e t seed libs cfg im (none, default)).1).globs = [] := by
  cases libs
  rfl

end Startup

end TranslationEquations
