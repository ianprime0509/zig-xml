/-
Copyright (C) 2026 OKcontract Pte. Ltd.
SPDX-License-Identifier: Apache-2.0
-/
import XmlChars.Generated
import Compiler.ZigAir.Verify.Words
import Compiler.ZigAir.Verify.Bytes
import Compiler.ZigAir.MemoryBindings

namespace XmlChars
open Compiler.ZigAir Compiler.ZigAir.Memory Compiler.ZigAir.MemoryAir MemoryAir.Verify
open Std.WP
set_option maxRecDepth 8192
set_option maxHeartbeats 32000000

def byte : Ty := .scalar (.int false 8)
def size (value : Int) : Value := .scalar (.int false 64 value)
def b (value : Nat) : Value := .scalar (.int false 8 value)
def byteView (address : Address) (length : Nat) : ReadView :=
  ⟨byte, ⟨1, 1⟩, rfl, by decide, address, length⟩
def buffer (address : Address) : Value := .pointer (.pointer false true byte) address
def arguments (address : Address) (length : Nat) : List Value :=
  [buffer address, size length]

-- The UTF-8 premise, reduced to what checkChars uses: a 0xEF lead at i has
-- its 0xBF continuation at i + 1 inside the buffer.
def Utf8EFGuard (values : Nat → Value) (length : Nat) : Prop :=
  ∀ i, i < length → values i = b 239 → i + 1 < length ∧ values (i + 1) = b 191 ∨
    i + 1 < length ∧ values (i + 1) ≠ b 191

def allowed (value : Value) : Prop :=
  ∃ k, value = b k ∧ (k = 9 ∨ k = 10 ∨ k = 13 ∨ (20 ≤ k ∧ k ≤ 238) ∨ (240 ≤ k ∧ k ≤ 255))

def rejects (values : Nat → Value) (length : Nat) : Prop :=
  ∃ i, i < length ∧
    (¬allowed (values i) ∨
      (values i = b 239 ∧ i + 2 < length ∧
        (values (i + 2) = b 190 ∨ values (i + 2) = b 191)))

def lengthBinding : Bindings.Binding := air_binding%
  (Bindings.argument Generated.fn_checkChars.body 1).get (by decide)
def pointerBinding : Bindings.Binding := air_binding%
  (Bindings.castToType Generated.fn_checkChars.body (.pointer false false (.pointer false true byte))).get (by decide)
def indexBinding : Bindings.Binding := air_binding%
  (Bindings.allocationOfType Generated.fn_checkChars.body usize).get (by decide)
def loopLabel : Nat := air_binding% (Bindings.unique (Bindings.loops Generated.fn_checkChars.body)).get (by decide)

def invariant (initial : State) (address : Address) (length : Nat) : Invariants :=
  fun label env state => label = loopLabel ∧
  env lengthBinding.register = some (size length) ∧
  pointerBinding.Saved initial.nextId env state (buffer address) ∧
  StackFrame initial state ∧ ∃ index : Int,
    0 ≤ index ∧ index ≤ length ∧ indexBinding.Saved (initial.nextId + 1) env state (size index)

def Completed (initial : State) (result : Value) (after : State) : Prop :=
  result.hasType (.scalar .bool) = true ∧ after.valid = true ∧ after.heap = initial.heap

theorem checked (initial : State) (address : Address) (length : Nat) (values : Nat → Value)
    (valid : initial.valid = true) (width : length < addressLimit)
    (readable : ReadView.Represents initial (byteView address length) values)
    (guard : Utf8EFGuard values length) :
    Triple (Verify.Invocation.mk Generated.fn_checkChars (arguments address length)
      (invariant initial address length))
      (fun before => before = initial) (Completed initial) ResourceOnly := by
  have initialFrame := StackFrame.refl initial valid
  dsimp only [Generated.fn_checkChars, arguments, buffer, size]
  air_vcgen
  all_goals air_arithmetic
  all_goals air_byte_prepare
  air_reduce
  all_goals air_byte_prepare
  all_goals air_byte_reads
  air_reduce
  all_goals air_nat_equalities
  all_goals air_witnesses
  air_byte_finish (verbose := false) (gen := 20) (ematch := 10)
    [Completed, ReadView.Represents.element, ReadView.Represents.read,
      ReadView.Represents.typed, RootWritable.usize_store_no_fault, allocate_usize_fault,
      StackFrame.valid, byteView, size, byte, Int.toNat_of_nonneg,
      Value.hasType, Value.type, Value.valid, Scalar.Value.type, Scalar.Value.valid]

theorem no_overread (initial : State) (address : Address) (length : Nat) (values : Nat → Value)
    (valid : initial.valid = true) (width : length < addressLimit)
    (readable : ReadView.Represents initial (byteView address length) values)
    (guard : Utf8EFGuard values length) :
    Safe Generated.fn_checkChars (arguments address length) initial :=
  safe_of_contract _ _ _ (checked initial address length values valid width readable guard)
    initial rfl

end XmlChars