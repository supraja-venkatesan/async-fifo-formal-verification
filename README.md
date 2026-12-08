# Async FIFO Verification, with Mutation Scoring

This is a dual-clock (asynchronous) FIFO written in SystemVerilog and verified two ways: a directed simulation testbench and a constrained-random UVM testbench. To see how good each testbench actually is, I injected nine deliberate RTL bugs (mutants) and graded each testbench on whether it catches them.

## Design

`async_fifo/rtl/async_fifo.sv`

- Separate write and read clocks, with asynchronous active-low resets
- Gray-coded pointers (AW+1 bits), each crossing the clock boundary through a 2-flop synchronizer
- `wfull` is computed in the write domain and `rempty` in the read domain, both registered
- `rdata` is registered, valid the cycle after an accepted read

## Testbenches

- **Directed** (`async_fifo/sim/tb_async_fifo.sv`, Icarus Verilog): two unrelated clocks (10 ns and 14 ns), fill past capacity, drain, 13 checks including a data comparison on every word read.
- **UVM, constrained-random** (`uvm/`, Verilator with Accellera UVM 2017): write and read agents (driver and monitor), a scoreboard with a reference queue, and a three-phase test: fill past capacity, random traffic in both directions, drain past empty.

## Results: mutation kill table

| Mutant | Bug | Directed sim | UVM random |
|---|---|---|---|
| mut01 | `wfull` compares only the top pointer bit | CAUGHT | CAUGHT |
| mut02 | `rempty` resets to 0 | missed | missed |
| mut03 | write accepted while full | CAUGHT | CAUGHT |
| mut04 | read accepted while empty | missed | CAUGHT |
| mut05 | stored data corrupted | CAUGHT | CAUGHT |
| mut06 | synchronizer reduced to a single stage | missed | missed |
| mut07 | `wfull` compares the stale write pointer | missed | CAUGHT |
| mut08 | write binary pointer not reset | CAUGHT | missed |
| mut09 | read address taken from the gray pointer | CAUGHT | CAUGHT |
| | **Bugs caught** | **5 / 9** | **6 / 9** |

The unmodified design passes both testbenches (no false alarms).

Notes:

- **Random stimulus found what the directed test missed.** The UVM test forces reads on an empty FIFO and back-to-back writes, which is why it catches mut04 and mut07.
- **mut08 looks like a simulator artifact, not a testbench weakness.** The directed testbench runs on Icarus, where an unreset register starts as `X` and trips the checks. UVM runs on Verilator, which is 2-state, so the same register starts at 0. I have not confirmed this by experiment yet.
- **mut02 is missed by both.** The testbenches only start driving after reset is released, so the first cycle after reset is never stressed.
- **mut06 is missed by both.** Neither simulator models metastability, so removing a synchronizer stage only changes latency. Bugs of this class need a structural CDC check or gate-level simulation.

## Limitations

- The UVM run is a single random seed on the default 8-deep, 8-bit instance, with random idle gaps as the only randomization. A "missed" on a subtle bug could be bad luck.
- The directed testbench has an idle cycle between operations and never reads from an empty FIFO.
- Nine mutants is a small set, and most are straightforward.

## Baseline: sync FIFO

`baseline_sync_fifo/` is a single-clock FIFO I built first, to get the testbench and mutant script working before taking on clock crossing. It has one mutant (corrupted stored data), which the directed testbench catches.

## Reproduce

Tools: Icarus Verilog for the directed testbench, plus Verilator and the Accellera UVM 2017 sources for the UVM run.

```bash
cd async_fifo

# single run of the directed testbench
iverilog -g2012 -o sim/tb.vvp rtl/async_fifo.sv sim/tb_async_fifo.sv && vvp sim/tb.vvp

# UVM testbench (a full run takes about an hour)
export UVM_HOME=/path/to/1800.2-2017-1.0/src
cd ../uvm
./run_uvm_mutants.sh
```

## Layout

```
async_fifo/            RTL, directed testbench, mutants
uvm/                   constrained-random UVM testbench (Verilator) and its mutant runner
baseline_sync_fifo/    the single-clock warm-up, with its own mutant
```