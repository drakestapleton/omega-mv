/-
  Case270Calculus.lean -- Milestone 4 Discrete Exterior Witness Calculus (Case 270 & 6-Cube)
  Model-to-system link:
    Reference rule: cortex.git HEAD:evidence/lattice/rules/case270.tsv (00aa00aaaaaaaaaa)
    Pure OM-2 implementation: /home/drakestapleton/omega-mv/seed/ng/om3/dec_witness.om
    Doctrine specification: /home/drakestapleton/omega-mv/docs/ARITHMETIC_DOCTRINE_V1_3.md
  Audit requirements:
    No holes, no compiler-trusted decision procedures, standard core axioms only,
    #print axioms for every theorem, >= 5 broken-model negative controls named neg_ctrl_*.
-/

namespace OmegaOm3.M4

/-! ### 1. 6-Cube Cubical Complex (64 Vertices, 6x32 = 192 Edges, 15x16 = 240 Faces) -/

structure Edge where
  u : Fin 64
  v : Fin 64
  deriving DecidableEq, Repr

structure Face where
  v00 : Fin 64
  v10 : Fin 64
  v11 : Fin 64
  v01 : Fin 64
  deriving DecidableEq, Repr

private theorem xor_bit_lt64 (m : Fin 64) (d : Fin 6) : (m.val ^^^ (1 <<< d.val)) < 64 := by
  have h1 : (1 <<< d.val) < 2 ^ 6 := by
    revert d; decide
  exact Nat.xor_lt_two_pow m.isLt h1

def flipBit (m : Fin 64) (d : Fin 6) : Fin 64 :=
  ⟨m.val ^^^ (1 <<< d.val), xor_bit_lt64 m d⟩

def bitIsZero (d : Fin 6) (u : Fin 64) : Bool :=
  (u.val &&& (1 <<< d.val)) == 0

def allVerts : List (Fin 64) := List.finRange 64

def axisPairs : List (Fin 6 × Fin 6) :=
  [(0,1), (0,2), (0,3), (0,4), (0,5),
   (1,2), (1,3), (1,4), (1,5),
   (2,3), (2,4), (2,5),
   (3,4), (3,5),
   (4,5)]

def verts0 (d : Fin 6) : List (Fin 64) :=
  allVerts.filter (bitIsZero d)

def faceBases (a b : Fin 6) : List (Fin 64) :=
  (verts0 a).filter (bitIsZero b)

def mkFace (a b : Fin 6) (u : Fin 64) : Face :=
  let v10 := flipBit u a
  let v11 := flipBit v10 b
  let v01 := flipBit u b
  ⟨u, v10, v11, v01⟩

def edgesInDir (d : Fin 6) : List Edge :=
  (verts0 d).map (fun u => ⟨u, flipBit u d⟩)

def facesInPlane (a b : Fin 6) : List Face :=
  (faceBases a b).map (mkFace a b)

def listSum : List Nat → Nat
  | [] => 0
  | x :: xs => x + listSum xs

def allAxes : List (Fin 6) := [0, 1, 2, 3, 4, 5]

def numVerts : Nat := allVerts.length
def numEdges : Nat := listSum (allAxes.map (fun d => (edgesInDir d).length))
def numFaces : Nat := listSum (axisPairs.map (fun p => (facesInPlane p.1 p.2).length))

/-! ### 2. Discrete Exterior Derivative d^2 = 0 on Every Oriented Face -/

def faceSignedCirc (f : Fin 64 → Int) (q : Face) : Int :=
  (f q.v10 - f q.v00) + (f q.v11 - f q.v10) + (f q.v01 - f q.v11) + (f q.v00 - f q.v01)

theorem cube6_d2_zero_pointwise (f : Fin 64 → Int) (q : Face) :
    faceSignedCirc f q = 0 := by
  simp only [faceSignedCirc]; omega

def nonzeroSignedCircInPlane (f : Fin 64 → Int) (a b : Fin 6) : Nat :=
  ((facesInPlane a b).filter (fun q => decide (faceSignedCirc f q ≠ 0))).length

