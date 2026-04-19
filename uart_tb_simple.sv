`timescale 1ns/1ps

module uart_tb_simple;

    // -------------------------------------------------------------------------
    // Parameters
    // -------------------------------------------------------------------------
    localparam int CLK_FREQ      = 500_000;
    localparam int BAUD_RATE     = 115200;
    localparam int CLK_PERIOD_NS = 1_000_000_000 / CLK_FREQ; 
    localparam int BIT_PERIOD_NS = 1_000_000_000 / BAUD_RATE; 

    // -------------------------------------------------------------------------
    // Signals
    // -------------------------------------------------------------------------
    logic       clk    = 0;
    logic       rst_n  = 0;
    logic       tx_start = 0;
    logic [7:0] tx_data  = 0;
    logic       tx_wire;  
    logic       tx_busy, tx_done;
    logic [7:0] rx_data;
    logic       rx_done, rx_error;

    // -------------------------------------------------------------------------
    // Clock
    // -------------------------------------------------------------------------
    always #(CLK_PERIOD_NS / 2) clk = ~clk;

    // -------------------------------------------------------------------------
    // DUT
    // -------------------------------------------------------------------------
    uart_top #(
        .CLK_FREQ    (CLK_FREQ),
        .BAUD_RATE   (BAUD_RATE),
        .LOOPBACK_EN (0)
    ) dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .tx_start (tx_start),
        .tx_data  (tx_data),
        .tx       (tx_wire),
        .tx_busy  (tx_busy),
        .tx_done  (tx_done),
        .rx       (tx_wire),
        .rx_data  (rx_data),
        .rx_done  (rx_done),
        .rx_error (rx_error)
    );

    // -------------------------------------------------------------------------
    // Task
    // -------------------------------------------------------------------------
    task automatic send_and_check(input logic [7:0] data);
        tx_data  = data;
        tx_start = 1;
        @(posedge clk);
        tx_start = 0;

        @(posedge rx_done);
        @(posedge clk);

        if (rx_data === data && rx_error === 0)
            $display("PASS: sent 0x%02H, received 0x%02H", data, rx_data);
        else
            $display("FAIL: sent 0x%02H, received 0x%02H, rx_error=%0b",
                      data, rx_data, rx_error);
    endtask

    // -------------------------------------------------------------------------
    // Test
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("uart_simple.vcd");
        $dumpvars(0, uart_tb_simple);

        rst_n = 0;
        repeat(5) @(posedge clk);
        rst_n = 1;
        repeat(2) @(posedge clk);

        $display("=== UART test start ===");

        send_and_check(8'hA5);
        send_and_check(8'h00);
        send_and_check(8'hFF);
        send_and_check(8'h55);

        $display("=== UART test end ===");
        repeat(10) @(posedge clk);
        $stop;
    end

    // -------------------------------------------------------------------------
    // ASSERTIONS (SVA)
    // -------------------------------------------------------------------------

    // 1. tx_start only when TX is idle
    property p_tx_start_only_when_idle;
        @(posedge clk)
        disable iff (!rst_n)
        tx_start |-> !tx_busy;
    endproperty

    assert property (p_tx_start_only_when_idle)
        else $error("tx_start asserted while tx_busy = 1");

    // 2. tx_done must appear after tx_start
    property p_tx_completes;
        @(posedge clk)
        disable iff (!rst_n)
        tx_start |-> ##[1:$] tx_done;
    endproperty

    assert property (p_tx_completes)
        else $error("No tx_done after tx_start");

    // 3. rx_done must appear (loopback)
    property p_rx_receives_data;
        @(posedge clk)
        disable iff (!rst_n)
        tx_start |-> ##[1:$] rx_done;
    endproperty

    assert property (p_rx_receives_data)
        else $error("No rx_done after tx_start");

    // 4. no RX error
    property p_no_rx_error;
        @(posedge clk)
        disable iff (!rst_n)
        rx_done |-> (rx_error == 0);
    endproperty

    assert property (p_no_rx_error)
        else $error("rx_error during valid transmission");

    // 5. rx_data stable at rx_done
    property p_rx_data_stable;
        @(posedge clk)
        disable iff (!rst_n)
        rx_done |-> $stable(rx_data);
    endproperty

    assert property (p_rx_data_stable)
        else $error("rx_data is not stable");

    // 6. rx_data == tx_data (with delay)
    property p_data_matches;
        @(posedge clk)
        disable iff (!rst_n)
        rx_done |-> (rx_data == $past(tx_data, 1));
    endproperty

    assert property (p_data_matches)
        else $error("rx_data != tx_data");

    // -------------------------------------------------------------------------
    // COVER (ensure test executed)
    // -------------------------------------------------------------------------
    cover property (@(posedge clk) tx_start);
    cover property (@(posedge clk) rx_done);

endmodule