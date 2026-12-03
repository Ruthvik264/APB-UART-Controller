# APB-Based UART Controller with TX/RX FIFOs

## Overview

Designed and verified an APB-controlled UART peripheral using SystemVerilog. The design integrates an APB slave interface, UART transmitter and receiver, and independent synchronous TX and RX FIFOs.

The project focuses on RTL design, peripheral register interfacing, serial communication, FIFO management, and simulation-based functional verification.

## Architecture

The design consists of the following modules:

- **APB Slave:** Implements the APB register interface, programmable wait states, read/write access handling, and error responses.
- **UART Transmitter:** Implements 8-bit asynchronous serial transmission using an 8N1 frame format.
- **UART Receiver:** Implements serial data reception with a two-flop synchronizer, midpoint sampling, and framing-error detection.
- **TX FIFO Controller:** Manages data transfer from the transmit FIFO to the UART transmitter.
- **Synchronous FIFOs:** Independent 16-entry transmit and receive buffers.
- **Top Module:** Integrates the APB interface, UART modules, and FIFO logic.

## Key Specifications

| Parameter | Configuration |
|---|---|
| Interface | AMBA APB |
| Clock frequency constraint | 100 MHz |
| UART format | 8N1 |
| Data width | 8 bits |
| TX FIFO depth | 16 bytes |
| RX FIFO depth | 16 bytes |
| APB wait states | 2 |
| Baud divider | Programmable |
| Reset | Active-low synchronous |
| Verification | SystemVerilog self-checking testbench |
| Simulation | AMD Vivado XSim |

## Register Map

| Address | Register | Access | Description |
|---|---|---|---|
| 0x00 | CTRL | RW | UART, TX and RX enable |
| 0x04 | TX_DATA | WO | Transmit data register |
| 0x08 | STATUS | RO | FIFO status, busy flags and framing error |
| 0x0C | RX_DATA | RO | Received data register |
| 0x10 | BAUD_DIV | RW | Programmable baud divider |

### Control Register

| Bit | Function |
|---|---|
| 0 | UART enable |
| 1 | TX enable |
| 2 | RX enable |

### Status Register

| Bit | Function |
|---|---|
| 0 | TX FIFO empty |
| 1 | TX FIFO full |
| 2 | RX FIFO empty |
| 3 | RX FIFO full |
| 4 | TX busy |
| 5 | RX busy |
| 6 | Framing error |

## Verification

A self-checking SystemVerilog testbench was developed to verify APB transactions, UART transmission and reception, FIFO operation, and error handling.

The testbench covers:

- Programmable baud-divider configuration.
- Control-register read/write operation.
- UART TX/RX loopback communication.
- Multiple data transfers and received-data checking.
- Invalid register access detection.
- Read-only and write-only register access violations.
- TX FIFO full condition and overflow write rejection.
- RX FIFO full condition.
- Reset behavior while the RX FIFO is full.
- Framing-error status checking.

### Simulation Results

**Simulation status: PASS**

- Simulator: AMD Vivado XSim
- Simulation completion time: 19.08 µs
- UART loopback data verified successfully.
- TX and RX FIFO full conditions verified.
- Invalid APB accesses correctly reported errors.
- Reset behavior verified.

## Synthesis Results

The RTL was synthesized using AMD Vivado.

| Resource | Utilized |
|---|---:|
| CLB LUTs | 203 |
| Flip-Flops | 171 |
| Distributed RAM LUTs | 16 |
| Block RAM | 0 |
| DSPs | 0 |
| Latches | 0 |

### Timing Analysis

| Metric | Result |
|---|---:|
| Clock constraint | 10 ns (100 MHz) |
| Worst Negative Slack (WNS) | +7.170 ns |
| Total Negative Slack (TNS) | 0.000 ns |
| Worst Hold Slack (WHS) | +0.024 ns |
| Total Hold Slack (THS) | 0.000 ns |

All user-specified timing constraints were met in the reported post-synthesis timing analysis.

*Note: These are synthesis and post-synthesis timing-analysis results. FPGA implementation, bitstream generation, and hardware validation were not performed.*

## Tools Used

- SystemVerilog
- AMD Vivado
- Vivado XSim
- TCL-based synthesis reporting



B.Tech Electronics and Communication Engineering

PES University
