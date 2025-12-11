# Simulation-Based Verification (No FPGA Required)

This workflow allows you to verify the compression algorithm using **ModelSim simulation only**, without needing actual FPGA hardware or UART communication.

## 🎯 Goal

Compare the Verilog implementation output against Python reference implementation to ensure correctness.

---

## 📋 Quick Start

### Option 1: Automated Full Workflow

```bash
# Generate test histogram
python python/generate_test_histogram.py random

# Run simulation and verify (automatic)
python python/verify_without_fpga.py test_histogram.bin
```

### Option 2: Step-by-Step Manual Workflow

```bash
# 1. Generate test histogram
python python/generate_test_histogram.py random test_histogram.bin

# 2. Update testbench to use this histogram
#    Edit test/tb_top.sv line 68:
#    Change: hist[ii] = $random;
#    To:     $readmemh("test_histogram.mem", hist);

# 3. Run ModelSim simulation
vlib work
vlog -sv test/tb_top.sv rtl/*.sv
vsim -c -do "run 50ms; exit" work.tb_top > sim_output.log

# 4. Extract UART bytes from simulation log
python python/extract_uart_from_sim.py sim_output.log uart_captured.bin

# 5. Compare against Python reference
python python/compare_sim_output.py sim_output.log test_histogram.bin
```

---

## 📁 Files Created

| File | Purpose |
|------|---------|
| `generate_test_histogram.py` | Generate test histogram with different patterns |
| `verify_without_fpga.py` | Automated end-to-end simulation + verification |
| `compare_sim_output.py` | Compare extracted UART bytes vs Python reference |
| `extract_uart_from_sim.py` | Extract UART bytes from simulation log |

---

## 🔧 Histogram Generation Modes

```bash
# Random values (general testing)
python python/generate_test_histogram.py random

# Linear ramp (debugging)
python python/generate_test_histogram.py linear

# Gaussian peaks (realistic photon distribution)
python python/generate_test_histogram.py peaks

# Uniform values (edge case)
python python/generate_test_histogram.py uniform
```

---

## 📊 Example Output

```
==================================================================
STEP 1: Running ModelSim simulation...
==================================================================
  > vlib work
  > vlog -sv test/tb_top.sv rtl/*.sv
  > vsim -c -do "run 50ms; exit" work.tb_top > sim_output.log 2>&1
✅ Simulation completed

==================================================================
STEP 2: Extracting UART bytes from log...
==================================================================
✅ Extracted 168 bytes

First 8 bytes:
  Byte 0: 0x4A
  Byte 1: 0x12
  Byte 2: 0x00
  Byte 3: 0x00
  ...

==================================================================
STEP 4: Comparing with Python reference...
==================================================================

Comparison Results:
------------------------------------------------------------
✅ PERFECT MATCH! All 42 values correct!

======================================================================
✅ SUCCESS: Simulation output matches Python reference!
======================================================================
```

---

## 🐛 Troubleshooting

### Problem: "No UART bytes found in transcript"

**Solution**: Check that testbench prints UART bytes in the expected format:
```verilog
$display("[TB_RX] Byte %0d -> %02x", byte_num, newbyte);
```

### Problem: "Expected 168 bytes, got 0"

**Possible causes**:
1. Simulation didn't run long enough (increase runtime in vsim)
2. UART transmission didn't start (check compression/serialization)
3. Log file path incorrect

**Fix**: 
```bash
# Run longer simulation
vsim -c -do "run 100ms; exit" work.tb_top > sim_output.log
```

### Problem: "Mismatch detected"

**Possible causes**:
1. Testbench uses `$random` but Python uses different histogram
2. Byte order mismatch (endianness)
3. Actual logic bug in RTL

**Fix**: Ensure both use same histogram:
```verilog
// In tb_top.sv, replace:
hist[ii] = $random;

// With:
$readmemh("test_histogram.mem", hist);
```

---

## 🔄 Workflow Diagram

```
┌─────────────────────────────────────────────────────────┐
│  1. Generate Test Histogram                             │
│     python generate_test_histogram.py random            │
│     Output: test_histogram.bin + test_histogram.mem     │
└────────────────┬────────────────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────┐
│  2. Run ModelSim Simulation                             │
│     vsim -c work.tb_top > sim_output.log                │
│     - Testbench loads histogram                         │
│     - Computes B = C × hist                             │
│     - Serializes 168 bytes via UART                     │
└────────────────┬────────────────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────┐
│  3. Extract UART Bytes                                  │
│     Parse sim_output.log → uart_captured.bin            │
│     Find: [TB_RX] Byte X -> YY                          │
└────────────────┬────────────────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────┐
│  4. Python Reference Computation                        │
│     Load same histogram                                 │
│     Compute B_ref = compress_histogram(hist)            │
└────────────────┬────────────────────────────────────────┘
                 │
                 ▼
┌─────────────────────────────────────────────────────────┐
│  5. Compare & Verify                                    │
│     B_sim (from UART) vs B_ref (from Python)            │
│     Report: ✅ MATCH or ❌ MISMATCH                     │
└─────────────────────────────────────────────────────────┘
```

---

## 🎓 Understanding the Compression

The algorithm computes: **B = C × histogram**

- **Input**: 1024-bin histogram (16-bit values)
- **Process**: Matrix multiplication with 42×1024 coding matrix
- **Output**: 42 compressed values (32-bit)
- **Serialization**: 42 × 4 bytes = 168 bytes total

**Key files**:
- `rtl/compression_core.sv` - Verilog implementation (lines 171-175)
- `python/compress_reference.py` - Python reference implementation
- `rtl/coding_matrix_rom.sv` - The C matrix from research paper

---

## ✅ Success Criteria

Your verification **PASSES** when:

1. ✅ Simulation completes without errors
2. ✅ All 168 UART bytes captured successfully
3. ✅ All 42 decoded B values match Python reference exactly
4. ✅ Byte-by-byte comparison shows zero mismatches

---

## 📝 Notes

- **No UART hardware needed** - Everything runs in simulation
- **Deterministic** - Using fixed histogram ensures reproducible results
- **Fast** - Simulation takes ~1 second vs minutes on real hardware
- **Debuggable** - Can examine waveforms, internal signals, etc.

---

## 🚀 Next Steps After Verification

Once simulation passes:

1. **Synthesize for FPGA** (Quartus must compile cleanly)
2. **Program FPGA** with bitstream
3. **Test with real hardware** using `python/compare_fpga_vs_python.py`
4. **Live visualization** with `python/live_rle_viewer_uart.py`
