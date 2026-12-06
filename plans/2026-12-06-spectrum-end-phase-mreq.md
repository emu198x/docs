# Spectrum 48K end-of-phase MREQ trial

1. Use flagship main with its locked 6C001E and engine. In the disposable 6C001E wrapper, add the committed-access check to the existing memory and first-port lookup term. Use the prior allowed half-cycle's MREQ at the next falling-edge decision to represent the end-of-phase sample, keeping the existing live strobes and I/O path.
2. Compare the unchanged gate, the earlier opening-phase candidate, and the new candidate at the same raster origins with the 48K FUSE memory and port differentials and floating-bus test. Check the original isolated pin probe and trace any new machine mismatch to its first differing gate decision.
3. Record what changes at the gate and what the machine suite measures. Retain the published timing unless the candidate explains the isolated probe and qualifies on the machine.

## Machine trial

The trial used Emu198x `f627ddd24cdac13e335c0de52ce7c0b92bea0dae`, the Issue 3 machine, Ferranti 6C001E and Spectrum ULA engine 0.3.0, Z80 0.9.1, and the stock 48K ROM. The ROM SHA-256 was `d55daa439b673b0e3f5897f99ac37ecb45f974d1862b4dadb85dec34af99cb42`. I ran the three existing `legacy_spectrum_48k_*_oracle.rs` suites through the Issue 3 machine at the existing +14,334 T-state alignment. In the Ferranti wrapper I kept all the live-strobe, raster and port terms. The two experimental modes added `&& !e.mreq_t23` or `&& !e.z80_mreq_prev` to `mem_contention`. The latter reads MREQ from the previous allowed ULA half-cycle and holds it while the CPU is stalled.

| Check | Published gate | Opening-phase sample | End-of-phase sample |
| --- | --- | --- | --- |
| Memory differential | 18 / 370,030 differ | Aborts when the NOP stream reaches $8000 | Same 18 / 370,030 differ |
| I/O differential | 0 / 297,223 differ | 86,041 / 312,602 differ | 0 / 297,223 differ |
| Floating-bus suite | 7 / 7 pass | 6 / 7 pass, two wrong IN bytes in 57,602 contended arrivals | 7 / 7 pass |
| Isolated committed-access test | Fails, both traces are six held clocks | Passes | Passes |

The memory mismatches remained in the four absolute-address instruction cases, with counts of 2 for `LD A,(nn)`, 2 for `LD HL,(nn)`, 4 for `LD BC,(nn)` and 10 for `LD (nn),BC`.

A second run instrumented the gate itself. The probe logged a difference whenever the raster would hold the clock, the address was contended, the gate was armed and both live strobes were inactive, but the sampled MREQ would suppress the hold. These conditions exclude the separate I/O terms, which require live IORQ. The opening-phase probe fired, including on the $4001 fetch at scan 0, pixels 10 through 13, in the I/O replay. The end-of-phase probe never fired across the three suites. The isolated test drives MREQ directly while holding the address at $4000, so its pass distinguishes the gates under that pin sequence. It gives no evidence that such a decision occurs on a Z80-driven access.

The closing-edge sample is consistent with both [the schematic probe](2026-12-06-ferranti-6c001-clock-inhibit.md) and the tested 48K machine behavior. The machine run provides no example of a clock decision improved by the extra qualifier. Keep the published gate and leave [ULA #3](https://github.com/emu198x/sinclair-zx-spectrum-ula/issues/3) open. A trace that distinguishes the gates on a valid, contended Z80 access would let us test whether the new term improves the hardware model. The residual memory differences remain tracked in [Emu198x #2517](https://github.com/emu198x/emu198x/issues/2517).
