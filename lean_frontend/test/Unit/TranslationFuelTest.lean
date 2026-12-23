import Translation_auxiliary

set_option autoImplicit false

namespace TranslationFuelTest

-- The D13 prepass can reach zero before the translator. Check its
-- workers directly, including the call traversal on a shallow C tree.
theorem compound_lhs_zero_boundary {α : Type} (e : expression α) :
    compound_assign_lhs_has_side_effect_lemFuel 0 e =
      failwithI CerbFuel.fuelExhaustedMsg := rfl

theorem compound_expression_zero_boundary [LemFuel] (e : expression genTypeCategory) :
    compound_expression_lemFuel 0 e =
      failwithI CerbFuel.fuelExhaustedMsg := rfl

theorem compound_statement_zero_boundary [LemFuel] (s : statement genTypeCategory) :
    compound_statement_lemFuel 0 s =
      failwithI CerbFuel.fuelExhaustedMsg := rfl

theorem compound_conflict_zero_boundary (effects : compound_effects)
    (watched : List (Option sym)) (seen : Fset sym) :
    (compound_conflict_lemFuel 0 effects watched seen : List (Option sym) → Bool) =
      failwithI CerbFuel.fuelExhaustedMsg := rfl

-- impl-profile S1 (2026-11-22): every statement below holds for EVERY implementation
-- profile (none reads plain `char`'s signedness); the instance is a bound variable.
variable [CerberusImpl.ImplProfile]

-- The measured wrappers use data-derived fuel, with no ambient instance.
example (enums : Fmap sym integerType)
    (tags : Fmap sym (CerbLocation.Loc × tag_definition)) (c : constant) :
    translate_constant enums tags c =
      translate_constant_lemFuel (constant.lemSize c) enums tags c := rfl

example (s : statement genTypeCategory) :
    collect_switch_content_aux s = collect_switch_content_aux_lemFuel (statement.lemSize s) s := rfl

example (s : statement genTypeCategory) :
    erase_loop_control_aux s = erase_loop_control_aux_lemFuel (statement.lemSize s) s := rfl

example (s : statement genTypeCategory) :
    collect_visibles_ s = collect_visibles__lemFuel (statement.lemSize s) s := rfl

-- Pin direct refusal independently of the generated zero equations. The
-- opaque leaf has no data-level error channel and needs no runElabM_errors
-- boundary; Mini_pipeline uses plain runElabM. Shell witnesses test the binary.
theorem statement_zero_boundary [LemFuel]
    (enums : Fmap sym integerType)
    (tags coreTags : Fmap sym (CerbLocation.Loc × tag_definition))
    (stdlib : translation_stdlib) (f : sym) (env : translate_stmt_env)
    (s : statement genTypeCategory) :
    translate_stmt_lemFuel 0 enums tags stdlib coreTags f env s =
      failwithI CerbFuel.fuelExhaustedMsg := rfl

theorem expression_zero_boundary [LemFuel]
    (enums : Fmap sym integerType)
    (tags coreTags : Fmap sym (CerbLocation.Loc × tag_definition))
    (stdlib : translation_stdlib) (used : Bool) (ctx : expr_ctx)
    (variadic : Option sym × Option sym) (e : expression genTypeCategory) :
    translate_expression_lemFuel 0 enums tags none used ctx variadic stdlib coreTags e =
      failwithI CerbFuel.fuelExhaustedMsg := rfl

end TranslationFuelTest
