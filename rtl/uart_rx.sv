// =============================================================================
// UART Receiver (RX)
// =============================================================================
// Parameters:
//   CLK_FREQ  - system clock frequency [Hz]
//   BAUD_RATE - transmission speed [bps]
//
// Interface:
//   clk       - system clock
//   rst_n     - active-low reset
//   rx        - serial RX line (idle = 1)
//   o_data    - received 8-bit data (valid when rx_done = 1)
//   rx_done   - 1-cycle pulse after a complete frame is received
//   rx_error  - stop bit error (framing error)
// =============================================================================

module uart_rx #(
    parameter int CLK_FREQ  = 50_000_000,
    parameter int BAUD_RATE = 115200
)(
    input  logic       clk,
    input  logic       rst_n,
    input  logic       rx,
    output logic [7:0] o_data,
    output logic       rx_done,
    output logic       rx_error
);

    // -------------------------------------------------------------------------
    // Constants
    // -------------------------------------------------------------------------
    localparam int CLKS_PER_BIT      = CLK_FREQ / BAUD_RATE;
    localparam int HALF_CLKS_PER_BIT = CLKS_PER_BIT / 2;

    // -------------------------------------------------------------------------
    // RX line synchronization (2-FF metastability protection)
    // -------------------------------------------------------------------------
    logic rx_sync1, rx_sync2;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_sync1 <= 1'b1;
            rx_sync2 <= 1'b1;
        end else begin
            rx_sync1 <= rx;
            rx_sync2 <= rx_sync1;
        end
    end

    // -------------------------------------------------------------------------
    // State machine definition
    // -------------------------------------------------------------------------
    typedef enum logic [2:0] {
        IDLE    = 3'd0,
        START   = 3'd1,
        DATA    = 3'd2,
        STOP    = 3'd3,
        CLEANUP = 3'd4
    } state_t;

    state_t state;

    logic [15:0] clk_cnt;
    logic [2:0]  bit_idx;
    logic [7:0]  shift_reg;

    // -------------------------------------------------------------------------
    // FSM
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= IDLE;
            rx_done   <= 1'b0;
            rx_error  <= 1'b0;
            o_data    <= '0;
            clk_cnt   <= '0;
            bit_idx   <= '0;
            shift_reg <= '0;
        end else begin
            rx_done  <= 1'b0;
            rx_error <= 1'b0;

            case (state)

                // -------------------------------------------------------------
                IDLE: begin
                    clk_cnt <= '0;
                    bit_idx <= '0;

                    // Detect falling edge (start bit)
                    if (rx_sync2 == 1'b0) begin
                        state <= START;
                    end
                end

                // -------------------------------------------------------------
                // Wait to the middle of the start bit and validate it
                // -------------------------------------------------------------
                START: begin
                    if (clk_cnt == HALF_CLKS_PER_BIT - 1) begin
                        if (rx_sync2 == 1'b0) begin
                            // Valid start bit confirmed
                            clk_cnt <= '0;
                            state   <= DATA;
                        end else begin
                            // False start bit
                            state <= IDLE;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                // -------------------------------------------------------------
                // Sample data bits in the middle of each bit period
                // -------------------------------------------------------------
                DATA: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt            <= '0;
                        shift_reg[bit_idx] <= rx_sync2;

                        if (bit_idx == 3'd7) begin
                            bit_idx <= '0;
                            state   <= STOP;
                        end else begin
                            bit_idx <= bit_idx + 1'b1;
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                // -------------------------------------------------------------
                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= '0;
                        if (rx_sync2 == 1'b1) begin
                            // Valid stop bit
                            o_data  <= shift_reg;
                            rx_done <= CLEANUP;
                        end else begin
                            // Framing error
                            rx_error <= 1'b1;
                        end
                        state <= CLEANUP;
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                // -------------------------------------------------------------
                CLEANUP: begin
                    rx_done <= 1'b1;
                    state <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule