`timescale 1ns/1ps
//
// Coverage Monitor for Cache Controller AXI4
//
// Tracks FSM state coverage, cache hit/miss statistics,
// AXI transaction counts, and reports coverage metrics
// at end of simulation.
//
// Uses hierarchical references to access DUT internals.
//
module coverage_monitor (
    input logic clk,
    input logic rst_n
);

    // ---------------------------------------------------------------
    //  FSM State Coverage — Cache FSM
    // ---------------------------------------------------------------
    //  States: IDLE(0), COMPARE_TAG(1), WRITE_BACK(2), WB_WAIT(3),
    //          ALLOCATE(4), ALLOC_WAIT(5), RETRY(6)
    // ---------------------------------------------------------------
    parameter CACHE_FSM_STATES = 7;
    reg [CACHE_FSM_STATES-1:0] cache_state_seen;
    reg [31:0] cache_state_count [0:CACHE_FSM_STATES-1];

    // ---------------------------------------------------------------
    //  FSM State Coverage — AXI Master
    // ---------------------------------------------------------------
    //  States: IDLE(0), AW_STATE(1), W_STATE(2), B_STATE(3),
    //          AR_STATE(4), R_STATE(5)
    // ---------------------------------------------------------------
    parameter AXI_FSM_STATES = 6;
    reg [AXI_FSM_STATES-1:0] axi_state_seen;
    reg [31:0] axi_state_count [0:AXI_FSM_STATES-1];

    // ---------------------------------------------------------------
    //  Cache Performance Counters
    // ---------------------------------------------------------------
    integer total_cpu_reads;
    integer total_cpu_writes;
    integer read_hits;
    integer read_misses;
    integer write_hits;
    integer write_misses;
    integer dirty_evictions;
    integer clean_misses;
    integer total_axi_reads;
    integer total_axi_writes;

    // State names for reporting
    reg [12*8-1:0] cache_state_names [0:6];
    reg [12*8-1:0] axi_state_names   [0:5];

    initial begin
        cache_state_names[0] = "IDLE        ";
        cache_state_names[1] = "COMPARE_TAG ";
        cache_state_names[2] = "WRITE_BACK  ";
        cache_state_names[3] = "WB_WAIT     ";
        cache_state_names[4] = "ALLOCATE    ";
        cache_state_names[5] = "ALLOC_WAIT  ";
        cache_state_names[6] = "RETRY       ";
        axi_state_names[0]   = "IDLE        ";
        axi_state_names[1]   = "AW_STATE    ";
        axi_state_names[2]   = "W_STATE     ";
        axi_state_names[3]   = "B_STATE     ";
        axi_state_names[4]   = "AR_STATE    ";
        axi_state_names[5]   = "R_STATE     ";
    end

    // Internal signal references via hierarchy
    wire [2:0] cache_state = cache_tb.u_dut.u_cache_fsm.state;
    wire [2:0] axi_state   = cache_tb.u_dut.u_axi_master.state;
    wire       cpu_valid    = cache_tb.cpu_valid;
    wire       cpu_rw       = cache_tb.cpu_rw;
    wire       cpu_ready    = cache_tb.cpu_ready;
    wire       sram_rvalid  = cache_tb.u_dut.u_cache_fsm.sram_rvalid;
    wire       sram_rdirty  = cache_tb.u_dut.u_cache_fsm.sram_rdirty;

    wire [19:0] sram_rtag  = cache_tb.u_dut.u_cache_fsm.sram_rtag;
    wire [19:0] curr_tag   = cache_tb.u_dut.u_cache_fsm.curr_tag;

    wire       arvalid     = cache_tb.ARVALID;
    wire       arready     = cache_tb.ARREADY;
    wire       awvalid     = cache_tb.AWVALID;
    wire       awready     = cache_tb.AWREADY;

    // Previous state for edge detection
    reg [2:0] cache_state_prev;
    reg       cpu_ready_prev;

    initial begin : init_counters
        integer i;
        cache_state_seen = 0;
        axi_state_seen   = 0;
        total_cpu_reads  = 0;
        total_cpu_writes = 0;
        read_hits        = 0;
        read_misses      = 0;
        write_hits       = 0;
        write_misses     = 0;
        dirty_evictions  = 0;
        clean_misses     = 0;
        total_axi_reads  = 0;
        total_axi_writes = 0;
        cache_state_prev = 0;
        cpu_ready_prev   = 0;
        for (i = 0; i < CACHE_FSM_STATES; i = i + 1)
            cache_state_count[i] = 0;
        for (i = 0; i < AXI_FSM_STATES; i = i + 1)
            axi_state_count[i] = 0;
    end

    // ---------------------------------------------------------------
    //  Sampling — runs every clock cycle
    // ---------------------------------------------------------------
    always @(posedge clk) begin
        if (rst_n) begin
            // --- FSM state coverage ---
            if (cache_state < CACHE_FSM_STATES) begin
                cache_state_seen[cache_state] = 1'b1;
                cache_state_count[cache_state] = cache_state_count[cache_state] + 1;
            end
            if (axi_state < AXI_FSM_STATES) begin
                axi_state_seen[axi_state] = 1'b1;
                axi_state_count[axi_state] = axi_state_count[axi_state] + 1;
            end

            // --- Cache hit/miss tracking ---
            // Detect COMPARE_TAG → IDLE (hit) or COMPARE_TAG → WRITE_BACK/ALLOCATE (miss)
            if (cache_state_prev == 3'd1) begin // was COMPARE_TAG
                if (cache_state == 3'd0) begin // → IDLE = HIT
                    if (!cpu_rw)
                        read_hits = read_hits + 1;
                    else
                        write_hits = write_hits + 1;
                end
                else if (cache_state == 3'd2) begin // → WRITE_BACK = dirty miss
                    dirty_evictions = dirty_evictions + 1;
                    if (!cpu_rw)
                        read_misses = read_misses + 1;
                    else
                        write_misses = write_misses + 1;
                end
                else if (cache_state == 3'd4) begin // → ALLOCATE = clean miss
                    clean_misses = clean_misses + 1;
                    if (!cpu_rw)
                        read_misses = read_misses + 1;
                    else
                        write_misses = write_misses + 1;
                end
            end

            // --- CPU transaction counting (on cpu_ready rising edge) ---
            if (cpu_ready && !cpu_ready_prev) begin
                if (!cpu_rw)
                    total_cpu_reads = total_cpu_reads + 1;
                else
                    total_cpu_writes = total_cpu_writes + 1;
            end

            // --- AXI burst counting ---
            if (arvalid && arready)
                total_axi_reads = total_axi_reads + 1;
            if (awvalid && awready)
                total_axi_writes = total_axi_writes + 1;

            cache_state_prev <= cache_state;
            cpu_ready_prev   <= cpu_ready;
        end
    end

    // ---------------------------------------------------------------
    //  Coverage Report — call from testbench at end of simulation
    // ---------------------------------------------------------------
    task report;
        integer i;
        integer covered;
        integer total_ops;
        integer total_hits;
        integer total_misses;

        $display("");
        $display("╔══════════════════════════════════════════════════╗");
        $display("║            COVERAGE & METRICS REPORT            ║");
        $display("╚══════════════════════════════════════════════════╝");

        // --- Cache FSM State Coverage ---
        $display("");
        $display("── Cache FSM State Coverage ──");
        covered = 0;
        for (i = 0; i < CACHE_FSM_STATES; i = i + 1) begin
            if (cache_state_seen[i]) begin
                $display("  [HIT ] %0s : %0d cycles", cache_state_names[i], cache_state_count[i]);
                covered = covered + 1;
            end else begin
                $display("  [MISS] %0s : 0 cycles", cache_state_names[i]);
            end
        end
        $display("  Coverage: %0d / %0d states (%0d%%)",
                 covered, CACHE_FSM_STATES, (covered * 100) / CACHE_FSM_STATES);

        // --- AXI Master State Coverage ---
        $display("");
        $display("── AXI Master State Coverage ──");
        covered = 0;
        for (i = 0; i < AXI_FSM_STATES; i = i + 1) begin
            if (axi_state_seen[i]) begin
                $display("  [HIT ] %0s : %0d cycles", axi_state_names[i], axi_state_count[i]);
                covered = covered + 1;
            end else begin
                $display("  [MISS] %0s : 0 cycles", axi_state_names[i]);
            end
        end
        $display("  Coverage: %0d / %0d states (%0d%%)",
                 covered, AXI_FSM_STATES, (covered * 100) / AXI_FSM_STATES);

        // --- Cache Performance ---
        $display("");
        $display("── Cache Performance ──");
        total_ops    = total_cpu_reads + total_cpu_writes;
        total_hits   = read_hits + write_hits;
        total_misses = read_misses + write_misses;
        $display("  CPU Reads       : %0d", total_cpu_reads);
        $display("  CPU Writes      : %0d", total_cpu_writes);
        $display("  Total CPU Ops   : %0d", total_ops);
        $display("  ──────────────────────");
        $display("  Read Hits       : %0d", read_hits);
        $display("  Read Misses     : %0d", read_misses);
        $display("  Write Hits      : %0d", write_hits);
        $display("  Write Misses    : %0d", write_misses);
        $display("  ──────────────────────");
        $display("  Total Hits      : %0d", total_hits);
        $display("  Total Misses    : %0d", total_misses);
        $display("  Dirty Evictions : %0d", dirty_evictions);
        $display("  Clean Misses    : %0d", clean_misses);
        if (total_ops > 0)
            $display("  Hit Rate        : %0d%%", (total_hits * 100) / total_ops);

        // --- AXI Bus Activity ---
        $display("");
        $display("── AXI Bus Activity ──");
        $display("  AXI Read Bursts  : %0d", total_axi_reads);
        $display("  AXI Write Bursts : %0d", total_axi_writes);
        $display("  Total AXI Bursts : %0d", total_axi_reads + total_axi_writes);
        $display("");
    endtask

endmodule
