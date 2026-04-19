// =============================================================================
// UART Top — combines TX and RX into a single module
// =============================================================================
// Loopback connection: rx_done from the receiver triggers retransmission
// of received data through the transmitter (can be disabled with LOOPBACK_EN = 0).
//
// Parameters:
//   CLK_FREQ    - clock frequency [Hz]        (default 50 MHz)
//   BAUD_RATE   - UART speed [bps]            (default 115200)
//   LOOPBACK_EN - 1 = automatic RX→TX loopback (default 0)
// =============================================================================

module uart_top #(
    parameter int CLK_FREQ    = 50_000_000,
    parameter int BAUD_RATE   = 115200,
    parameter bit LOOPBACK_EN = 1'b0
)(
    input  logic       clk,
    input  logic       rst_n,

    // --- TX user interface ---
    input  logic       tx_start,   // start pulse
    input  logic [7:0] tx_data,    // data to transmit
    output logic       tx,         // TX line
    output logic       tx_busy,    // 1 = transmitter busy
    output logic       tx_done,    // 1 cycle after TX completion

    // --- RX user interface ---
    input  logic       rx,         // RX line
    output logic [7:0] rx_data,    // received data
    output logic       rx_done,    // 1 cycle after frame received
    output logic       rx_error    // frame error
);

    // -------------------------------------------------------------------------
    // Internal signals — TX multiplexing in loopback mode
    // -------------------------------------------------------------------------
    logic       tx_start_mux;
    logic [7:0] tx_data_mux;

    generate
        if (LOOPBACK_EN) begin : gen_loopback
            // In loopback mode: when RX receives a byte and TX is idle,
            // automatically send it back
            always_comb begin
                if (rx_done && !tx_busy) begin
                    tx_start_mux = 1'b1;
                    tx_data_mux  = rx_data;
                end else begin
                    tx_start_mux = tx_start;
                    tx_data_mux  = tx_data;
                end
            end
        end else begin : gen_no_loopback
            assign tx_start_mux = tx_start;
            assign tx_data_mux  = tx_data;
        end
    endgenerate

    // -------------------------------------------------------------------------
    // TX instance
    // -------------------------------------------------------------------------
    uart_tx #(
        .CLK_FREQ  (CLK_FREQ),
        .BAUD_RATE (BAUD_RATE)
    ) u_tx (
        .clk      (clk),
        .rst_n    (rst_n),
        .tx_start (tx_start_mux),
        .i_data   (tx_data_mux),
        .tx       (tx),
        .tx_busy  (tx_busy),
        .tx_done  (tx_done)
    );

    // -------------------------------------------------------------------------
    // RX instance
    // -------------------------------------------------------------------------
    uart_rx #(
        .CLK_FREQ  (CLK_FREQ),
        .BAUD_RATE (BAUD_RATE)
    ) u_rx (
        .clk      (clk),
        .rst_n    (rst_n),
        .rx       (rx),
        .o_data   (rx_data),
        .rx_done  (rx_done),
        .rx_error (rx_error)
    );

endmodule