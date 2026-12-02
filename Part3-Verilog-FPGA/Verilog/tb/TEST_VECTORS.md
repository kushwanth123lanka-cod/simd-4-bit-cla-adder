# Test vectors for Part III.1

Every vector is checked automatically against a **reference model** written
with Verilog's `+` operator:

- **4-bit adder:** `{cout, sum} = a + b + cin`
- **8-bit mode:** `{cout1, sum} = a + b + cin`
- **Dual 4-bit mode:** `{cout0, sum[3:0]} = a[3:0] + b[3:0] + cin` and
  `{cout1, sum[7:4]} = a[7:4] + b[7:4]`

The designs themselves never use `+`. `cla4.v` is built gate by gate from the Part I
netlist (`NGSPICE/Pre_layout/cla.cir`), so any wrong gate equation that changes
an output shows up as a mismatch.

The test plan has three layers:

1. **Directed corner cases.** A small set of hand-picked vectors, each printed
   with a label and shown in the waveform. They show the interesting
   behaviour, such as the worst-case carry chain and the mode switching, and
   they are the vectors to annotate in the report.
2. **Exhaustive sweep.** Every possible input combination. This proves that the
   design is correct for all inputs, not just the chosen ones. Both designs are
   small enough to test this way, so no random testing is needed.
3. **Internal signal check.** Every internal prefix-tree signal is compared with its
   definition, for all 512 inputs. A correct sum alone would not prove that the
   Verilog has the prefix-tree structure.

---

## 1. 4-bit CLA (`tb_cla4.v`)

### Phase 1: directed corner cases on `cla4`

| # | a | b | cin | Expected sum, cout | Why it matters |
|---|---|---|---|---|---|
| 1 | 0000 | 0000 | 0 | 0000, 0 | Baseline: no p, no g, no carry. |
| 2 | 1111 | 0000 | 0 | 1111, 0 | Every bit passes a carry on (p = t = 1111, g = 0000) but there is no carry to pass on. This sets up the handout vector. |
| 3 | 1111 | 0000 | 0→1 | 0000, 1 | **Handout Part I Q9 vector.** p, g and t do not change, so the whole G/T tree stays still. Only c0 changes, and it reaches each carry through its last gate. All 4 sum bits flip from 1111 to 0000 and cout goes to 1. |
| 4 | 1111 | 0000 | 1→0 | 1111, 0 | The same vector in the opposite direction. In the Part I adder the slowest output for this vector is S1 rising when c0 falls. |
| 5 | 0000 | 1111 | 1 | 0000, 1 | Same as #3 with a and b swapped. Checks that the design does not depend on which operand is which. |
| 6 | 1111 | 1111 | 1 | 1111, 1 | All bits generate (g = 1111, p = 0000), so every carry is 1. |
| 7 | 1111 | 0001 | 0 | 0000, 1 | g0 = 1 and every higher bit passes it on. The carry reaches cout through `G10`, `G30b` and `XC4`. |
| 8 | 1000 | 1000 | 0 | 0000, 1 | Only bit 3 generates. Tests the path from `gb[3]` through `G32` and `G30b` to c4. |
| 9 | 0101 | 0001 | 0 | 0110, 0 | Starting point for #10. |
| 10 | 0111 | 0001 | 0 | 1000, 0 | **Slowest single-input path of the Part I adder (5+1 → 7+1).** Only a1 changes (0→1) and S3 rises late: 684 ps after layout. The slowest of all input changes, 709 ps, has several inputs switching at once (report, Q9). The carry reaches the MSB but does not leave the adder. |
| 11 | 0011 | 0011 | 1 | 0111, 0 | **a = b = 1, so p = 0 but t = 1.** This is the one case where the transmit t differs from p, and g has to set the carry. |
| 12 | 0101 | 1010 | 0 | 1111, 0 | p = t = 1111 from alternating bits instead of 1111+0000. |
| 13 | 0101 | 1010 | 1 | 0000, 1 | Same as #12 with a carry-in, so c0 alone sets every carry. |
| 14 | 1010 | 1010 | 0 | 0100, 1 | Alternating generate bits (g1, g3). Mixes generate with carries that are blocked. |

### Phase 2: exhaustive test on `cla4`, 512 vectors

All 16 values of a × 16 values of b × 2 values of cin. The loop counter is
split into bits as `{a, b, cin}`, so cin changes fastest. As a result, the
0→1 change of cin for every (a, b) pair is also tested, including the
handout vector.

### Phase 3: exhaustive test on `cla4_reg`, 512 vectors, clocked

These are the same 512 vectors, applied to the registered adder of Fig. 1(i):

- A new vector is applied on every **falling** edge, so it is stable before
  the next rising edge (Fig. 1(iii)).
- Rising edge *k* loads the inputs into the input flip-flops. Rising edge
  *k+1* loads the result into the output flip-flops.
- The testbench checks each result **two rising edges** after it was applied,
  and keeps a new vector going in on every clock.

This checks that the flip-flops are wired correctly, that the latency is
right, and that one addition completes per clock cycle. It uses the same timing
as Part I's `full_circuit.cir`.

### Phase 4: internal prefix-tree signals on `cla4`, 512 vectors

For all 512 inputs, these signals inside `cla4` are compared with their
definitions:

