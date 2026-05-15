// ============================================================================
//  Cache Tests — UVM test classes
// ============================================================================

// ─────────────────────────────────────────────────────────────────────────────
//  Base Test — common setup for all tests
// ─────────────────────────────────────────────────────────────────────────────
class cache_base_test extends uvm_test;
    `uvm_component_utils(cache_base_test)

    cache_env env;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = cache_env::type_id::create("env", this);
    endfunction

    function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        uvm_top.print_topology();
    endfunction

endclass

// ─────────────────────────────────────────────────────────────────────────────
//  Directed Test — runs corner-case directed scenarios
// ─────────────────────────────────────────────────────────────────────────────
class cache_directed_test extends cache_base_test;
    `uvm_component_utils(cache_directed_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        cache_directed_seq seq;
        phase.raise_objection(this);

        seq = cache_directed_seq::type_id::create("seq");
        seq.start(env.agent.seqr);

        #100;
        phase.drop_objection(this);
    endtask

endclass

// ─────────────────────────────────────────────────────────────────────────────
//  Random Test — constrained-random operations
// ─────────────────────────────────────────────────────────────────────────────
class cache_random_test extends cache_base_test;
    `uvm_component_utils(cache_random_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        cache_random_seq seq;
        phase.raise_objection(this);

        seq = cache_random_seq::type_id::create("seq");
        seq.randomize() with { num_ops == 1000; };
        seq.start(env.agent.seqr);

        #100;
        phase.drop_objection(this);
    endtask

endclass

// ─────────────────────────────────────────────────────────────────────────────
//  Stress Test — eviction pressure on conflicting addresses
// ─────────────────────────────────────────────────────────────────────────────
class cache_stress_test extends cache_base_test;
    `uvm_component_utils(cache_stress_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        cache_stress_seq seq;
        phase.raise_objection(this);

        seq = cache_stress_seq::type_id::create("seq");
        seq.start(env.agent.seqr);

        #100;
        phase.drop_objection(this);
    endtask

endclass

// ─────────────────────────────────────────────────────────────────────────────
//  Full Regression — runs all three sequences back-to-back
// ─────────────────────────────────────────────────────────────────────────────
class cache_full_test extends cache_base_test;
    `uvm_component_utils(cache_full_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        cache_directed_seq dir_seq;
        cache_random_seq   rnd_seq;
        cache_stress_seq   str_seq;

        phase.raise_objection(this);

        `uvm_info("TEST", "══ Running DIRECTED sequence ══", UVM_NONE)
        dir_seq = cache_directed_seq::type_id::create("dir_seq");
        dir_seq.start(env.agent.seqr);

        `uvm_info("TEST", "══ Running RANDOM sequence (1000 ops) ══", UVM_NONE)
        rnd_seq = cache_random_seq::type_id::create("rnd_seq");
        rnd_seq.randomize() with { num_ops == 1000; };
        rnd_seq.start(env.agent.seqr);

        `uvm_info("TEST", "══ Running STRESS sequence (500 ops) ══", UVM_NONE)
        str_seq = cache_stress_seq::type_id::create("str_seq");
        str_seq.start(env.agent.seqr);

        #200;
        phase.drop_objection(this);
    endtask

endclass
