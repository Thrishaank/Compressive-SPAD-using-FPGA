# FPGA SPAD Compression Project — Overview

## Project Purpose
This project implements and verifies a high-efficiency compression algorithm for single-photon avalanche diode (SPAD) sensor data, targeting FPGA deployment. The design is based on a research paper's matrix-based compression equation, enabling rapid reduction of large histogram datasets for real-time applications.

## Key Features
- **Matrix-Based Compression**: Implements B = C × histogram, where C is a 42×1024 coding matrix and histogram is a 1024-bin photon count array.
- **FPGA-Ready RTL**: All modules are written in synthesizable SystemVerilog, compatible with Intel Quartus Prime and ModelSim.
- **Simulation-Driven Verification**: Full simulation workflow using ModelSim and Python reference, no hardware required for correctness checks.
- **UART Streaming**: Compressed data is serialized and transmitted over UART for easy interfacing and debugging.
- **Python Reference Implementation**: Provides a ground-truth for output validation and comparison.
- **Automated Testing**: Scripts generate test histograms, run simulations, extract results, and compare outputs.

## Main Components
- **RTL Modules**:
  - `compression_core.sv`: Implements the core compression equation.
  - `coding_matrix_rom.sv`: Stores the coding matrix from the research paper.
  - `compressed_serializer.sv`, `serializer.sv`, `uart_tx.sv`, `uart_streamer.sv`: Handle serialization and UART transmission.
  - `sdram_controller.sv`: Reads histogram data from simulated SDRAM.
  - `top.sv`: Top-level integration.
- **Testbenches**:
  - `tb_top.sv`: Full system testbench, now supports deterministic histogram loading for simulation verification.
- **Python Scripts**:
  - `generate_test_histogram.py`: Creates test histograms for both simulation and reference.
  - `compress_reference.py`: Python implementation of the compression algorithm.
  - `verify_without_fpga.py`: Automates simulation, extraction, and comparison.
  - `compare_sim_output.py`, `extract_uart_from_sim.py`: Utilities for output analysis.
- **Documentation**:
  - `SIMULATION_VERIFICATION.md`: Step-by-step guide for simulation-based verification.
  - `DIRECTORY.md`: Project structure and file descriptions.

## Workflow Summary
1. **Generate Histogram**: Use Python to create a test histogram (`test_histogram.bin` and `.mem`).
2. **Run Simulation**: ModelSim simulates the full RTL design, using the test histogram as input.
3. **Extract UART Output**: Simulation log is parsed to extract the 168 compressed bytes.
4. **Compare with Python Reference**: Python computes expected output and compares with simulation results.
5. **Verification**: If all values match, the RTL is proven correct against the reference.

## Success Criteria
- **Simulation passes**: All 168 bytes received and match reference.
- **No Quartus synthesis errors**: RTL is synthesizable for FPGA deployment.
- **Documentation and scripts**: Enable reproducible, hardware-free verification.

## Applications
- Real-time SPAD sensor data compression for imaging, LIDAR, and scientific instrumentation.
- FPGA-based data reduction for bandwidth-limited systems.
- Research and prototyping for advanced photon counting algorithms.

## How to Use
- Follow `SIMULATION_VERIFICATION.md` for simulation-only verification.
- Use Quartus for synthesis and hardware deployment.
- Python scripts provide reference, test generation, and output analysis.

## Project Status
- **Simulation**: Fully passing, RTL matches Python reference.
- **Synthesis**: RTL modules are synthesizable (after recent fixes).
- **Documentation**: Up-to-date, with workflow and file usage guides.

---

For further details, see the research paper `SPAD_Compression_Paper.pdf` and the simulation verification guide.