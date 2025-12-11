# Files Used vs Not Used in Simulation

## ✅ FILES ACTIVELY USED

### Testbench
```
test/tb_top.sv                          [MAIN TESTBENCH - Modified to use test_histogram.mem]
```

### RTL Files (Core Design)
```
rtl/top.sv                              [Top-level module]
rtl/compression_core.sv                 [B = C × hist computation]
rtl/coding_matrix_rom.sv                [42×1024 coding matrix]
rtl/compressed_serializer.sv            [Serialize 42 B values to bytes]
rtl/serializer.sv                       [Generic byte serializer]
rtl/uart_tx.sv                          [UART transmitter]
rtl/uart_streamer.sv                    [UART streaming controller]
rtl/sdram_controller.sv                 [SDRAM read controller]
```

### Python Scripts (Verification)
```
python/generate_test_histogram.py       [Generate test histogram]
python/verify_without_fpga.py           [Automated verification workflow]
python/compress_reference.py            [Python reference implementation]
python/extract_uart_from_sim.py         [Extract UART bytes from logs]
python/compare_sim_output.py            [Compare simulation vs reference]
```

### Input Files 
```
test_histogram.bin                      [1024-bin histogram (binary format)]
test_histogram.mem                      [Verilog $readmemh format]
```

### Output Files 
```
sim_output.log                          [ModelSim simulation log]
uart_captured.bin                       [Captured UART bytes]
work/                                   [ModelSim compiled library]
```

### Documentation
```
docs/SIMULATION_VERIFICATION.md         [Simulation verification guide]
docs/DIRECTORY.md                       [Project structure]
```

---

## FILES NOT USED IN SIMULATION

### RTL Files (Not Instantiated in tb_top)
```
rtl/bit_packer.sv                       [Bit packing - not used in this test]
rtl/image_rom.sv                        [Image ROM - not used in compression test]
rtl/jtag_uart_writer.sv                 [JTAG UART - not used]
rtl/pixel_reader.sv                     [Pixel reader - not used in compression test]
rtl/pixel_streamer.sv                   [Pixel streaming - not used]
rtl/rle_compressor.sv                   [RLE compression - not used in compression test]
rtl/tb_compression_core.sv              [Old compression core testbench]
rtl/tb_compression_core_new.sv          [Newer compression core testbench]
rtl/sdram_controller.v                  [Verilog backup - .sv version used]
rtl/pixel_reader.sv                     [Pixel reader]
```

### Test Files (Not Used)
```
test/tb_top_selfcheck.sv                [Self-checking variant - not run]
test/tb_top_real_sdram.sv               [Real SDRAM model test - not run]
```

### Python Scripts (Not Used in This Test)
```
python/compare_fpga_vs_python.py        [Requires real FPGA hardware]
python/compare_fpga_uart.py             [Requires real FPGA hardware]
python/live_uart_spad_viewer.py         [Live viewer - hardware only]
python/live_rle_viewer_uart.py          [RLE viewer - hardware only]
python/rle_decode_view.py               [RLE decoding - not needed for compression]
python/image_to_raw.py                  [Image conversion - not used]
python/load_image_to_sdram.py           [UART loading - hardware only]
python/load_histogram_to_sdram.py       [UART loading - hardware only]
```

### Scripts (Not Used)
```
scripts/generate_random_hist.py         [Similar to generate_test_histogram.py]
scripts/load_histogram_to_sdram.py      [JTAG/UART - hardware only]
scripts/uart_capture.py                 [Hardware UART capture]
```

### Quartus Files (Synthesis - Not Simulation)
```
quartus/de0_nano_rle.qsf                [Quartus project settings]
quartus/timing_constraints.sdc          [Timing constraints]
RLE.mpf                                 [ModelSim project file]
timing_constraints.sdc                  [Top-level timing]
```

### Documentation (Not Required)
```
docs/live_rle_viewer_uart.py            [Deprecated - moved to python/]
docs/live_rle_viewer_uart_sbs.py        [Side-by-side viewer]
docs/sdram_pinout.ini                   [SDRAM config]
```

### SDRAM Files (Not Used in Simulation)
```
sdram/sdram_debug.stp                   [SignalTap debug file - hardware]
```

### Output Files (Quartus Synthesis)
```
output_files/                           [Quartus compilation outputs - not simulation]
db/                                     [Quartus database]
incremental_db/                         [Quartus incremental compilation]