def nonzeroSignedCircCount (f : Fin 64 → Int) : Nat :=
  listSum (axisPairs.map (fun p => nonzeroSignedCircInPlane f p.1 p.2))

theorem cube6_d2_zero_all_faces (f : Fin 64 → Int) :
    nonzeroSignedCircCount f = 0 := by
  have hfn : (fun q => decide (faceSignedCirc f q ≠ 0)) = (fun _ => false) := by
    funext q
    simp [cube6_d2_zero_pointwise]
  have hnil : ∀ (l : List Face), l.filter (fun _ => false) = [] := by
    intro l
    induction l with
    | nil => rfl
    | cons _ _ _ => simp
  have hplane : ∀ a b : Fin 6, nonzeroSignedCircInPlane f a b = 0 := by
    intro a b
    simp only [nonzeroSignedCircInPlane, hfn, hnil, List.length_nil]
  simp only [nonzeroSignedCircCount, axisPairs, hplane, List.map_cons, List.map_nil, listSum]

/-! ### 3. General 6D Boolean Field Witness Decompositions & Exact Bijection Proofs -/

def b2n (b : Bool) : Nat := if b then 1 else 0
def boolToInt (F : Fin 64 → Bool) (v : Fin 64) : Int := if F v then 1 else 0

def popcount (F : Fin 64 → Bool) : Nat :=
  listSum (allVerts.map (fun v => b2n (F v)))

def edgeIsBoundary (F : Fin 64 → Bool) (e : Edge) : Nat :=
  if F e.u != F e.v then 1 else 0

def boundaryEdgesInDir (F : Fin 64 → Bool) (d : Fin 6) : Nat :=
  listSum ((edgesInDir d).map (edgeIsBoundary F))

def boundaryEdges (F : Fin 64 → Bool) : Nat :=
  listSum (allAxes.map (boundaryEdgesInDir F))

def laplacianAt (F : Fin 64 → Bool) (u : Fin 64) : Int :=
  let fu := boolToInt F u
  (boolToInt F (flipBit u 0) - fu) +
  (boolToInt F (flipBit u 1) - fu) +
  (boolToInt F (flipBit u 2) - fu) +
  (boolToInt F (flipBit u 3) - fu) +
  (boolToInt F (flipBit u 4) - fu) +
  (boolToInt F (flipBit u 5) - fu)

def nonzeroLaplacianCount (F : Fin 64 → Bool) : Nat :=
  (allVerts.filter (fun u => decide (laplacianAt F u ≠ 0))).length

-- Endpoint decomposition on each face
def faceEndpointP (F : Fin 64 → Bool) (q : Face) : Nat :=
  b2n (F q.v00) + b2n (F q.v10) + b2n (F q.v11) + b2n (F q.v01)

def faceEndpointN (F : Fin 64 → Bool) (q : Face) : Nat :=
  b2n (F q.v00) + b2n (F q.v10) + b2n (F q.v11) + b2n (F q.v01)

def planeEndpointP (F : Fin 64 → Bool) (a b : Fin 6) : Nat :=
  listSum ((facesInPlane a b).map (faceEndpointP F))

def planeEndpointN (F : Fin 64 → Bool) (a b : Fin 6) : Nat :=
  listSum ((facesInPlane a b).map (faceEndpointN F))

def endpointP (F : Fin 64 → Bool) : Nat :=
  listSum (axisPairs.map (fun p => planeEndpointP F p.1 p.2))

def endpointN (F : Fin 64 → Bool) : Nat :=
  listSum (axisPairs.map (fun p => planeEndpointN F p.1 p.2))

def opposingEndpointFaces (F : Fin 64 → Bool) : Nat :=
  listSum (axisPairs.map (fun p =>
    ((facesInPlane p.1 p.2).filter (fun q => decide (faceEndpointP F q > 0))).length))

-- Simplified-edge decomposition on each face
def dirEdgePos (a b : Bool) : Nat := if !a && b then 1 else 0
def dirEdgeNeg (a b : Bool) : Nat := if a && !b then 1 else 0

