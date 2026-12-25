-- SPDX-License-Identifier: LicenseRef-SRCL-1.3

theorem two_plus_three : 2 + 3 = 5 := by rfl

theorem mul_add_check : 3 * 4 + 2 = 14 := by rfl

theorem add_zero_r (a : Nat) : a + 0 = a := by rfl

theorem zero_add_l (a : Nat) : 0 + a = a := by simp

theorem add_comm_nat (a b : Nat) : a + b = b + a := by omega

theorem add_assoc_nat (a b c : Nat) : (a + b) + c = a + (b + c) := by omega

theorem mul_one_r (a : Nat) : a * 1 = a := by simp
