# Multi-Channel Intelligent Fault Detection and Event Logging System

## Overview
A digital hardware design project implemented using Verilog HDL. The system monitors four independent 8-bit input channels, compares their readings against corresponding thresholds, detects abnormal conditions, and records fault events.

## Features
- Four independent 8-bit input channels.
- Programmable threshold comparison.
- Fault detection and deviation calculation.
- Individual fault-status registers.
- Event recording for each channel.
- Priority-based fault event selection.
- FSM-controlled event processing.
- 19-bit PISO serial transmission.

## Architecture
Input Channels → Multiplexer → Comparator and Subtractor → Fault Status and Event Records → Priority Encoder → Event Selector → PIPO → PISO → Serial Output.

## Tools Used
- Verilog HDL
- Xilinx Vivado
- RTL Simulation

## Verification 
A top-level Verilog testbench was developed to test normal readings, multiple channel faults, event prioritisation, event transmission and event clearing.

## Output Waveform 
<img width="1007" height="330" alt="image" src="https://github.com/user-attachments/assets/a887b865-b91b-4719-b3cf-0ccffeac2a6b" />

## Project Structure
- `rtl/` – Verilog design modules.
- `testbench/` – Testbench source code.
- `simulation_results/` – Waveform screenshots and simulation evidence.

## Future Improvements
- UART-compatible serial communication.
- FIFO-based event history.
- FPGA board implementation.