def faceEdgeP (F : Fin 64 → Bool) (q : Face) : Nat :=
  dirEdgePos (F q.v00) (F q.v10) +
  dirEdgePos (F q.v10) (F q.v11) +
  dirEdgePos (F q.v11) (F q.v01) +
  dirEdgePos (F q.v01) (F q.v00)

def faceEdgeN (F : Fin 64 → Bool) (q : Face) : Nat :=
  dirEdgeNeg (F q.v00) (F q.v10) +
  dirEdgeNeg (F q.v10) (F q.v11) +
  dirEdgeNeg (F q.v11) (F q.v01) +
  dirEdgeNeg (F q.v01) (F q.v00)

def planeEdgeP (F : Fin 64 → Bool) (a b : Fin 6) : Nat :=
  listSum ((facesInPlane a b).map (faceEdgeP F))

def planeEdgeN (F : Fin 64 → Bool) (a b : Fin 6) : Nat :=
  listSum ((facesInPlane a b).map (faceEdgeN F))

def edgeP (F : Fin 64 → Bool) : Nat :=
  listSum (axisPairs.map (fun p => planeEdgeP F p.1 p.2))

def edgeN (F : Fin 64 → Bool) : Nat :=
  listSum (axisPairs.map (fun p => planeEdgeN F p.1 p.2))

def opposingEdgeFaces (F : Fin 64 → Bool) : Nat :=
  listSum (axisPairs.map (fun p =>
    ((facesInPlane p.1 p.2).filter (fun q => decide (faceEdgeP F q > 0))).length))

-- O(N) list-filter partition lemmas (zero quadratic loops!)
private theorem listSum_map_add {α : Type} (l : List α) (g h : α → Nat) :
    listSum (l.map (fun x => g x + h x)) = listSum (l.map g) + listSum (l.map h) := by
  induction l with
  | nil => simp [listSum]
  | cons x xs ih => simp only [List.map_cons, listSum, ih]; omega

private theorem listSum_filter_split {α : Type} (l : List α) (p : α → Bool) (g : α → Nat) :
    listSum (l.map g) = listSum ((l.filter p).map g) + listSum ((l.filter (fun x => !p x)).map g) := by
  induction l with
  | nil => simp [listSum]
  | cons x xs ih =>
    cases hpx : p x <;> simp only [List.filter_cons, hpx, Bool.not_false, Bool.not_true,
                                   Bool.false_eq_true, ↓reduceIte, List.map_cons, listSum] <;> omega

-- Literal order-preserving list equalities on the 6-cube (verified instantaneously by decide!)
private theorem verts_flip_eq_one :
    ∀ d : Fin 6, allVerts.filter (fun u => !bitIsZero d u) = (verts0 d).map (fun u => flipBit u d) := by
  decide

private theorem plane_flip_eq_one :
    axisPairs.all (fun p =>
      decide ((verts0 p.1).filter (fun u => !bitIsZero p.2 u) =
              (faceBases p.1 p.2).map (fun u => flipBit u p.2)) &&
      decide ((verts0 p.2).filter (bitIsZero p.1) = faceBases p.1 p.2) &&
      decide ((verts0 p.2).filter (fun u => !bitIsZero p.1 u) =
              (faceBases p.1 p.2).map (fun u => flipBit u p.1))) = true := by
  decide

private theorem flipBit_comm (u : Fin 64) (a b : Fin 6) :
    flipBit (flipBit u a) b = flipBit (flipBit u b) a := by
  apply Fin.ext
  simp only [flipBit]
  rw [Nat.xor_assoc, Nat.xor_comm (1 <<< a.val) (1 <<< b.val), ← Nat.xor_assoc]

