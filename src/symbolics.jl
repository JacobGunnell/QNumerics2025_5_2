# Intro to QuantumSavory, part 1: QuantumSymbolics
#
# Goal for a 30 minute session:
# - write states and operators symbolically;
# - manipulate simple symbolic expressions;
# - lower the same expression to different numerical representations.
#
# We stop before the register API. That is the topic of part 2.

using QuantumSavory

##
# 1. Symbolic states and gates

ψ = Z₁          # logical |0>, also available as Z1 or L0
ϕ = X₂          # logical |->, also available as X2 or Lm

ψ
ϕ

X, Y, Z, H
CNOT
CPHASE

##
# Tensor products build composite systems without choosing a simulator backend.

product_state = Z₁ ⊗ X₁

bell_Φ⁺ = (Z₁ ⊗ Z₁ + Z₂ ⊗ Z₂) / sqrt(2)

##
# Symbolic gates can act on symbolic states.

H * Z₁
qsimplify(H * Z₁)

H * Z₂
qsimplify(H * Z₂)

CNOT * (Z₁ ⊗ Z₂)

##
# 2. Symbolic manipulation

projector_ψ = SProjector(ψ)
projector_bell = SProjector(bell_Φ⁺)


##
# A mixed state can be written as an algebraic expression of density matrices.

bell_Φ⁻ = (Z₁ ⊗ Z₁ - Z₂ ⊗ Z₂) / sqrt(2)
noisy_bell = 0.9 * SProjector(bell_Φ⁺) + 0.1 * SProjector(bell_Φ⁻)
depolarized_bell = 0.8 * SProjector(bell_Φ⁺) + 0.2 * MixedState(bell_Φ⁺)

##
# Linear algebra stays symbolic until we ask for a representation.

commutator(X, Y)
qsimplify(commutator(X, Y))

dagger(H * Z₁)
qexpand(H * (Z₁ + Z₂))

##
# 3. Backend representations with express

# The default representation is QuantumOpticsRepr()

express(Z₁)
express(X₁)
express(H)
express(bell_Φ⁺)
express(noisy_bell)

##
# The same symbolic qubit states can also be lowered to a stabilizer tableau.

express(Z₁, CliffordRepr())
express(X₁, CliffordRepr())
express(Y₂, CliffordRepr())

##
# For Clifford lowering, a Pauli symbol can mean either an operation or an
# observable. The symbolic object is the same, but the intended use differs.

express(X, CliffordRepr(), UseAsOperation())
express(X, CliffordRepr(), UseAsObservable())

express(CNOT, CliffordRepr(), UseAsOperation())

##
# A useful Clifford-native density-matrix example: tensor products,
# projectors, MixedState, and sums of density matrices.

clifford_friendly_state = X₁ ⊗ Z₁
clifford_friendly_density =
    0.5 * SProjector(clifford_friendly_state) +
    0.5 * MixedState(clifford_friendly_state)

express(SProjector(clifford_friendly_state), CliffordRepr())
express(clifford_friendly_density, CliffordRepr())


##
# Bosonic examples use the same `express` boundary. The symbolic objects live
# in an infinite Fock basis, while numerical work needs a finite cutoff.

one_photon = FockState(1)
one_photon

N * one_photon
qsimplify(N * one_photon)

express(one_photon)                         # default cutoff is 2
express(one_photon, QuantumOpticsRepr(cutoff = 4))   
express(N, QuantumOpticsRepr(cutoff = 4))



##
# 4. Mini assignment
#
# Complete this before part 2:
#
# 1. Build the state H|0>.
# 2. Simplify it symbolically.
# 3. Build a density matrix that is 75% that pure state and 25% completely mixed.
# 4. Express the pure state and density matrix numerically.
# 5. Express the simplified pure state as a Clifford tableau.

assignment_state = H * Z₁
assignment_state_simplified = qsimplify(assignment_state)

assignment_density =
    0.75 * SProjector(assignment_state_simplified) +
    0.25 * MixedState(assignment_state_simplified)

express(assignment_state_simplified)
express(assignment_density)
express(assignment_state_simplified, CliffordRepr())

# Expected checks:
# - H|0> simplifies to |+>, shown as |X₁>.
# - The mixed density matrix is still a single-qubit object.
# - The Clifford expression has X as its stabilizer.
