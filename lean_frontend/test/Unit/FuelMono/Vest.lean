import Unit.FuelMono.LiftND

/-!
# Ambient-fuel monotonicity: the vestigial `[LemFuel]` binders

Several constants reachable from `drive` bind `[LemFuel]` without
reading it. Each is the same function at every instance (`rfl`); these
lemmas move every occurrence to one instance (`⟨0⟩`), so that the two
sides of a monotonicity goal become syntactically equal there
(`vest_simp`).
-/

namespace FuelMono

set_option autoImplicit false

theorem arrayShiftPtrval_vest (i : LemFuel) : @CerbMem.arrayShiftPtrval i = @CerbMem.arrayShiftPtrval ⟨0⟩ := rfl
theorem memberShiftPtrval_vest (i : LemFuel) : @CerbMem.memberShiftPtrval i = @CerbMem.memberShiftPtrval ⟨0⟩ := rfl
theorem effArrayShiftPtrval_vest (i : LemFuel) : @CerbMem.effArrayShiftPtrval i = @CerbMem.effArrayShiftPtrval ⟨0⟩ := rfl
theorem effMemberShiftPtrval_vest (i : LemFuel) : @CerbMem.effMemberShiftPtrval i = @CerbMem.effMemberShiftPtrval ⟨0⟩ := rfl
theorem diffPtrval_vest (i : LemFuel) : @CerbMem.diffPtrval i = @CerbMem.diffPtrval ⟨0⟩ := rfl
theorem isAtomicMemberAccess_vest (i : LemFuel) : @CerbMem.isAtomicMemberAccess i = @CerbMem.isAtomicMemberAccess ⟨0⟩ := rfl
theorem isWellAlignedPtrval_vest (i : LemFuel) : @CerbMem.isWellAlignedPtrval i = @CerbMem.isWellAlignedPtrval ⟨0⟩ := rfl
theorem isWithinDevice_vest (i : LemFuel) : @CerbMem.isWithinDevice i = @CerbMem.isWithinDevice ⟨0⟩ := rfl
theorem loadM_vest (i : LemFuel) : @CerbMem.loadM i = @CerbMem.loadM ⟨0⟩ := rfl
theorem storeM_vest (i : LemFuel) : @CerbMem.storeM i = @CerbMem.storeM ⟨0⟩ := rfl
theorem offsetofIval_vest (i : LemFuel) : @CerbMem.offsetofIval i = @CerbMem.offsetofIval ⟨0⟩ := rfl

/-- Move every vestigial reader to the instance `⟨0⟩` (`rw` abstracts the
closed term `@f i` wherever it occurs, also in head position under binders,
which `simp` does not rewrite). -/
macro "vest_simp" i:ident j:ident : tactic => `(tactic| (skip) <;>
  (try rw [arrayShiftPtrval_vest $i]) <;> (try rw [arrayShiftPtrval_vest $j]) <;>
  (try rw [memberShiftPtrval_vest $i]) <;> (try rw [memberShiftPtrval_vest $j]) <;>
  (try rw [effArrayShiftPtrval_vest $i]) <;> (try rw [effArrayShiftPtrval_vest $j]) <;>
  (try rw [effMemberShiftPtrval_vest $i]) <;> (try rw [effMemberShiftPtrval_vest $j]) <;>
  (try rw [diffPtrval_vest $i]) <;> (try rw [diffPtrval_vest $j]) <;>
  (try rw [isAtomicMemberAccess_vest $i]) <;> (try rw [isAtomicMemberAccess_vest $j]) <;>
  (try rw [isWellAlignedPtrval_vest $i]) <;> (try rw [isWellAlignedPtrval_vest $j]) <;>
  (try rw [isWithinDevice_vest $i]) <;> (try rw [isWithinDevice_vest $j]) <;>
  (try rw [loadM_vest $i]) <;> (try rw [loadM_vest $j]) <;>
  (try rw [storeM_vest $i]) <;> (try rw [storeM_vest $j]) <;>
  (try rw [offsetofIval_vest $i]) <;> (try rw [offsetofIval_vest $j]))

end FuelMono
