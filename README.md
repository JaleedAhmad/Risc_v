# RISC-V Processor Design (RV32I)

This repository contains various implementations of a **32-bit RISC-V (RV32I) Processor** core, ranging from basic single-cycle designs to advanced pipelined architectures with hazard handling and forwarding logic.

## 🚀 Features

- **Standard ISA**: Full support for the RV32I Base Integer Instruction Set.
- **Microarchitectures**:
  - **Single-Cycle Core**: Classical design where every instruction completes in one clock cycle.
  - **Pipelined Core**: 5-stage pipeline for improved clock frequency and IPC.
  - **Hazard Handling**: Integrated detection and resolution logic for structural, data, and control hazards.
  - **Data Forwarding**: Optimized forwarding logic to minimize pipeline stalls.
- **Bus Architecture**: Utilizes the **Wishbone Bus** for memory-mapped I/O and instruction fetch.
- **Verification**: Includes a test suite for both Verilog simulation and C-code execution.

## 📁 Directory Structure

- `src/`: Core Verilog source files for the processor cores.
- `src/components/`: Sub-components like ALUs, Muxes, and Register Files.
- `src/gates/`: Primitive gate-level implementations.
- `software/`: C programs and instruction memory hex files used for testing.
- `docs/`: Technical reports, architecture diagrams, and design documentation.
- `tests/`: Verilog and Verilator testbenches for individual and integrated modules.
- `sim/`: Configuration and workspace for running simulations.

## 🛠️ Requirements & Simulation

### Tools Needed
- **Icarus Verilog**: Hardware description language simulator.
- **GTKWave**: Visualization tool for waveform files (`.vcd`).
- **RISC-V Toolchain**: For cross-compiling C code in the `software/` directory.

### Running Simulation
To simulate the single-cycle implementation:
```bash
iverilog -o sim.vvp src/riscv_single_cycle.v tests/test.v
vvp sim.vvp
gtkwave waveform.vcd
```

## 📜 Acknowledgements
This project explores the fundamental principles of Computer Architecture and Digital Logic Design (DLD).

## 📄 License
This project is licensed under the **MIT License**.