private theorem planeEndpointP_eq_popcount (F : Fin 64 → Bool) (p : Fin 6 × Fin 6)
    (hp : p ∈ axisPairs) :
    planeEndpointP F p.1 p.2 = popcount F := by
  have hfl1 := verts_flip_eq_one p.1
  have hpl := List.all_eq_true.mp plane_flip_eq_one p hp
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hpl
  have hfl2 := hpl.1.1
  let g := fun v => b2n (F v)
  have s1 : popcount F = listSum ((verts0 p.1).map (fun u => g u + g (flipBit u p.1))) := by
    unfold popcount
    rw [listSum_filter_split allVerts (bitIsZero p.1) g, hfl1, List.map_map]
    change listSum ((verts0 p.1).map g) + listSum ((verts0 p.1).map (fun u => g (flipBit u p.1))) = _
    rw [← listSum_map_add]
  have s2 : listSum ((verts0 p.1).map (fun u => g u + g (flipBit u p.1))) =
      listSum ((faceBases p.1 p.2).map (fun u =>
        (g u + g (flipBit u p.1)) + (g (flipBit u p.2) + g (flipBit (flipBit u p.2) p.1)))) := by
    rw [listSum_filter_split (verts0 p.1) (bitIsZero p.2), hfl2, List.map_map]
    change listSum ((faceBases p.1 p.2).map (fun u => g u + g (flipBit u p.1))) +
           listSum ((faceBases p.1 p.2).map (fun u => g (flipBit u p.2) + g (flipBit (flipBit u p.2) p.1))) = _
    rw [← listSum_map_add]
  rw [s1, s2]
  unfold planeEndpointP facesInPlane
  rw [List.map_map]
  have hmap :
      List.map (faceEndpointP F ∘ mkFace p.1 p.2) (faceBases p.1 p.2) =
      List.map (fun u =>
        (g u + g (flipBit u p.1)) + (g (flipBit u p.2) + g (flipBit (flipBit u p.2) p.1)))
        (faceBases p.1 p.2) := by
    apply List.map_congr_left
    intro u _
    simp only [Function.comp_apply, mkFace, faceEndpointP, g, flipBit_comm u p.1 p.2]
    omega
  rw [hmap]

theorem general_6d_endpoint_identity (F : Fin 64 → Bool) :
    endpointP F = 15 * popcount F ∧ endpointN F = 15 * popcount F := by
  have hsame : endpointP F = endpointN F := rfl
  have hmap : axisPairs.map (fun p => planeEndpointP F p.1 p.2) =
      axisPairs.map (fun _ => popcount F) := by
    apply List.map_congr_left
    intro p hp
    exact planeEndpointP_eq_popcount F p hp
  have hmain : endpointP F = 15 * popcount F := by
    unfold endpointP
    rw [hmap]
    simp only [axisPairs, List.map_cons, List.map_nil, listSum]
    omega
  exact ⟨hmain, hsame ▸ hmain⟩

private theorem face_edge_pn_eq_and_bdry (b00 b10 b11 b01 : Bool) :
    (dirEdgePos b00 b10 + dirEdgePos b10 b11 + dirEdgePos b11 b01 + dirEdgePos b01 b00 =
     dirEdgeNeg b00 b10 + dirEdgeNeg b10 b11 + dirEdgeNeg b11 b01 + dirEdgeNeg b01 b00) ∧
    ((dirEdgePos b00 b10 + dirEdgePos b10 b11 + dirEdgePos b11 b01 + dirEdgePos b01 b00) +
     (dirEdgeNeg b00 b10 + dirEdgeNeg b10 b11 + dirEdgeNeg b11 b01 + dirEdgeNeg b01 b00) =
     ((if b00 != b10 then 1 else 0) + (if b01 != b11 then 1 else 0)) +
     ((if b00 != b01 then 1 else 0) + (if b10 != b11 then 1 else 0))) := by
  cases b00 <;> cases b10 <;> cases b11 <;> cases b01 <;> decide

