FPGA_SPAD_Compression/
│
├── quartus/
│   ├── top.qpf
│   ├── top.qsf
│   ├── top.sdc
│   ├── db/                     (Quartus internal)
│   ├── incremental_db/         (Quartus internal)
│   └── output_files/           (SOF, JIC, RBF)
│
├── rtl/
│   ├── top.sv                         (top-level module)
│   ├── sdram_controller.sv            (SDRAM read controller - synthesis fixed)
│   ├── sdram_controller.v             (backup Verilog version)
│   ├── compression_core.sv            (B = C × hist computation)
│   ├── coding_matrix_rom.sv           (42×1024 coding matrix from paper)
│   ├── compressed_serializer.sv       (serialize 42 B values to bytes)
│   ├── serializer.sv                  (generic byte serializer)
│   ├── uart_tx.sv                     (UART transmitter)
│   ├── uart_streamer.sv               (UART streaming controller)
│   ├── bit_packer.sv                  (bit packing utility)
│   ├── pixel_reader.sv                (pixel reading logic)
│   ├── pixel_streamer.sv              (pixel streaming)
│   ├── rle_compressor.sv              (RLE compression)
│   ├── image_rom.sv                   (image ROM storage)
│   ├── tb_compression_core.sv         (compression core testbench)
│   ├── uart_baud_gen.sv               (if used inside uart_tx)
│   └── (optional future RTL)
│
├── sim/ → test/
│   ├── tb_compression_core.sv         ← Test compression core only
│   ├── tb_top.sv                      ← Full system test with UART RX
│   ├── tb_top_selfcheck.sv            (self-checking variant)
│   ├── tb_top_real_sdram.sv           (SDRAM model test)
│   ├── run_core.do                    (optional ModelSim script)
│   ├── run_top.do                     (optional ModelSim script)
│   ├── hist_files/
│   │   ├── hist_random.bin
│   │   └── hist_example.bin
│   └── README_sim.md
│
├── python/
│   ├── compress_reference.py          (Python reference implementation)
│   ├── compare_fpga_vs_python.py      (Compare FPGA UART vs Python - requires hardware)
│   ├── compare_fpga_uart.py           (UART comparison utility)
│   ├── live_uart_spad_viewer.py       (Live UART viewer)
│   ├── live_rle_viewer_uart.py        (RLE decoder + live viewer)
│   ├── rle_decode_view.py             (RLE decoding utilities)
│   ├── image_to_raw.py                (Convert images to raw format)
│   ├── load_image_to_sdram.py         (Load images via UART to SDRAM)
│   ├── load_histogram_to_sdram.py     (Load histogram via UART to SDRAM)
│   │
│   ├── ── SIMULATION VERIFICATION (No FPGA needed) ──
│   ├── verify_without_fpga.py         ← MAIN: Automated end-to-end verification
│   ├── compare_sim_output.py          (Compare simulation output vs Python reference)
│   ├── extract_uart_from_sim.py       (Extract UART bytes from simulation logs)
│   ├── generate_test_histogram.py     (Generate test histograms for verification)
│   │
│   ├── build_matrix_dump.py           (optional debug)
│   ├── utils.py                       (optional shared functions)
│   └── README_python.md
│
├── scripts/
│   ├── load_histogram_to_sdram.py   (JTAG writer)
│   ├── generate_random_hist.py      (makes test histograms)
│   ├── uart_capture.py              (capture raw UART output)
│   └── README_scripts.md
│
├── sdram/
│   ├── sdram_pinout.txt
│   ├── sdram_debug.stp              (SignalTap file)
│   └── sdram_notes.md
│
├── docs/
│   ├── SPAD_Compression_Paper.pdf     (your research paper)
│   ├── DIRECTORY.md                   (this file - project structure)
│   ├── SIMULATION_VERIFICATION.md     (guide for simulation-based verification)
│   ├── live_rle_viewer_uart.py        (deprecated - moved to python/)
│   ├── live_rle_viewer_uart_sbs.py    (side-by-side viewer variant)
│   ├── sdram_pinout.ini               (SDRAM configuration)
│   ├── diagrams/
│   │   ├── pipeline_block_diagram.png
│   │   ├── coding_matrix_structure.png
│   │   ├── sdram_timing_diagram.png
│   │   └── system_overview.svg
│   └── README_docs.md
│
└── README.md                        (main project instructions)
