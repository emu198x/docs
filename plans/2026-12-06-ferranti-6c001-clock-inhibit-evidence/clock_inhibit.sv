`timescale 1ns/1ps

// LD6790/ULA6C001/2, bottom middle macro. C low makes Q follow D.
module ferranti_dc #(
    parameter realtime GATE_NS = 8.0
) (
    input wire d,
    input wire c,
    output wire q_n
);
    wire inhibit_q;
    wire inhibit_q_n;
    wire q;
    nor #(GATE_NS) (inhibit_q, d, c);
    nor #(GATE_NS) (inhibit_q_n, inhibit_q, c);
    nor #(GATE_NS) (q, inhibit_q, q_n);
    nor #(GATE_NS) (q_n, inhibit_q_n, q);
endmodule

// The MREQ-dependent NOR of LD6790/ULA6C001/1. This is the part of
// the clock-inhibit circuit sensitized by the disputed bench stimulus.
// The bench supplies the other qualifiers and observes this branch alone.
module mreq_branch #(
    parameter realtime GATE_NS = 8.0,
    parameter integer EDGE_SAMPLE = 0
) (
    input wire mreq_n,
    input wire latch_c,
    input wire clock_phase_inhibit,
    input wire iorq_latch_inhibit,
    input wire other_inhibit,
    output wire mreq_q_n,
    output wire hold
);
    if (EDGE_SAMPLE == 1) begin
        reg q;
        always @(negedge latch_c)
            q <= mreq_n;
        assign mreq_q_n = ~q;
    end else if (EDGE_SAMPLE == 2) begin
        reg q;
        always @(posedge latch_c)
            q <= mreq_n;
        assign mreq_q_n = ~q;
    end else begin
        ferranti_dc #(GATE_NS) macro_cell(mreq_n, latch_c, mreq_q_n);
    end
    nor #(GATE_NS) (hold, mreq_q_n, clock_phase_inhibit,
                   iorq_latch_inhibit, other_inhibit);
endmodule

module bench;
    localparam realtime HALF_T = 1000.0 / 7.0;
    parameter realtime GATE_NS = 8.0;
    parameter integer EDGE_SAMPLE = 0;

    reg mreq_n = 0;
    reg iorq_n = 1;
    reg c = 1;
    reg contend_address = 0;
    reg video_window = 0;
    wire iorq_q_n;
    wire mreq_q_n;
    wire hold;

    ferranti_dc #(GATE_NS) io_latch(iorq_n, c, iorq_q_n);
    mreq_branch #(GATE_NS, EDGE_SAMPLE) probe(
        mreq_n, c, ~c, iorq_q_n, ~(contend_address && video_window),
        mreq_q_n, hold
    );

    integer stale = 0;
    integer late = 0;
    integer cases = 0;

    task automatic check_first_fall(
        input integer release_ns,
        input integer address_ns,
        input integer mreq_pad_ns,
        input integer address_pad_ns,
        input bit port_cycle
    );
        // Stable refresh from the preceding M1, outside the sensitized branch.
        c = 1;
        mreq_n = 0;
        iorq_n = 1;
        contend_address = 0;
        video_window = 0;
        #(HALF_T);
        // T4 down (Fig. 5 item 12). Deassert refresh /MREQ during this low
        // phase. An address update is relative to the *next* T1 rise.
        c = 0;
        fork
            #(release_ns + mreq_pad_ns) mreq_n = 1;
            #(HALF_T + address_ns + address_pad_ns) contend_address = 1;
            #(HALF_T) begin
                c = 1;
                video_window = 1;
            end
        join
        // Address path selected for $4001 or for $40FE before /IORQ asserts.
        // Check just before T1 would fall. An enabled gate now holds it high.
        #(HALF_T - address_ns - address_pad_ns - 0.001);
        if (mreq_q_n !== 1'b0) begin
            if (stale == 0)
                $display("first stale MREQ: %s release=%0d addr=%0d pad=%0d ns",
                         port_cycle ? "port" : "M1", release_ns, address_ns, mreq_pad_ns);
            stale++;
        end else if (hold !== 1'b1) begin
            if (late == 0)
                $display("first late decode: %s release=%0d addr=%0d pad=%0d ns",
                         port_cycle ? "port" : "M1", release_ns, address_ns, address_pad_ns);
            late++;
        end
        video_window = 0;
        c = 0;
        // M1 asserts /MREQ after its T1 fall. An I/O read asserts /IORQ
        // after the T2 rise (Fig. 7), so leave both inactive during T1.
        if (port_cycle) begin
            #(HALF_T) c = 1;
            #75 iorq_n = 0;
            #(HALF_T - 75) c = 0;
        end else begin
            #85 mreq_n = 0;
        end
        #(HALF_T);
        c = 1;
        #(GATE_NS * 4.0);
        video_window = 1;
        #(GATE_NS + 0.001);
        if (EDGE_SAMPLE != 1 && hold !== 1'b0)
            $fatal(1, "committed bus cycle re-armed the early branch");
    endtask

    initial begin
        for (integer port = 0; port < 2; port++)
            for (integer release_ns = 1; release_ns <= 85; release_ns++)
                for (integer addr = 1; addr <= 110; addr++)
                    for (integer skew = 0; skew <= 20; skew += 10) begin
                        // Both pads receive the same added delay here. Gates
                        // are varied separately across bench builds.
                        check_first_fall(release_ns, addr, skew, skew, port != 0);
                        cases++;
                    end
        $display("gate=%0.1f ns edge=%0d case_count=%0d armed=%0d stale=%0d late=%0d",
                 GATE_NS, EDGE_SAMPLE, cases, cases - stale - late, stale, late);
        if (GATE_NS == 8.0 && (stale != 0 || late != 0))
            $fatal(1, "8 ns check failed: the first clock edge must be held in all cases");
        $finish;
    end
endmodule