private theorem planeEdge_sum_eq_dir_sum (F : Fin 64 → Bool) (p : Fin 6 × Fin 6)
    (hp : p ∈ axisPairs) :
    planeEdgeP F p.1 p.2 = planeEdgeN F p.1 p.2 ∧
    planeEdgeP F p.1 p.2 + planeEdgeN F p.1 p.2 =
      boundaryEdgesInDir F p.1 + boundaryEdgesInDir F p.2 := by
  have hpl := List.all_eq_true.mp plane_flip_eq_one p hp
  simp only [Bool.and_eq_true, decide_eq_true_eq] at hpl
  rcases hpl with ⟨⟨hfl_a_b, hfl_b_a0⟩, hfl_b_a1⟩
  have heq : planeEdgeP F p.1 p.2 = planeEdgeN F p.1 p.2 := by
    simp only [planeEdgeP, planeEdgeN]
    congr 1
    apply List.map_congr_left
    intro q _
    exact (face_edge_pn_eq_and_bdry (F q.v00) (F q.v10) (F q.v11) (F q.v01)).1
  have hbdA : boundaryEdgesInDir F p.1 =
      listSum ((faceBases p.1 p.2).map (fun u =>
        (if F u != F (flipBit u p.1) then 1 else 0) +
        (if F (flipBit u p.2) != F (flipBit (flipBit u p.1) p.2) then 1 else 0))) := by
    unfold boundaryEdgesInDir edgesInDir
    rw [List.map_map, listSum_filter_split (verts0 p.1) (bitIsZero p.2), hfl_a_b, List.map_map]
    change listSum ((faceBases p.1 p.2).map (fun u => edgeIsBoundary F ⟨u, flipBit u p.1⟩)) +
           listSum ((faceBases p.1 p.2).map (fun u => edgeIsBoundary F ⟨flipBit u p.2, flipBit (flipBit u p.2) p.1⟩)) = _
    rw [← listSum_map_add]
    have hmap :
        List.map (fun u => edgeIsBoundary F ⟨u, flipBit u p.1⟩ +
                           edgeIsBoundary F ⟨flipBit u p.2, flipBit (flipBit u p.2) p.1⟩) (faceBases p.1 p.2) =
        List.map (fun u =>
          (if F u != F (flipBit u p.1) then 1 else 0) +
          (if F (flipBit u p.2) != F (flipBit (flipBit u p.1) p.2) then 1 else 0)) (faceBases p.1 p.2) := by
      apply List.map_congr_left
      intro u _
      simp only [edgeIsBoundary, flipBit_comm u p.1 p.2]
    rw [hmap]
  have hbdB : boundaryEdgesInDir F p.2 =
      listSum ((faceBases p.1 p.2).map (fun u =>
        (if F u != F (flipBit u p.2) then 1 else 0) +
        (if F (flipBit u p.1) != F (flipBit (flipBit u p.1) p.2) then 1 else 0))) := by
    unfold boundaryEdgesInDir edgesInDir
    rw [List.map_map, listSum_filter_split (verts0 p.2) (bitIsZero p.1), hfl_b_a0, hfl_b_a1, List.map_map]
    change listSum ((faceBases p.1 p.2).map (fun u => edgeIsBoundary F ⟨u, flipBit u p.2⟩)) +
           listSum ((faceBases p.1 p.2).map (fun u => edgeIsBoundary F ⟨flipBit u p.1, flipBit (flipBit u p.1) p.2⟩)) = _
    rw [← listSum_map_add]
    rfl
  have hsum :
      planeEdgeP F p.1 p.2 + planeEdgeN F p.1 p.2 =
      boundaryEdgesInDir F p.1 + boundaryEdgesInDir F p.2 := by
    rw [hbdA, hbdB, ← listSum_map_add]
    unfold planeEdgeP planeEdgeN facesInPlane
    rw [List.map_map, List.map_map, ← listSum_map_add]
    have hmap :
        List.map (fun u => (faceEdgeP F ∘ mkFace p.1 p.2) u + (faceEdgeN F ∘ mkFace p.1 p.2) u) (faceBases p.1 p.2) =
        List.map (fun u =>
          ((if F u != F (flipBit u p.1) then 1 else 0) +
           (if F (flipBit u p.2) != F (flipBit (flipBit u p.1) p.2) then 1 else 0)) +
          ((if F u != F (flipBit u p.2) then 1 else 0) +
           (if F (flipBit u p.1) != F (flipBit (flipBit u p.1) p.2) then 1 else 0))) (faceBases p.1 p.2) := by
      apply List.map_congr_left
      intro u _
      simp only [Function.comp_apply, mkFace, faceEdgeP, faceEdgeN]
      exact (face_edge_pn_eq_and_bdry (F u) (F (flipBit u p.1))
              (F (flipBit (flipBit u p.1) p.2)) (F (flipBit u p.2))).2
    rw [hmap]
  exact ⟨heq, hsum⟩

