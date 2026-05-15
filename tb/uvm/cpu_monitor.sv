// ============================================================================
//  CPU Monitor — passively observes CPU interface, broadcasts transactions
// ============================================================================
class cpu_monitor extends uvm_monitor;
    `uvm_component_utils(cpu_monitor)

    virtual cache_if vif;

    // Analysis port — sends completed transactions to scoreboard & coverage
    uvm_analysis_port #(cache_seq_item) ap;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_config_db #(virtual cache_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface not set for cpu_monitor")
    endfunction

    task run_phase(uvm_phase phase);
        @(posedge vif.rst_n);

        forever begin
            cache_seq_item txn;
            txn = cache_seq_item::type_id::create("txn");
            collect_transaction(txn);
            ap.write(txn);  // broadcast to scoreboard + coverage
        end
    endtask

    task collect_transaction(cache_seq_item txn);
        // Wait for valid request
        @(posedge vif.clk);
        wait (vif.cpu_valid === 1'b1);

        // Capture request fields
        txn.addr  = vif.cpu_addr;
        txn.wdata = vif.cpu_wdata;
        txn.rw    = vif.cpu_rw;

        // Wait for ready (transaction completion)
        wait (vif.cpu_ready === 1'b1);
        @(posedge vif.clk);

        // Capture response
        txn.rdata     = vif.cpu_rdata;
        txn.completed = 1;

        `uvm_info("MON", txn.convert2string(), UVM_HIGH)
    endtask

endclass
