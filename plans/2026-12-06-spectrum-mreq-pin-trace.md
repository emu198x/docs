# Spectrum MREQ latch trace

1. Read the current timing decisions, the 6C001E gate, and the reference FUSE port lookups.
2. In a disposable snapshot of Emu198x main, use the 48K I/O oracle's $40FE fixture and the board's half-cycle recorder. Run published and candidate gates on the same fixture, find the first differing clock decision, and check the instruction cost at the fixed oracle origin.
3. Record the result here and remove the diagnostic checkout after verification.

## Results

I replayed the 48K Issue 3 board at flagship `f627ddd24` with the stock 48K ROM (SHA-256 `d55daa439b673b0e3f5897f99ac37ecb45f974d1862b4dadb85dec34af99cb42`), Ferranti 0.3.0 and the shared engine 0.3.0. The run used the I/O oracle's skew-zero fixture and recorded from the first clock edge, before the oracle discards warm-up instructions. The recorder matched every CPU address and MREQ level supplied to the ULA. Both gates were run on the same fixture and dependencies.

| Probe | First differing edge | Published | Experimental |
| --- | --- | --- | --- |
| `IN A,(C)` with BC = $40FE, $40FF or $C0FF | Master tick 18, second opcode fetch at $4001, M1 T1 falling | Clock withheld | Clock runs |
| NOP stream at $4000 | Same edge, second NOP at $4001 | 7 T-states | 4 T-states |
| $40FE alone, with the extra latch check restricted to that address in the probe | Master tick 46, I/O T1 falling | Clock withheld, first IN retires at frame T-state 19 | Clock runs, first IN retires at frame T-state 18 |

At tick 18 both live strobes are inactive and the emulated MREQT23 latch still holds the request from the previous fetch's refresh. The same happens at tick 46 with the port-only control. At the oracle's fixed origin (+14334), the second NOP arrives at FUSE T-state 14338, which charges three T-states of wait. The published 7 T-states agree with that prediction. The $40FE baseline's 19 T-states also match the FUSE sequence (two opcode fetches totalling 11, then 8 for the port cycle).

Smith chapter 18 describes MREQT23 clearing for a new T1. The emulated latch is still asserted on that new T1 at the point the falling-edge gate reads it, so adding it to that gate suppresses a fresh contention decision. This trace establishes the ordering inside the emulator. Exact physical latch and clock timing on a 6C001E board still needs a capture of this sequence. See [ULA #3](https://github.com/emu198x/sinclair-zx-spectrum-ula/issues/3) and [published 48K timing](https://worldofspectrum.org/faq/reference/48kreference.htm).
