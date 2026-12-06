# Spectrum 128K, Jupiter Ace and Electron timing probes

1. In a disposable copy of Fuse 1.7.0, reuse the null UI keyboard and tape driver from `2026-11-04-dizzy-128k-loading/fuse-null-observer.patch`. Run the existing Float128k tape and observe the first display fetch, interrupt event and the probe's printed number. Compare with the strict Emu198x `machine-sinclair-zx-spectrum-128k/tests/float_bus.rs` tape replay on current main.
2. In Jupiter Ace #2523, inspect the latches and address multiplexing in the original circuitry and the vendored emulator. Reproduce a character RAM mutation between fetches using the existing machine stepping and framebuffer accessors, and record how it appears in the current renderer.
3. In Electron #2535, compare the contemporary measurements and Acorn timing notes with the mode-3 scanline and RAM wait logic. Derive a RAM-access probe with adjacent character-line and non-display controls. Change timing only after independent evidence identifies the affected window.

## Spectrum 128K

Using the same two 128K ROMs and the `Float128k.tap` shipped in Spectron, Fuse 1.7.0 and Emu198x main (`f627ddd24cdac13e335c0de52ce7c0b92bea0dae`) both printed `14364 128` as the first non-255 result. Emu198x's strict tape test and existing master-clock interrupt-edge test both passed.

| Fuse observation | T-state |
| --- | ---: |
| Nominal frame interrupt event | 0 |
| CPU dispatch of that event in the first frame | 8 |
| libspectrum raster top-left | 14362 |
| First bitmap byte read by the tape probe ($80), frame 1411 | 14364 |

As a phase control, I reran with Fuse's `--late-timings` option. The tape and the live bus read both moved to 14365, while the underlying libspectrum raster constant still printed 14362.

Fuse's nominal event timestamp and its CPU dispatch timestamp are distinct. Its `top_left_pixel` is a raster coordinate. The tape prints the byte its timed IN sampled, which on Fuse lands two T-states later. The agreement at 14364 answers the question of whether Fuse can satisfy the ROM/tape probe with that raster origin. It gives no hardware pin measurement for choosing Emu198x's absolute `/INT` phase. [Emu198x #2518](https://github.com/emu198x/emu198x/issues/2518) remains open for that alignment.

Apply the [existing null UI harness](2026-11-04-dizzy-128k-loading/fuse-null-observer.patch) and the [timing and ROM print observer](2026-12-06-spectrum128-ace-electron-probes/fuse-timing-observer.patch) to a disposable copy of Fuse 1.7.0. Build with libspectrum 1.6.0 and `--with-null-ui`. Use the [existing replay command](2026-11-04-dizzy-128k-loading/README.md#replay-fuse) with `DIZZY_FRAMES=1600`, the Float128K tape, and no `DIZZY_48BASIC`. PR records are decimal character bytes from ROM PC $09F4. The tape SHA-256 was `bb33aadc2cb354e2020768a0e8ce57a2b3383f64fee92dd7188c6d6c3214816f`.

## Jupiter Ace

The schematic shows the 74LS166 shift register. A contemporary circuit description explains that the selected eight dots load in parallel and shift out serially. A write after one glyph row has been fetched cannot alter pixels it already emitted. Video RAM priority and character RAM arbitration are separate questions for a cycle-exact test. MAME's vendor snapshot also renders through a screen update and supplies no fetch-edge oracle. See [Wenzel's redrawn 2114 schematic](https://k1.spdns.de/Vintage/Sinclair/80/Jupiter%20Ace/Circuit%20Diagrams/2006-03-18%20ACE%20Diagram%20%28original%20RAM%202114%29%20%5BWenzel%5D.pdf) and [the contemporary colour board article](https://www.jupiter-ace.co.uk/hardware_colour_board.html).

In standalone Jupiter Ace main `1c1fd078e32364d59c2564b9308c5a93c88eb416` the [debugger-write probe](2026-12-06-spectrum128-ace-electron-probes/ace-midframe-probe.rs) first renders the same lit glyph in the first and last character rows. It advances 32,448 T-states into the next frame, then clears that glyph's first row via the CPU-priority character RAM alias. Both pixels are black after the frame, where a scanout model would keep the earlier one lit and draw the later one black. Copy the probe to the machine crate's `tests/midframe_probe.rs` and run `cargo test --release --locked -p emu198x-machine-jupiter-ace --test midframe_probe -- --nocapture` to reproduce the failure. The poke isolates the renderer from Z80 bus collisions, and the half-frame split avoids assuming a precise within-cell edge. [Emu198x #2523](https://github.com/emu198x/emu198x/issues/2523) remains open for the scanout and exact latch timing.

## Electron

The Acorn service manual describes the 40 µs hold on data lines. The mode-specific reconstruction and real BASIC-loop timings distinguish the MODE 3 gap. The measured loop took 11.92 s on an Issue 2 and 11.94 s on an Issue 4. The reconstruction's contended-gap control took 14.34 s. The measurements support release between rows and after the final row, with the existing 1 MHz RAM access phase. See [Acorn Electron Service Manual §5.1](https://chrisacorns.computinghistory.org.uk/docs/Acorn/Manuals/Acorn_ElectronSM.pdf#page=13) and [Electron ULA notes §§4c and 11d](https://github.com/dbhq-uk/6502/blob/main/docs/electron/facts/ula.md).

The regression ROM executed `LDA $20` with the data access scheduled at the named scanline and horizontal phase. At line 8, master tick 20, the old gate took 62 ticks where 2 were expected. The fixed gate passed lines 7–10, 247–250 and 255, the odd 1 MHz phase, horizontal blanking, and MODE 0 and MODE 4 controls. This isolates the vertical gate from horizontal phasing and preserves the pre-existing scanline-zero convention. No exact physical phase is inferred from the loop benchmark. The machine and runtime suites passed 64 tests, and the stock OS/BASIC boot passed separately.
