---

> ⚙️ **Bonus Tip: Deep FIFO Calculation Recap**

| **Parameter** | **Description / Formula** | **Result** |
|----------------|----------------------------|-------------|
| **FIFO Depth** | Depth = 2ᴺ | **8** (for 3-bit address pointer) |
| **Memory Size** | Total bits = 8 words × 8 bits/word | **64 bits** |
| **Write Pointer (wr_ptr)** | Increments when `wr_en = 1` **and** `!full` | — |
| **Read Pointer (rd_ptr)** | Increments when `rd_en = 1` **and** `!empty` | — |
| **Full Condition** | `full = (wr_ptr + 1 == rd_ptr)` | **High (1)** when FIFO is full |
| **Empty Condition** | `empty = (wr_ptr == rd_ptr)` | **High (1)** when FIFO is empty |
| **Latency (Synchronous FIFO)** | `t_latency = 1 × T_clk` | Each read outputs data **1 clock cycle later** |

---