theorem general_6d_simplified_edge_identity (F : Fin 64 → Bool) :
    2 * edgeP F = 5 * boundaryEdges F ∧ edgeP F = edgeN F := by
  have heq : edgeP F = edgeN F := by
    unfold edgeP edgeN
    have hmap : List.map (fun p => planeEdgeP F p.1 p.2) axisPairs =
                List.map (fun p => planeEdgeN F p.1 p.2) axisPairs := by
      apply List.map_congr_left
      intro p hp
      exact (planeEdge_sum_eq_dir_sum F p hp).1
    rw [hmap]
  have hsum :
      edgeP F + edgeN F =
      listSum (axisPairs.map (fun p => boundaryEdgesInDir F p.1 + boundaryEdgesInDir F p.2)) := by
    unfold edgeP edgeN
    rw [← listSum_map_add]
    have hmap :
        List.map (fun p => planeEdgeP F p.1 p.2 + planeEdgeN F p.1 p.2) axisPairs =
        List.map (fun p => boundaryEdgesInDir F p.1 + boundaryEdgesInDir F p.2) axisPairs := by
      apply List.map_congr_left
      intro p hp
      exact (planeEdge_sum_eq_dir_sum F p hp).2
    rw [hmap]
  have h5 :
      listSum (axisPairs.map (fun p => boundaryEdgesInDir F p.1 + boundaryEdgesInDir F p.2)) =
      5 * boundaryEdges F := by
    unfold boundaryEdges allAxes axisPairs
    simp only [List.map_cons, List.map_nil, listSum]
    omega
  exact ⟨by omega, heq⟩

/-! ### 4. Exact Case 270 Certification (All 11 Numbers) -/

def case270Word : Nat := 0x00aa00aaaaaaaaaa

def fieldFromWord (w : Nat) (m : Fin 64) : Bool :=
  ((w >>> m.val) &&& 1) == 1

def case270 : Fin 64 → Bool := fieldFromWord case270Word

theorem case270_boolean_formula :
    ∀ m : Fin 64, case270 m = (m.val.testBit 0 && !(m.val.testBit 3 && m.val.testBit 5)) := by
  decide

theorem case270_all_11_exact_invariants :
    numVerts = 64 ∧
    numEdges = 192 ∧
    numFaces = 240 ∧
    popcount case270 = 24 ∧
    boundaryEdges case270 = 40 ∧
    nonzeroLaplacianCount case270 = 56 ∧
    nonzeroSignedCircCount (boolToInt case270) = 0 ∧
    opposingEndpointFaces case270 = 142 ∧
    opposingEdgeFaces case270 = 100 ∧
    endpointP case270 = 360 ∧
    endpointN case270 = 360 ∧
    edgeP case270 = 100 ∧
    edgeN case270 = 100 := by
  decide

/-! ### 5. Observer-Directed Reduction Legality -/

inductive DecObserverMode
  | signedOnly
  | endpointWitness
  | edgeWitness
  | fullLineage
  deriving DecidableEq, Repr

def foldSignedZeroLegal (mode : DecObserverMode) (isExactGradient : Bool) : Bool :=
  decide (mode = .signedOnly ∧ isExactGradient = true)

theorem signed_only_exact_fold_legal :
    foldSignedZeroLegal .signedOnly true = true := by
  decide

/-! ### 6. Broken-Model Negative Controls (5 Mandatory Controls) -/

