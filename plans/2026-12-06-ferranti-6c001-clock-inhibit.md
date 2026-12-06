# Ferranti 6C001 clock inhibit

1. Inspect Ferranti drawing LD6790/ULA6C001/1 and its supporting cell drawing. Trace MREQ to the clock inhibit and verify polarity and latch timing from the source.
2. Transcribe the clock-inhibit subcircuit into a disposable Verilog model. Use the NMOS Z80A data book to drive the next M1 and the first $40FE port lookup independently of Emu198x. Check the schematic model and the stale-latch hypothesis with the same inputs and validate the test with a negative control.
3. Compare with the previous 48K trace, record what the diagrams and timing bounds establish, and clean up the scratch build. Change production timing only when the evidence and machine replay agree.

## Findings

The 6C001 issue 3 drawing shows the two `Dc` blocks labelled `MREQ'` and `IORQ'` with a shared, inverted clock input. The complementary MREQ output enters a four-input NOR in the clock-inhibit network. The matching macro on sheet 2 has four NOR gates and is transparent while its C input is low. It follows MREQ through that phase. Capturing MREQ at the opening edge loses subsequent pin changes. See [Ferranti LD6790/ULA6C001/1, issue 3](https://retrotechwiki.com/File:Ferranti_Archives_SPEC-FER-SCH-017_ULA_6C001_logic_diagram,_issue_3,_10_October_1983.pdf) and [LD6790/ULA6C001/2, issue 3](https://retrotechwiki.com/File:Ferranti_Archives_SPEC-FER-SCH-014_ULA_6C001_flip-flop_cell_diagrams,_sheet_1_of_3,_issue_3,_2_March_1983.pdf).

Zilog's figure 5 and AC parameter 12 place the end of the refresh MREQ pulse after the **falling edge of T4**, up to 85 ns later for the 4 MHz NMOS part. Parameter 6 allows up to 110 ns from the next rising edge to a valid address. In figure 7 IORQ falls after T2 rises, leaving IORQ inactive on the first port lookup. This puts the refresh release inside the phase during which the Ferranti latch can follow the pin. It explains how the emulator can present live MREQ as inactive and still have a stale value from a sample taken before the pin settled. See [Zilog Z80 Family Data Book, figures 5 and 7 and NMOS AC table](https://bitsavers.trailing-edge.com/components/zilog/z80/1989_Zilog_Z80_Family_Data_Book.pdf#page=14) and [the earlier 48K emulator trace](2026-12-06-spectrum-mreq-pin-trace.md).

## Simulation

The [Icarus Verilog probe](2026-12-06-ferranti-6c001-clock-inhibit-evidence/clock_inhibit.sv) transcribes the four-NOR macro and its MREQ-dependent NOR. It models the first decision only. The fixture presents the address and video qualifiers for $4001 and $40FE, then verifies that the branch closes for a committed memory or even-port cycle. It prescribes the internal clock phase and does not simulate the oscillator, board clock buffer, raster dividers, other clock-inhibit branches, or CPU execution. The positive-edge sample in the vendored `zx_ula` uses the closing-edge idea, but the test checks that idea against the source-derived latch rather than treating the reconstruction as primary hardware evidence.

Each setting sweeps 56,100 cases over a nominal 142.857 ns half-clock, illustrated Z80 refresh release and address delays from 1 ns to their documented maxima, and 0, 10 or 20 ns of added delay on both input paths. The added delays and equal gate delays are sensitivity assumptions. Ferranti's table lists typical delays for specific current sources, fan-in and fan-out at 25 °C. The uniform sweep is not a propagation-delay budget for this circuit. See [Ferranti GEN-FER-SCH-063, 6C table](https://retrotechwiki.com/File:Ferranti_Archives_GEN-FER-SCH-063_Ferranti_ULA_array_data_pages,_5C_and_6C_gate_delays,_cell_layout_and_electrical_characteristics.pdf).

| Uniform NOR delay | Armed before T1 fall | Stale MREQ | Late address path |
| --- | ---: | ---: | ---: |
| 4.8 ns | 56,100 | 0 | 0 |
| 8 ns | 56,100 | 0 | 0 |
| 12 ns | 56,100 | 0 | 0 |
| 16 ns | 55,420 | 0 | 680 |
| 20 ns | 54,128 | 660 | 1,312 |
| 24 ns | 51,348 | 2,640 | 2,112 |
| 28 ns | 46,916 | 6,160 | 3,024 |

At 8 ns the closing-edge approximation agreed with the transparent macro in all 56,100 cases. Capturing at the opening edge intentionally failed, with stale MREQ in all 56,100. The sweep's first stale case at 20 ns has an 83 ns Z80 refresh release and 20 ns of added input delay, leaving under 40 ns for the latch to settle before the next rise. Late-address cases are separate from stale MREQ.

Run with Icarus Verilog from the evidence directory. `EDGE_SAMPLE=0` selects Ferranti's macro, `1` selects the intentional opening-edge negative control (expect exit 1), and `2` selects the closing-edge approximation. Change `GATE_NS` to reproduce the table.

```sh
iverilog -Wall -g2012 -s bench -Pbench.GATE_NS=8.0 -Pbench.EDGE_SAMPLE=0 \
  -o /tmp/ferranti-clock-inhibit clock_inhibit.sv
vvp /tmp/ferranti-clock-inhibit
```

The source and the nominal simulations explain why the extra gate on the existing MREQ sample skips the 48K waits. The result supports qualifying a phase-correct latch as a new candidate. Exact margins remain unmeasured, and matching the early NOR alone cannot qualify a change to the full memory and port paths. Keep [ULA #3](https://github.com/emu198x/sinclair-zx-spectrum-ula/issues/3) open pending that qualification.
