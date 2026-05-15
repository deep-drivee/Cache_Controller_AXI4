// ============================================================================
//  Functional Coverage Collector
//
//  Tracks:
//    1. Operation type (read / write)
//    2. Address index distribution (all 256 cache lines)
//    3. Word offset coverage (0x0, 0x4, 0x8, 0xC)
//    4. Cross coverage (operation × offset)
//    5. Back-to-back operation pairs
// ============================================================================
class cache_coverage extends uvm_subscriber #(cache_seq_item);
    `uvm_component_utils(cache_coverage)

    // Sampled fields
    bit        sampled_rw;
    bit [7:0]  sampled_index;
    bit [1:0]  sampled_offset;
    bit        prev_rw;
    bit        has_prev;

    // ── Covergroup: Cache Operations ──
    covergroup cg_cache_ops;

        cp_op_type: coverpoint sampled_rw {
            bins read  = {0};
            bins write = {1};
        }

        cp_index: coverpoint sampled_index {
            bins low     = {[0:63]};
            bins mid_low = {[64:127]};
            bins mid_hi  = {[128:191]};
            bins high    = {[192:255]};
            // Individual bins for first 16 indices (most tested)
            bins idx[] = {[0:15]};
        }

        cp_offset: coverpoint sampled_offset {
            bins word_0 = {2'b00};   // offset 0x0
            bins word_1 = {2'b01};   // offset 0x4
            bins word_2 = {2'b10};   // offset 0x8
            bins word_3 = {2'b11};   // offset 0xC
        }

        // Cross: every combination of operation × word offset
        cx_op_offset: cross cp_op_type, cp_offset;

    endgroup

    // ── Covergroup: Back-to-Back Operations ──
    covergroup cg_b2b;

        cp_prev_op: coverpoint prev_rw {
            bins read  = {0};
            bins write = {1};
        }

        cp_curr_op: coverpoint sampled_rw {
            bins read  = {0};
            bins write = {1};
        }

        // Cross: all 4 pairs (RR, RW, WR, WW)
        cx_consecutive: cross cp_prev_op, cp_curr_op;

    endgroup

    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_cache_ops = new();
        cg_b2b       = new();
        has_prev     = 0;
    endfunction

    // Called every time the monitor broadcasts a transaction
    function void write(cache_seq_item t);
        sampled_rw     = t.rw;
        sampled_index  = t.addr[11:4];
        sampled_offset = t.addr[3:2];

        cg_cache_ops.sample();

        if (has_prev) begin
            cg_b2b.sample();
        end

        prev_rw  = t.rw;
        has_prev = 1;
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("COV", "════════════════════════════════════════", UVM_NONE)
        `uvm_info("COV", $sformatf("  Functional Coverage Results"), UVM_NONE)
        `uvm_info("COV", $sformatf("  Cache Ops  : %.1f%%", cg_cache_ops.get_coverage()), UVM_NONE)
        `uvm_info("COV", $sformatf("  Back-to-B2B: %.1f%%", cg_b2b.get_coverage()), UVM_NONE)
        `uvm_info("COV", "════════════════════════════════════════", UVM_NONE)
    endfunction

endclass
