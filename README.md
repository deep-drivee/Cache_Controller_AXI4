# 🏗️ AXI4 Cache Controller

A **4KB Direct-Mapped Write-Back Cache Controller** with a full AXI4 master interface, verified using both a custom self-checking testbench and a complete **UVM verification environment** on **Synopsys VCS**.

![SystemVerilog](https://img.shields.io/badge/SystemVerilog-IEEE_1800--2012-blue)
![VCS](https://img.shields.io/badge/Synopsys-VCS_U--2023.03-purple)
![UVM](https://img.shields.io/badge/UVM-1.2-green)
![Tests](https://img.shields.io/badge/Tests-49%2F49_PASSED-brightgreen)
![Coverage](https://img.shields.io/badge/Functional_Coverage-100%25-brightgreen)

---

## 📐 Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        cache_top                                │
│  ┌──────────┐    ┌──────────────┐    ┌──────────────────────┐   │
│  │          │    │              │    │                      │   │
│  │  SRAM    │◄──►│  Cache FSM   │◄──►│    AXI4 Master       │   │
│  │  Array   │    │  (7 states)  │    │  (6 states)          │   │
│  │          │    │              │    │                      │   │
│  └──────────┘    └──────────────┘    └──────────┬───────────┘   │
│       ▲               ▲                         │               │
│       │               │                         │  AXI4 Bus     │
└───────│───────────────│─────────────────────────│───────────────┘
        │               │                         │
   Data/Tag/V/D    CPU Interface              AW/W/B/AR/R
   128b + 20b      addr/wdata/rw              Channels
                   valid/ready
```

### Cache Parameters

| Parameter | Value | Description |
|---|---|---|
| Cache Size | 4 KB | Total cache capacity |
| Line Size | 16 bytes | 4 words per cache line |
| Associativity | Direct-Mapped | 1-way, simple tag compare |
| Write Policy | Write-Back + Write-Allocate | Dirty bit tracking |
| Address Width | 32-bit | Tag(20) + Index(8) + Offset(4) |
| Data Width | 32-bit | CPU word size |
| AXI Burst | INCR, 4 beats | Full cache line transfer |

### Cache FSM State Diagram

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> COMPARE_TAG : cpu_valid
    COMPARE_TAG --> IDLE : hit
    COMPARE_TAG --> WRITE_BACK : miss + dirty
    COMPARE_TAG --> ALLOCATE : miss + clean
    WRITE_BACK --> WB_WAIT : axi_req
    WB_WAIT --> ALLOCATE : axi_done
    ALLOCATE --> ALLOC_WAIT : axi_req
    ALLOC_WAIT --> RETRY : axi_done
    RETRY --> IDLE : complete
```

---

## 📁 Project Structure

```
Cache_Controller_AXI4/
├── rtl/                          # Synthesizable RTL
│   ├── cache_pkg.sv              # Parameters & type definitions
│   ├── sram_array.sv             # Tag/Data/Valid/Dirty memory arrays
│   ├── cache_fsm.sv              # 7-state cache controller FSM
│   ├── axi_master.sv             # AXI4 master (protocol-compliant)
│   └── cache_top.sv              # Top-level integration
│
├── tb/                           # Verification
│   ├── axi_ram_model.sv          # AXI4 slave memory model
│   ├── axi_protocol_checker.sv   # AXI VALID/READY rule checker
│   ├── coverage_monitor.sv       # FSM + performance metrics
│   ├── cache_tb.sv               # Self-checking testbench (49 tests)
│   └── uvm/                      # UVM Verification Environment
│       ├── cache_if.sv           # Virtual interface
│       ├── cache_seq_item.sv     # Constrained-random transaction
│       ├── cpu_driver.sv         # Pin-level stimulus driver
│       ├── cpu_monitor.sv        # Passive bus monitor
│       ├── cpu_agent.sv          # UVM agent
│       ├── cache_scoreboard.sv   # Golden reference model
│       ├── cache_coverage.sv     # SV covergroup (operation × address)
│       ├── cache_env.sv          # UVM environment
│       ├── cache_sequences.sv    # Directed + Random + Stress sequences
│       ├── cache_tests.sv        # 4 test classes
│       ├── cache_uvm_pkg.sv      # Package
│       └── cache_uvm_tb_top.sv   # Top-level UVM testbench
│
├── sim/                          # Simulation scripts
│   ├── Makefile                  # Multi-tool Makefile (VCS/Questa/iverilog)
│   └── uvm_filelist.f            # VCS file list
│
└── README.md
```

---

## 🧪 Verification Results

### Flat Testbench — 49 Tests

| Section | Tests | Description | Status |
|---|---|---|---|
| **A: Core Directed** | 8 | Read miss/hit (all offsets), write, eviction | ✅ PASS |
| **B: Write Miss** | 4 | Clean & dirty write-miss + read-back | ✅ PASS |
| **C: Multi-Index** | 16 | 16 different cache indices | ✅ PASS |
| **D: Back-to-Back** | 13 | B2B reads/writes, RAW hazard | ✅ PASS |
| **E: Eviction Chain** | 6 | 4 chained dirty evictions | ✅ PASS |
| **F: Random Stress** | 1 | 1000 random ops (scoreboard-checked) | ✅ PASS |
| **AXI Protocol** | — | VALID/READY + burst length checks | ✅ 0 violations |

### UVM Testbench — VCS Coverage

| Test | Ops | Read Checks | Failures | Functional Coverage |
|---|---|---|---|---|
| Directed | 26 | 15 | 0 | 77.5% |
| Random | 1000 | 495 | 0 | 100% |
| Stress | 500 | 252 | 0 | 77.5% |
| **Full Regression** | **1526** | **763** | **0** | **100%** |

### VCS Code Coverage (Merged, 4 runs)

| Metric | Score |
|---|---|
| **Functional (covergroup)** | **100%** |
| Line | 91.20% |
| Toggle | 82.13% |
| Branch | 77.11% |
| FSM | 66.67% |
| Condition | 61.54% |
| **Overall** | **79.77%** |

---

## 🚀 Quick Start

### Prerequisites
- **Icarus Verilog** (local) or **Synopsys VCS** (full UVM + coverage)

### Run with Icarus Verilog (local)
```bash
cd sim
make iverilog
```

### Run with VCS (full UVM regression + coverage)
```bash
cd sim
make cov_full
# View coverage report
firefox cov_report/dashboard.html
```

### Available Makefile Targets

| Target | Tool | Description |
|---|---|---|
| `make iverilog` | Icarus | Quick 49-test run |
| `make vcs` | VCS | Flat testbench |
| `make uvm` | VCS+UVM | Full regression |
| `make uvm_directed` | VCS+UVM | Directed test only |
| `make uvm_random` | VCS+UVM | 1000 random ops |
| `make uvm_stress` | VCS+UVM | 500 eviction-heavy ops |
| `make cov_full` | VCS+UVM | All tests + merged coverage report |
| `make questa` | Questa | ModelSim/Questa batch |

---

## 🔧 Key Design Decisions

1. **Registered AXI VALID outputs** — `AWVALID`, `ARVALID`, `WVALID` are driven from `always_ff` and only deassert after handshake, satisfying AXI spec A3.3.1.

2. **Registered `axi_done` pulse** — Breaks the combinational feedback loop between `cache_fsm` and `axi_master` that caused simulation hangs in earlier iterations.

3. **WB_WAIT / ALLOC_WAIT states** — Dedicated wait states prevent the FSM from re-entering AXI request states before the previous transaction completes.

4. **Protocol-compliant slave model** — `ARREADY` gated by `!reading`, `AWREADY` gated by `!b_pending`, ensuring proper AXI ordering.

---

## 📄 License

This project is for educational and portfolio purposes.
