use emu198x_machine_jupiter_ace::{FB_HEIGHT, FB_WIDTH, JupiterAce, TSTATES_PER_FRAME};
use emu198x_z80_cadence::Z80Machine;

#[test]
fn midframe_character_ram_write_leaves_earlier_pixels_unchanged() {
    let mut machine = JupiterAce::new(vec![0x76; 8192], 0).expect("HALT fixture");
    for row in 0..24 {
        machine.poke(0x2400 + row * 32, 1);
    }
    machine.poke(0x2c08, 0x80);
    machine.run_frame();
    let first = ((FB_HEIGHT - 192) / 2 * FB_WIDTH + (FB_WIDTH - 256) / 2) as usize;
    let last = first + 23 * 8 * FB_WIDTH as usize;
    assert_eq!(machine.framebuffer()[first], 0xffcfcfcf);
    assert_eq!(machine.framebuffer()[last], 0xffcfcfcf);

    machine.advance_tstates(u64::from(TSTATES_PER_FRAME / 2));
    machine.poke(0x2808, 0);
    assert_eq!(machine.peek_memory(0x2808), 0);
    machine.run_frame();

    let pixels = (machine.framebuffer()[first], machine.framebuffer()[last]);
    eprintln!("first and last character rows: {:08x} {:08x}", pixels.0, pixels.1);
    assert_eq!(pixels, (0xffcfcfcf, 0xff000000));
}
