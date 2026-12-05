import Mathlib

def FrozenC604.statement : Prop :=
(∀ (x1 : ℕ), (10 : ℕ) ^ (12 : ℕ) ≤ x1 → x1 ≤ (10 : ℕ) ^ (19 : ℕ) → ∑ x4 ∈ Finset.range (x1 + (1 : ℕ)) with Nat.Prime x4, (1 : ℝ) / ↑x4 ≤ Real.log (Real.log ↑x1) + (Real.eulerMascheroniConstant + ∑' (x4 : Nat.Primes), (Real.log ((1 : ℝ) - (1 : ℝ) / ↑↑x4) + (1 : ℝ) / ↑↑x4)) + 6836e-9 / Real.log ↑x1)
