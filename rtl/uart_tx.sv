// =============================================================================
// UART Transmitter (TX)
// =============================================================================
// Parameters:
//   CLK_FREQ  - system clock frequency [Hz]
//   BAUD_RATE - transmission speed [bps]
//
// Interface:
//   clk       - system clock
//   rst_n     - active-low reset
//   tx_start  - start pulse (1 cycle) — data must be valid on i_data
//   i_data    - 8-bit data to transmit
//   tx        - serial TX line (idle = 1)
//   tx_busy   - 1 while transmission is in progress
//   tx_done   - 1-cycle pulse after transmission is complete
// =============================================================================

module uart_tx #(
    parameter int CLK_FREQ  = 50_000_000,
    parameter int BAUD_RATE = 115200
)(
    input  logic       clk,
    input  logic       rst_n,
    input  logic       tx_start,
    input  logic [7:0] i_data,
    output logic       tx,
    output logic       tx_busy,
    output logic       tx_done
);

    // -------------------------------------------------------------------------
    // Number of clock cycles per bit
    // -------------------------------------------------------------------------
    localparam int CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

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

    logic [15:0] clk_cnt;    // clock counter for one bit
    logic [2:0]  bit_idx;    // data bit index (0..7)
    logic [7:0]  shift_reg;  // shift register holding data

    // -------------------------------------------------------------------------
    // FSM
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= IDLE;
            tx        <= 1'b1;
            tx_busy   <= 1'b0;
            tx_done   <= 1'b0;
            clk_cnt   <= '0;
            bit_idx   <= '0;
            shift_reg <= '0;
        end else begin
            tx_done <= 1'b0; // default: no pulse

            case (state)

                // -------------------------------------------------------------
                IDLE: begin
                    tx      <= 1'b1;
                    tx_busy <= 1'b0;
                    clk_cnt <= '0;
                    bit_idx <= '0;

                    if (tx_start) begin
                        shift_reg <= i_data;
                        tx_busy   <= 1'b1;
                        state     <= START;
                    end
                end

                // -------------------------------------------------------------
                START: begin
                    tx <= 1'b0; // start bit

                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= '0;
                        state   <= DATA;
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                // -------------------------------------------------------------
                DATA: begin
                    tx <= shift_reg[bit_idx];

                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= '0;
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
                    tx <= 1'b1; // stop bit

                    if (clk_cnt == CLKS_PER_BIT - 1) begin
                        clk_cnt <= '0;
                        state   <= CLEANUP;
                    end else begin
                        clk_cnt <= clk_cnt + 1'b1;
                    end
                end

                // -------------------------------------------------------------
                CLEANUP: begin
                    tx_done <= 1'b1;
                    tx_busy <= 1'b0;
                    state   <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule