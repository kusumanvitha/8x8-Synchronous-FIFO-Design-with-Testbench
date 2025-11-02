# 8×8 Synchronous FIFO Design (Verilog)

## Project Overview
This repository implements an **8 × 8 synchronous FIFO** in Verilog:
- **Depth** = 8 entries
- **Data width** = 8 bits
- **Clock domain** = single synchronous clock (single-clock FIFO)
- Flags: `full`, `empty`
- Files in this repo: `src/sync_fifo.v`, `tb/tb_sync_fifo.v`, `sim/tb_behav.wcfg`, `waveform.jpg`, `schematic_design.png`, `synthesis_design.png`

---

## Files
- `src/sync_fifo.v` — RTL for the synchronous FIFO
- `tb/tb_sync_fifo.v` — Testbench with randomized write/read behavior
- `sim/tb_behav.wcfg` — Waveform config for Vivado (optional)
- `waveform.jpg` — Screenshot of simulation waveforms (provided)
- `schematic_design.png` — RTL schematic
- `synthesis_design.png` — Post-synthesis view
- `README.md` — This document
- `.gitignore` — Project ignore file

---

## Design summary
- Memory: `fifo[0..7]`, each `8` bits wide → total storage = `8 × 8 = 64 bits = 8 bytes`.
- Write pointer `wptr` and read pointer `rptr` are implemented with one extra MSB bit to detect full vs empty.
  - Address bits = `ADDR_WIDTH = ceil(log2(DEPTH)) = 3` (for DEPTH=8)
  - Pointer stored width = `ADDR_WIDTH + 1 = 4` bits (extra MSB used to detect wrap vs no-wrap)

### Flag logic (common pattern used)
- `empty` when `wptr == rptr`
- `full` when `wptr[ADDR_WIDTH-1:0] == rptr[ADDR_WIDTH-1:0]` **and** `wptr[ADDR_WIDTH] != rptr[ADDR_WIDTH]`  
  (i.e., same low-address but MSB differs → write pointer has wrapped once further than read pointer)

---

## Detailed calculations & examples

> **Assumption from your waveform:** Clock toggling shows half period ~10 ns (clock flips every 10 ns) ⇒ full period T = 20 ns ⇒ Clock frequency `f = 1/T = 50 MHz`.  
> If your simulation uses different clock settings, replace T with your actual period.

### 1) Pointer behavior & indices
Pointers are 4-bit values for internal tracking (for DEPTH=8):
- `wptr` = [msb, a2, a1, a0]
- lower 3 bits index memory location `fifo[a2:a0]`
- msb used only for wrap detection

**Example sequence**
- Reset: `wptr = 0000`, `rptr = 0000` ⇒ FIFO empty.
- Write 1st word: `wptr -> 0001` (index 001)
- After 7 more writes (8 total): `wptr -> 1000` (lower bits `000`, msb=1)
  - `rptr` still `0000` ⇒ `wptr[2:0] == rptr[2:0]` but `wptr[3] != rptr[3]` ⇒ **full**.
- After a read: `rptr -> 0001` ⇒ `full` deasserts (msb compares change), occupancy decreases.

### 2) Occupancy calculation
Let `W = wptr` and `R = rptr`. Use low bits and msb to compute occupancy (in words):

Define:
- `w_low = W[ADDR_WIDTH-1:0]`
- `r_low = R[ADDR_WIDTH-1:0]`
- `w_msb = W[ADDR_WIDTH]`
- `r_msb = R[ADDR_WIDTH]`

If `w_msb == r_msb`:
occupancy = w_low - r_low (if w_low >= r_low)
If `w_msb != r_msb`:
occupancy = DEPTH - (r_low - w_low)

**Numeric examples (DEPTH = 8):**
- `W = 0101 (5)` and `R = 0010 (2)` → msb equal (0) → occupancy = 5 - 2 = 3 entries.
- `W = 1000 (msb=1, low=000)` and `R = 0000 (msb=0, low=000)` → msb diff → occupancy = 8 - (0 - 0) = 8 (full).

### 3) Timing / throughput / latency
- Clock period `Tclk = 20 ns` (based on waveform)
- Clock frequency `fclk = 50 MHz`

**Throughput (best-case):**
- One word per clock cycle (if `wr_en` or `rd_en` asserted every cycle)
- Word size = 8 bits → data rate per channel = `8 bits / 20 ns = 8 × 50e6 = 400 Mbps`
- If both write and read happen every cycle: aggregate transfer internal = 1 write + 1 read per cycle (useful for streaming scenarios).

**Time to fill FIFO:**
- Fill from empty to full requires `DEPTH` writes = `8 × 20 ns = 160 ns`.

**Time to empty FIFO (if reads only):**
- `8 × 20 ns = 160 ns`.

**Latency (write to its eventual read):**
- If data is written into position `i` and read when occupancy ahead `k` entries have been consumed, latency = `k × Tclk`.  
- Example: if FIFO holds 3 entries between a write and its read ⇒ latency = `3 × 20 ns = 60 ns`.

### 4) Example using your waveform (how to estimate)
From the waveform screenshot:
- Look at a particular `din` hex value written at time t1 (when `wr_en=1`).
- Locate the time when the same value appears on `dout` (when `rd_en=1`) and measure time difference Δt.
- Convert Δt into cycles: `cycles = Δt / Tclk`.
- Occupancy at any time can be estimated by counting writes minus reads between times.

---

## Waveform violations, hazards & fixes
When you examine a waveform you might see **abnormal behavior** or **timing issues**. Below are common problems, what they look like in waveforms, and how to fix them.

### A. Setup / Hold violations (timing)
**Symptom in waveform:**
- Flag or data shows metastable or inconsistent value after a clock edge.
- Unexpected value on `dout` or `full` toggling late.

**Cause:**
- Signals (`wr_en`, `rd_en`, `din`) change very close to the clock edge (violating setup/hold).

**Fixes:**
- Ensure all control/data signals are stable for a safe window before clock edge.
- Register asynchronous inputs before sampling (use input synchronizers).
- In testbench, change stimulus transitions to occur synchronized to edges (e.g., change only on falling edge if sampling on rising).

### B. Read and write on same index (race)
**Symptom:**
- A data written and read in same cycle may appear as glitch or wrong value if pointer update order not controlled.

**Cause:**
- Using combinational logic that computes flags from both updated pointers within same always block without using next-state logic.

**Fixes:**
- Compute `next_wptr` and `next_rptr` first, then update `full/empty` from those next state values (or update flags in next cycle).
- Use non-blocking assignments in sequential `always @(posedge clk)` to ensure pointer updates occur in one delta cycle and flags evaluate based on stable registers.

### C. Flag glitch or wrong assertion
**Symptom:**
- `full` briefly asserts and then deasserts even though occupancy not full (visual glitch).

**Cause:**
- Flags computed from mixed signals (partially updated pointer bits). Implementing `full` using direct combinational compare of updated pointers in the same clock tick can cause transient equality.

**Fixes:**
- Derive flags from registered pointer values (no mixed updates).
- Optionally use a small state machine for flag generation.

### D. Asynchronous reset / release
**Symptom:**
- Unexpected values appear immediately after releasing reset.

**Cause:**
- Not all registers correctly initialized on reset or async reset deasserted close to clock edge.

**Fixes:**
- Use synchronous reset or ensure reset de-assertion aligned to clock with extra cycles before normal operation.

### E. Simulation-only differences (not in synthesizable hardware)
**Symptom:**
- Waveform shows behavior that will not synthesize (e.g., X to 0 transitions due to uninitialized regs)

**Fixes:**
- Initialize registers on reset block.
- Avoid simulation-only constructs in code (or guard them).

---

## Code hygiene & recommended RTL improvements
- Use **non-blocking (`<=`)** assignments for sequential logic in `always @(posedge clk)` blocks.
- Compute `next_wptr` / `next_rptr` in temporary regs then update pointers and then flags.
- Make `din`, `wr_en`, `rd_en` synchronous to `clk` in real hardware or use proper synchronizers for async inputs.
- Add assertions or self-checks in testbench:
  - Check that `full` is only asserted when occupancy == DEPTH
  - Check that `empty` only when occupancy == 0
  - Display warnings if both `wr_en` and `full` asserted or both `rd_en` and `empty` asserted

---

## How to reproduce the waveform view (Vivado)
1. Open Vivado and run behavioral simulation on `tb/tb_sync_fifo.v`.
2. In the waveform window choose **File → Open Config** and load `sim/tb_behav.wcfg`.
3. Use the time cursors to measure `Δt` between write and corresponding read events to compute latency and cycles.

---

## Author
S.Kusumanvitha — IIITDM Kurnool  
Date:2-11-25


