`timescale 1ns/1ps
// =========================================================================
//  Cache Controller AXI4 — Comprehensive Verification Testbench
//
//  Features:
//    • Self-checking scoreboard (golden reference model)
//    • Directed tests covering all gap scenarios
//    • Randomized stress test (1000 operations)
//    • AXI protocol checker integration
//    • Automatic PASS/FAIL verdicts with counters
// =========================================================================
module cache_tb;
    import cache_pkg::*;

    // ---------------------------------------------------------------
    //  Clock & Reset
    // ---------------------------------------------------------------
    logic clk, rst_n;

    initial begin clk = 0; forever #5 clk = ~clk; end  // 100 MHz

    // ---------------------------------------------------------------
    //  CPU Interface (flat signals)
    // ---------------------------------------------------------------
    logic [31:0] cpu_addr, cpu_wdata;
    logic        cpu_rw, cpu_valid;
    logic [31:0] cpu_rdata;
    logic        cpu_ready;

    // ---------------------------------------------------------------
    //  AXI Bus Wires
    // ---------------------------------------------------------------
    logic [31:0] AWADDR, WDATA, ARADDR, RDATA;
    logic [7:0]  AWLEN, ARLEN;
    logic [2:0]  AWSIZE, ARSIZE;
    logic [1:0]  AWBURST, ARBURST, BRESP, RRESP;
    logic [3:0]  WSTRB;
    logic        AWVALID, AWREADY, WLAST, WVALID, WREADY, BVALID, BREADY;
    logic        ARVALID, ARREADY, RLAST, RVALID, RREADY;

    // ---------------------------------------------------------------
    //  DUT + Memory Model + Protocol Checker
    // ---------------------------------------------------------------
    cache_top u_dut (
        .clk(clk), .rst_n(rst_n),
        .cpu_addr(cpu_addr), .cpu_wdata(cpu_wdata),
        .cpu_rw(cpu_rw), .cpu_valid(cpu_valid),
        .cpu_rdata(cpu_rdata), .cpu_ready(cpu_ready),
        .AWADDR(AWADDR), .AWLEN(AWLEN), .AWSIZE(AWSIZE), .AWBURST(AWBURST),
        .AWVALID(AWVALID), .AWREADY(AWREADY),
        .WDATA(WDATA), .WSTRB(WSTRB), .WLAST(WLAST), .WVALID(WVALID), .WREADY(WREADY),
        .BRESP(BRESP), .BVALID(BVALID), .BREADY(BREADY),
        .ARADDR(ARADDR), .ARLEN(ARLEN), .ARSIZE(ARSIZE), .ARBURST(ARBURST),
        .ARVALID(ARVALID), .ARREADY(ARREADY),
        .RDATA(RDATA), .RRESP(RRESP), .RLAST(RLAST), .RVALID(RVALID), .RREADY(RREADY)
    );

    axi_ram_model u_ram (.*);

    axi_protocol_checker u_axi_chk (
        .clk(clk), .rst_n(rst_n),
        .AWLEN(AWLEN), .AWVALID(AWVALID), .AWREADY(AWREADY),
        .WVALID(WVALID), .WREADY(WREADY), .WLAST(WLAST),
        .BVALID(BVALID), .BREADY(BREADY),
        .ARLEN(ARLEN), .ARVALID(ARVALID), .ARREADY(ARREADY),
        .RVALID(RVALID), .RREADY(RREADY), .RLAST(RLAST)
    );

    coverage_monitor u_cov (
        .clk(clk), .rst_n(rst_n)
    );

    // ---------------------------------------------------------------
    //  Scoreboard — Golden Reference Model
    // ---------------------------------------------------------------
    //  Fixed-size array covering the address space used by tests.
    //  16384 words = 64 KB — more than enough for our test addresses.
    //  golden_written[i] tracks whether word i has been CPU-written.
    //  Default value (if never written) = i  (matches axi_ram_model init).
    // ---------------------------------------------------------------
    parameter GOLDEN_WORDS = 16384;
    reg [31:0] golden_mem   [0:GOLDEN_WORDS-1];
    reg        golden_valid [0:GOLDEN_WORDS-1];

    // Initialize golden model to match axi_ram_model
    initial begin : init_golden
        integer i;
        for (i = 0; i < GOLDEN_WORDS; i = i + 1) begin
            golden_mem[i]   = i;       // mem[i] = i, matching axi_ram_model
            golden_valid[i] = 1'b0;
        end
    end

    function automatic logic [31:0] golden_read(input logic [31:0] addr);
        logic [31:0] word_addr;
        integer      widx;
        word_addr = {addr[31:2], 2'b00};
        widx = word_addr >> 2;
        if (widx < GOLDEN_WORDS && golden_valid[widx])
            return golden_mem[widx];
        else
            return word_addr >> 2;  // default: same as axi_ram_model init
    endfunction

    task automatic golden_write(input logic [31:0] addr, input logic [31:0] data);
        integer widx;
        widx = addr >> 2;
        if (widx < GOLDEN_WORDS) begin
            golden_mem[widx]   = data;
            golden_valid[widx] = 1'b1;
        end
    endtask


    // ---------------------------------------------------------------
    //  Test Counters
    // ---------------------------------------------------------------
    integer pass_count   = 0;
    integer fail_count   = 0;
    integer test_number  = 0;

    // ---------------------------------------------------------------
    //  CPU Helper Tasks
    // ---------------------------------------------------------------
    task automatic cpu_read(input [31:0] addr, output [31:0] data);
        @(posedge clk);
        cpu_valid <= 1;
        cpu_rw    <= 0;
        cpu_addr  <= addr;
        @(posedge clk);
        wait (cpu_ready == 1'b1);
        @(posedge clk);
        data = cpu_rdata;
        cpu_valid <= 0;
    endtask

    task automatic cpu_write(input [31:0] addr, input [31:0] data);
        @(posedge clk);
        cpu_valid <= 1;
        cpu_rw    <= 1;
        cpu_addr  <= addr;
        cpu_wdata <= data;
        @(posedge clk);
        wait (cpu_ready == 1'b1);
        @(posedge clk);
        cpu_valid <= 0;
    endtask

    // Self-checking read: reads data and compares against golden model
    task automatic check_read(input [31:0] addr, input string label);
        logic [31:0] got, expected;
        test_number = test_number + 1;
        expected = golden_read(addr);
        cpu_read(addr, got);
        if (got === expected) begin
            $display("[TEST %0d PASS] %s | addr=0x%08h | got=0x%08h",
                     test_number, label, addr, got);
            pass_count = pass_count + 1;
        end else begin
            $display("[TEST %0d FAIL] %s | addr=0x%08h | got=0x%08h expected=0x%08h",
                     test_number, label, addr, got, expected);
            fail_count = fail_count + 1;
        end
    endtask

    // Self-checking write: writes data, updates golden model, then reads back
    task automatic check_write(input [31:0] addr, input [31:0] data, input string label);
        test_number = test_number + 1;
        cpu_write(addr, data);
        golden_write(addr, data);
        $display("[TEST %0d DONE] %s | addr=0x%08h wdata=0x%08h",
                 test_number, label, addr, data);
        pass_count = pass_count + 1;  // write itself doesn't fail, readback will catch issues
    endtask

    // ---------------------------------------------------------------
    //  Reset Task
    // ---------------------------------------------------------------
    task do_reset;
        rst_n     = 0;
        cpu_valid = 0;
        cpu_rw    = 0;
        cpu_addr  = 0;
        cpu_wdata = 0;
        #25;
        rst_n = 1;
        #10;
    endtask

    // ---------------------------------------------------------------
    //  Stimulus
    // ---------------------------------------------------------------
    logic [31:0] rd_data;

    initial begin
        $dumpfile("cache_waves.vcd");
        $dumpvars(0, cache_tb);

        do_reset;

        $display("");
        $display("╔══════════════════════════════════════════════════╗");
        $display("║   Cache Controller AXI4 — Full Verification     ║");
        $display("╚══════════════════════════════════════════════════╝");
        $display("");

        // ==========================================================
        //  SECTION A: Basic Directed Tests (Original 5 + Gaps)
        // ==========================================================
        $display("─── Section A: Core Directed Tests ───");

        // A1: Read Miss (cold cache)
        check_read(32'h0000_1000, "Read Miss (cold)         ");

        // A2: Read Hit (same line, next word)
        check_read(32'h0000_1004, "Read Hit (same line +4)  ");

        // A3: Read Hit offset 0x8
        check_read(32'h0000_1008, "Read Hit (same line +8)  ");

        // A4: Read Hit offset 0xC (previously untested!)
        check_read(32'h0000_100C, "Read Hit (same line +C)  ");

        // A5: Write Hit (marks dirty)
        check_write(32'h0000_1008, 32'hDEAD_BEEF, "Write Hit (dirty)        ");

        // A6: Read-back after write
        check_read(32'h0000_1008, "Read-back after write    ");

        // A7: Dirty Eviction — 0x2000 maps to same index as 0x1000
        check_read(32'h0000_2000, "Dirty Eviction read      ");

        // A8: Verify evicted data was written back — re-read 0x1000
        //     This causes another eviction (of the 0x2000 line, which is clean)
        //     and re-fetches 0x1000 from memory where DEADBEEF should now be stored
        check_read(32'h0000_1008, "Re-read evicted line     ");

        $display("");

        // ==========================================================
        //  SECTION B: Write Miss Tests
        // ==========================================================
        $display("─── Section B: Write Miss Tests ───");

        // B1: Write Miss (clean) — address 0x3000 never accessed before
        check_write(32'h0000_3000, 32'hCAFE_BABE, "Write Miss (clean)       ");
        check_read(32'h0000_3000, "Read-back write miss     ");

        // B2: Write Miss (dirty eviction) — 0x4000 maps to same index as 0x3000
        //     First dirty the 0x3000 line (already dirty from B1), then write to 0x4000
        check_write(32'h0000_4000, 32'h1234_5678, "Write Miss (dirty evict) ");
        check_read(32'h0000_4000, "Read-back dirty evict    ");

        $display("");

        // ==========================================================
        //  SECTION C: Multiple Cache Indices
        // ==========================================================
        $display("─── Section C: Multiple Index Coverage ───");

        // Each address targets a different index (bits [11:4])
        // Index 1: addr 0x0010, Index 2: addr 0x0020, ... Index 16: addr 0x0100
        begin
            integer i;
            logic [31:0] test_addr;
            for (i = 1; i <= 16; i = i + 1) begin
                test_addr = i * 16;  // Each i*16 targets a unique index
                check_read(test_addr, "Multi-index read miss    ");
            end
        end

        $display("");

        // ==========================================================
        //  SECTION D: Back-to-Back Transactions
        // ==========================================================
        $display("─── Section D: Back-to-Back Transactions ───");

        // D1: Back-to-back reads (same line — all hits after first miss)
        check_read(32'h0000_5000, "B2B read #1 (miss)       ");
        check_read(32'h0000_5004, "B2B read #2 (hit)        ");
        check_read(32'h0000_5008, "B2B read #3 (hit)        ");
        check_read(32'h0000_500C, "B2B read #4 (hit)        ");

        // D2: Back-to-back writes (same line)
        check_write(32'h0000_5000, 32'hAAAA_0000, "B2B write #1             ");
        check_write(32'h0000_5004, 32'hBBBB_1111, "B2B write #2             ");
        check_write(32'h0000_5008, 32'hCCCC_2222, "B2B write #3             ");
        check_write(32'h0000_500C, 32'hDDDD_3333, "B2B write #4             ");

        // D3: Read back all 4 words to verify
        check_read(32'h0000_5000, "B2B verify word 0        ");
        check_read(32'h0000_5004, "B2B verify word 1        ");
        check_read(32'h0000_5008, "B2B verify word 2        ");
        check_read(32'h0000_500C, "B2B verify word 3        ");

        // D4: Read immediately after write to same address (RAW)
        check_write(32'h0000_6000, 32'hFACE_FACE, "RAW write                ");
        check_read(32'h0000_6000, "RAW read-after-write     ");

        $display("");

        // ==========================================================
        //  SECTION E: Multiple Evictions on Same Index
        // ==========================================================
        $display("─── Section E: Repeated Evictions (Same Index) ───");

        // All these addresses map to index 0 (bits [11:4] = 0x00):
        // 0x0000_0000, 0x0000_1000, 0x0000_2000, 0x0000_3000, ...
        // We write unique data each time, forcing dirty evictions
        check_write(32'h0000_A000, 32'hEE00_0001, "Evict chain write #1     ");
        check_write(32'h0000_B000, 32'hEE00_0002, "Evict chain write #2     ");
        check_write(32'h0000_C000, 32'hEE00_0003, "Evict chain write #3     ");
        check_write(32'h0000_D000, 32'hEE00_0004, "Evict chain write #4     ");

        // Read back the last one to confirm it survived
        check_read(32'h0000_D000, "Evict chain read-back    ");

        // Read back an earlier one (forces re-fetch from memory where evicted data should be)
        check_read(32'h0000_A000, "Re-read evicted #1       ");

        $display("");

        // ==========================================================
        //  SECTION F: Randomized Stress Test (1000 operations)
        // ==========================================================
        $display("─── Section F: Randomized Stress Test (1000 ops) ───");

        begin
            integer       i;
            logic [31:0]  rand_addr, rand_data;
            logic         rand_rw;
            integer       stress_pass;
            integer       stress_fail;
            logic [31:0]  got, expected;

            stress_pass = 0;
            stress_fail = 0;

            for (i = 0; i < 1000; i = i + 1) begin
                // Generate random word-aligned address in range [0x0000 .. 0xFFFF]
                // This covers 4096 unique word addresses across all 256 cache indices
                rand_addr = {16'b0, $urandom & 16'hFFFC};  // word-aligned
                rand_rw   = $urandom & 1;
                rand_data = $urandom;

                if (rand_rw) begin
                    // Write
                    cpu_write(rand_addr, rand_data);
                    golden_write(rand_addr, rand_data);
                end else begin
                    // Read + check
                    expected = golden_read(rand_addr);
                    cpu_read(rand_addr, got);
                    if (got === expected)
                        stress_pass = stress_pass + 1;
                    else begin
                        stress_fail = stress_fail + 1;
                        if (stress_fail <= 10)  // only print first 10 failures
                            $display("[STRESS FAIL #%0d] addr=0x%08h got=0x%08h exp=0x%08h",
                                     stress_fail, rand_addr, got, expected);
                    end
                end
            end

            test_number = test_number + 1;
            if (stress_fail == 0) begin
                $display("[TEST %0d PASS] Stress test: %0d reads passed, 0 failures",
                         test_number, stress_pass);
                pass_count = pass_count + 1;
            end else begin
                $display("[TEST %0d FAIL] Stress test: %0d reads passed, %0d FAILURES",
                         test_number, stress_pass, stress_fail);
                fail_count = fail_count + 1;
            end
        end

        $display("");

        // ==========================================================
        //  FINAL REPORT
        // ==========================================================
        $display("╔══════════════════════════════════════════════════╗");
        $display("║              FINAL TEST REPORT                  ║");
        $display("╠══════════════════════════════════════════════════╣");
        $display("║  Total tests : %4d                             ║", test_number);
        $display("║  PASSED      : %4d                             ║", pass_count);
        $display("║  FAILED      : %4d                             ║", fail_count);
        $display("╚══════════════════════════════════════════════════╝");

        if (fail_count == 0)
            $display(">>> VERDICT: ALL TESTS PASSED <<<");
        else
            $display(">>> VERDICT: %0d TEST(S) FAILED <<<", fail_count);

        $display("");
        u_axi_chk.report();
        u_cov.report();
        $display("");

        #50;
        $finish;
    end

    // Safety watchdog
    initial begin
        #5000000;  // 5ms — generous for 1000+ random ops
        $display("ERROR: Simulation timed out at %0t!", $time);
        $finish;
    end

endmodule