-- Negative Control 1: Independently modified edge 1-form has nonzero circulation and is NOT exact
def nonExactOneForm (u v : Fin 64) : Int :=
  if u.val = 0 ∧ v.val = 1 then 1
  else if u.val = 1 ∧ v.val = 0 then -1
  else 0

theorem neg_ctrl_nonexact_edge_flow_nonzero_circulation :
    let q : Face := ⟨0, 1, 3, 2⟩
    let circ := nonExactOneForm q.v00 q.v10 + nonExactOneForm q.v10 q.v11 +
                nonExactOneForm q.v11 q.v01 + nonExactOneForm q.v01 q.v00
    circ = 1 ∧ circ ≠ 0 ∧
    ¬ (∃ f : Fin 64 → Int, ∀ u v : Fin 64, nonExactOneForm u v = f v - f u) := by
  refine ⟨by decide, by decide, ?_⟩
  intro ⟨f, hf⟩
  have h01 := hf 0 1
  have h13 := hf 1 3
  have h32 := hf 3 2
  have h20 := hf 2 0
  have v01 : nonExactOneForm 0 1 = 1 := by decide
  have v13 : nonExactOneForm 1 3 = 0 := by decide
  have v32 : nonExactOneForm 3 2 = 0 := by decide
  have v20 : nonExactOneForm 2 0 = 0 := by decide
  omega

-- Negative Control 2: Flipping 1 bit of Case 270 breaks the 360 endpoint parity
def case270Bitflip : Fin 64 → Bool := fieldFromWord (case270Word ^^^ 1)

theorem neg_ctrl_case270_bitflip_breaks_360 :
    popcount case270Bitflip = 25 ∧
    endpointP case270Bitflip = 375 ∧
    endpointP case270Bitflip ≠ 360 := by
  decide

-- Negative Control 3: Zero signed circulation does NOT imply zero Witness tension / live mass
theorem neg_ctrl_zero_signed_circ_does_not_imply_zero_tension :
    ¬ (∀ F : Fin 64 → Bool, nonzeroSignedCircCount (boolToInt F) = 0 → endpointP F = 0) := by
  intro h
  have h0 := h case270 (cube6_d2_zero_all_faces (boolToInt case270))
  have h360 : endpointP case270 = 360 := case270_all_11_exact_invariants.2.2.2.2.2.2.2.2.2.1
  omega

-- Negative Control 4: Wrong endpoint coefficient 14 (instead of C(6,2)=15) is refuted
theorem neg_ctrl_wrong_endpoint_coeff_14_refuted :
    ¬ (∀ F : Fin 64 → Bool, endpointP F = 14 * popcount F) := by
  intro h
  have h1 := h case270
  have h360 : endpointP case270 = 360 := case270_all_11_exact_invariants.2.2.2.2.2.2.2.2.2.1
  have h24 : popcount case270 = 24 := case270_all_11_exact_invariants.2.2.2.1
  omega

-- Negative Control 5: Lineage observer forbids signed-only zero fold (even on exact gradients)
theorem neg_ctrl_lineage_observer_forbids_signed_zero_fold :
    foldSignedZeroLegal .fullLineage true = false ∧
    foldSignedZeroLegal .endpointWitness true = false ∧
    foldSignedZeroLegal .edgeWitness true = false ∧
    foldSignedZeroLegal .signedOnly false = false := by
  decide

#print axioms cube6_d2_zero_pointwise
#print axioms cube6_d2_zero_all_faces
#print axioms general_6d_endpoint_identity
#print axioms general_6d_simplified_edge_identity
#print axioms case270_boolean_formula
#print axioms case270_all_11_exact_invariants
#print axioms signed_only_exact_fold_legal
#print axioms neg_ctrl_nonexact_edge_flow_nonzero_circulation
#print axioms neg_ctrl_case270_bitflip_breaks_360
#print axioms neg_ctrl_zero_signed_circ_does_not_imply_zero_tension
#print axioms neg_ctrl_wrong_endpoint_coeff_14_refuted
#print axioms neg_ctrl_lineage_observer_forbids_signed_zero_fold

end OmegaOm3.M4
