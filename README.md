# UART (TX/RX) in SystemVerilog

A simple, modular UART implementation in SystemVerilog, including transmitter (TX), receiver (RX), top-level integration, and a self-checking testbench with assertions.

## Features

- Full UART implementation:
  - 8 data bits
  - 1 start bit
  - 1 stop bit
  - No parity
- Parameterizable:
  - Clock frequency (`CLK_FREQ`)
  - Baud rate (`BAUD_RATE`)
- FSM-based design
- SystemVerilog assertions (SVA)

---

## Modules Overview

### `uart_tx.sv`
UART transmitter.

**Inputs:**
- `clk` – system clock
- `rst_n` – active-low reset
- `tx_start` – 1-cycle start pulse
- `i_data[7:0]` – data to transmit

**Outputs:**
- `tx` – serial output line
- `tx_busy` – transmitter busy flag
- `tx_done` – 1-cycle pulse after transmission

---

### `uart_rx.sv`
UART receiver.

**Inputs:**
- `clk` – system clock
- `rst_n` – active-low reset
- `rx` – serial input line

**Outputs:**
- `o_data[7:0]` – received data
- `rx_done` – 1-cycle pulse after reception
- `rx_error` – framing error (invalid stop bit)

**Features:**
- 2-stage synchronizer for `rx` (metastability protection)
- Mid-bit sampling for robust reception

---

### `uart_top.sv`
Top-level module connecting TX and RX.

## Testbench

### `uart_tb_simple.sv`

Testbench with:
- Multiple test cases:
  - `0xA5`
  - `0x00`
  - `0xFF`
  - `0x55`
- Automatic PASS/FAIL reporting

### Assertions (SVA)

The testbench includes assertions to verify:

- `tx_start` only when TX is idle
- `tx_done` occurs after transmission
- `rx_done` occurs after transmission
- No RX errors during valid communication
- Data stability at `rx_done`
- Received data matches transmitted data
