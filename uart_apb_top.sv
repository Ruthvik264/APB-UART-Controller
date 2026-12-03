`timescale 1ns/1ps

module uart_apb_top #(
    parameter int FIFO_DEPTH = 16,
    parameter int APB_WAIT_STATES = 2
)(
    input  logic        PCLK,
    input  logic        PRESETn,
    input  logic        PSEL,
    input  logic        PENABLE,
    input  logic        PWRITE,
    input  logic [7:0]  PADDR,
    input  logic [31:0] PWDATA,
    output logic        PREADY,
    output logic        PSLVERR,
    output logic [31:0] PRDATA,
    input  logic        uart_rx,
    output logic        uart_tx
);
    logic tx_fifo_wr_en, tx_fifo_rd_en;
    logic [7:0] tx_fifo_wr_data, tx_fifo_rd_data;
    logic tx_fifo_full, tx_fifo_empty;

    logic rx_fifo_wr_en, rx_fifo_rd_en;
    logic [7:0] rx_fifo_wr_data, rx_fifo_rd_data;
    logic rx_fifo_full, rx_fifo_empty;

    logic uart_enable, tx_enable, rx_enable;
    logic [15:0] baud_div;
    logic tx_busy, tx_done, tx_start;
    logic [7:0] tx_data;
    logic [7:0] rx_data;
    logic rx_valid, rx_busy, rx_framing_error;
    logic framing_error_sticky;

    // TX FIFO: APB writes, TX controller reads.
    sync_fifo #(.DATA_W(8), .DEPTH(FIFO_DEPTH)) u_tx_fifo (
        .clk(PCLK), .rst_n(PRESETn),
        .wr_en(tx_fifo_wr_en), .wr_data(tx_fifo_wr_data),
        .rd_en(tx_fifo_rd_en), .rd_data(tx_fifo_rd_data),
        .full(tx_fifo_full), .empty(tx_fifo_empty)
    );

    // RX FIFO: UART receiver writes, APB reads.
    assign rx_fifo_wr_en = rx_valid && !rx_fifo_full;
    assign rx_fifo_wr_data = rx_data;

    sync_fifo #(.DATA_W(8), .DEPTH(FIFO_DEPTH)) u_rx_fifo (
        .clk(PCLK), .rst_n(PRESETn),
        .wr_en(rx_fifo_wr_en), .wr_data(rx_fifo_wr_data),
        .rd_en(rx_fifo_rd_en), .rd_data(rx_fifo_rd_data),
        .full(rx_fifo_full), .empty(rx_fifo_empty)
    );

    uart_apb_slave #(.WAIT_STATES(APB_WAIT_STATES)) u_apb_slave (
        .PCLK(PCLK), .PRESETn(PRESETn),
        .PSEL(PSEL), .PENABLE(PENABLE), .PWRITE(PWRITE),
        .PADDR(PADDR), .PWDATA(PWDATA),
        .PREADY(PREADY), .PSLVERR(PSLVERR), .PRDATA(PRDATA),
        .tx_fifo_wr_en(tx_fifo_wr_en), .tx_fifo_wr_data(tx_fifo_wr_data),
        .tx_fifo_full(tx_fifo_full), .tx_fifo_empty(tx_fifo_empty),
        .rx_fifo_rd_en(rx_fifo_rd_en), .rx_fifo_rd_data(rx_fifo_rd_data),
        .rx_fifo_empty(rx_fifo_empty), .rx_fifo_full(rx_fifo_full),
        .tx_busy(tx_busy), .rx_busy(rx_busy),
        .framing_error(framing_error_sticky),
        .uart_enable(uart_enable), .tx_enable(tx_enable),
        .rx_enable(rx_enable), .baud_div(baud_div)
    );

    uart_tx_fifo_ctrl u_tx_fifo_ctrl (
        .clk(PCLK), .rst_n(PRESETn),
        .uart_enable(uart_enable), .tx_enable(tx_enable),
        .tx_fifo_empty(tx_fifo_empty), .tx_fifo_rd_data(tx_fifo_rd_data),
        .tx_fifo_rd_en(tx_fifo_rd_en),
        .tx_busy(tx_busy), .tx_done(tx_done),
        .tx_start(tx_start), .tx_data(tx_data)
    );

    uart_tx u_uart_tx (
        .clk(PCLK), .rst_n(PRESETn), .baud_div(baud_div),
        .tx_start(tx_start), .tx_data(tx_data),
        .tx(uart_tx), .tx_busy(tx_busy), .tx_done(tx_done)
    );

    uart_rx u_uart_rx (
        .clk(PCLK), .rst_n(PRESETn), .enable(uart_enable && rx_enable),
        .baud_div(baud_div), .rx(uart_rx),
        .rx_data(rx_data), .rx_valid(rx_valid),
        .rx_busy(rx_busy), .framing_error(rx_framing_error)
    );

    // Keep framing error visible in STATUS until reset.
    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            framing_error_sticky <= 1'b0;
        else if (rx_framing_error)
            framing_error_sticky <= 1'b1;
    end
endmodule
