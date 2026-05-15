// ============================================================================
//  Cache Scoreboard — golden reference model with auto-checking
// ============================================================================
class cache_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(cache_scoreboard)

    uvm_analysis_imp #(cache_seq_item, cache_scoreboard) ap;

    // Golden reference memory (associative array — VCS supports this!)
    bit [31:0] golden_mem [int];

    int pass_count;
    int fail_count;
    int write_count;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        pass_count  = 0;
        fail_count  = 0;
        write_count = 0;
    endfunction

    // Look up expected value: if written before, return that; else return default
    function bit [31:0] get_expected(bit [31:0] addr);
        int word_addr = addr >> 2;
        if (golden_mem.exists(word_addr))
            return golden_mem[word_addr];
        else
            return word_addr;  // default: mem[i] = i (matches axi_ram_model init)
    endfunction

    // Called every time the monitor broadcasts a transaction
    function void write(cache_seq_item txn);
        if (txn.rw == 1) begin
            // ── WRITE: update golden model ──
            golden_mem[txn.addr >> 2] = txn.wdata;
            write_count++;
            `uvm_info("SCB", $sformatf("WRITE addr=0x%08h data=0x%08h [golden updated]",
                      txn.addr, txn.wdata), UVM_MEDIUM)
        end else begin
            // ── READ: compare against golden ──
            bit [31:0] expected = get_expected(txn.addr);
            if (txn.rdata === expected) begin
                pass_count++;
                `uvm_info("SCB", $sformatf("READ PASS addr=0x%08h got=0x%08h",
                          txn.addr, txn.rdata), UVM_HIGH)
            end else begin
                fail_count++;
                `uvm_error("SCB", $sformatf("READ FAIL addr=0x%08h got=0x%08h exp=0x%08h",
                           txn.addr, txn.rdata, expected))
            end
        end
    endfunction

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("SCB", "════════════════════════════════════════", UVM_NONE)
        `uvm_info("SCB", $sformatf("  Scoreboard Results"), UVM_NONE)
        `uvm_info("SCB", $sformatf("  Read checks PASSED : %0d", pass_count), UVM_NONE)
        `uvm_info("SCB", $sformatf("  Read checks FAILED : %0d", fail_count), UVM_NONE)
        `uvm_info("SCB", $sformatf("  Writes recorded    : %0d", write_count), UVM_NONE)
        `uvm_info("SCB", "════════════════════════════════════════", UVM_NONE)
        if (fail_count > 0)
            `uvm_error("SCB", "*** SCOREBOARD DETECTED FAILURES ***")
    endfunction

endclass