| Signals | Definition |
|---|---|
| `p`, `gb`, `tb` | `a ^ b`, `(a.b)'`, `(a + b)'` |
| `G10`, `T10`, `G32`, `T32` | 2-bit groups, such as `G10 = g1 + t1.g0` and `T10 = t1.t0` |
| `G20b`, `T20b`, `G30b`, `T30b` | Inverted larger groups, such as `T30b = (t3.t2.t1.t0)'` |
| `c1`, `c2b`, `c3`, `c4` | Carries worked out with `+` on the lower bits (`c2b` is inverted) |

This is what fails if the adder gives correct sums with the wrong structure. For
example, using p in place of t keeps every sum correct, but fails this phase.

---

## 2. SIMD-reconfigurable 8-bit adder (`tb_simd_adder8.v`)

All three outputs (`sum`, `cout0`, `cout1`) are checked on every vector. The
values below are in hex.

### Phase 1: directed corner cases

#### 8-bit mode (`simd_mode = 0`)

| # | a | b | cin | Expected sum, cout0, cout1 | Why it matters |
|---|---|---|---|---|---|
| 1 | 00 | 00 | 0 | 00, 0, 0 | Baseline. |
| 2 | FF | 00 | 0 | FF, 0, 0 | All 8 bits propagate, with no carry to pass on. |
| 3 | FF | 00 | 0→1 | 00, 1, 1 | **Worst case (handout Part II Q4a).** The carry goes from cin through CLA0, out as cout0, through the gating cell into CLA1, and on to S7 and cout1. All 8 sum bits flip. |
| 4 | FF | 00 | 1→0 | FF, 0, 0 | The opposite direction on the same path. |
| 5 | 0F | 01 | 0 | 10, 1, 0 | The carry is created in the low nibble and has to cross into the high nibble. This is the basic test that 8-bit mode really joins the two CLAs. |
| 6 | FF | FF | 1 | FF, 1, 1 | Largest possible add (255 + 255 + 1 = 511). |
| 7 | 80 | 80 | 0 | 00, 0, 1 | Only the MSB generates, so cout1 is set and cout0 is not. |
| 8 | 39 | 28 | 0 | 61, 1, 0 | A normal case: 57 + 40 = 97. The low nibble (9 + 8) carries into the high nibble. |

#### Dual 4-bit mode (`simd_mode = 1`)

| # | a | b | cin | Expected sum, cout0, cout1 | Why it matters |
|---|---|---|---|---|---|
| 9 | 00 | 00 | 0 | 00, 0, 0 | Baseline. |
| 10 | FF | 00 | 0 | FF, 0, 0 | Both lanes are F + 0. |
| 11 | FF | 00 | 0→1 | **F0**, 1, 0 | **Same inputs as #3, different mode.** The low lane wraps to 0 and sets cout0, but the gate blocks the carry, so the high lane stays F. Compare with #3, where the result is 00. This vector shows the gating cell working. |
| 12 | 0F | 01 | 0 | 00, 1, 0 | The low lane overflows (F + 1). Without gating the result would be 10, so this must give 00. |
| 13 | FF | FF | 1 | EF, 1, 1 | Both lanes overflow independently: low F + F + 1 = 1F, high F + F = 1E. |
| 14 | 80 | 80 | 0 | 00, 0, 1 | Only the high lane overflows. Checks that cout1 belongs to the high lane alone. |
| 15 | 39 | 28 | 0 | 51, 1, 0 | Two INT4 adds at once: 3 + 2 = 5 and 9 + 8 = 17, so the low lane shows 1 with cout0 = 1. Compare with #8, where the same inputs give 61. |

#### Switching the mode while the inputs stay fixed

| # | a | b | cin | mode | Expected sum | Why it matters |
|---|---|---|---|---|---|---|
| 16–19 | 0F | 01 | 0 | 0→1→0→1 | 10 → 00 → 10 → 00 | Only `simd_mode` changes, so the output changes only because of the gating cell. Checks that the mode can be switched back and forth while the adder is running. |

### Phase 2: exhaustive test, 262,144 vectors

2 modes × 2 cin × 256 a × 256 b, with every output checked. This covers every
input combination in both modes, including every case where the low nibble
carries out (which must cross into CLA1 in mode 0 and must be blocked in
mode 1). The sweep finishes in under a second in Icarus Verilog, so random
testing is not needed.

---

## Mapping to the handout

| Handout requirement | Where it is covered |
|---|---|
| Part I Q9: A = 1111, B = 0000, C0 0→1 | `tb_cla4` Phase 1 #3 (also covered by the exhaustive phases) |
| Part I: slowest single-input path, 5+1 → 7+1 | `tb_cla4` Phase 1 #9 and #10 |
| Part I: gate structure | `tb_cla4` Phase 4 |
| Part II: 8-bit mode, Cout0 → Cin1 | `tb_simd_adder8` #2–#8 and Phase 2 with mode = 0 |
| Part II: dual mode, inter-block carry forced to 0 | `tb_simd_adder8` #9–#15 and Phase 2 with mode = 1 |
| Part II Q4a: A = 0xFF, B = 0x00, Cin 0→1, mode 0 | `tb_simd_adder8` #3, compared with #11 in mode 1 |
| Part III.1: correct "in all modes" | Exhaustive sweeps: 512 + 512 + 512 + 262,144 vectors, 0 failures |
