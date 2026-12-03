`timescale 1ns/1ps

module sync_fifo #(
    parameter int DATA_W = 8,
    parameter int DEPTH  = 16
)(
    input  logic              clk,
    input  logic              rst_n,   // synchronous, active-low reset
    input  logic              wr_en,
    input  logic [DATA_W-1:0] wr_data,
    input  logic              rd_en,
    output logic [DATA_W-1:0] rd_data,
    output logic              full,
    output logic              empty
);
    localparam int ADDR_W = $clog2(DEPTH);

    logic [DATA_W-1:0] mem [0:DEPTH-1];
    logic [ADDR_W:0] wptr, rptr;
    logic do_wr, do_rd;

    initial begin
        if (DEPTH < 2 || (2**ADDR_W) != DEPTH)
            $error("sync_fifo DEPTH must be a power of two and >= 2");
    end

    assign empty = (wptr == rptr);
    assign full  = (wptr[ADDR_W] != rptr[ADDR_W]) &&
                   (wptr[ADDR_W-1:0] == rptr[ADDR_W-1:0]);

    assign do_wr = wr_en && !full;
    assign do_rd = rd_en && !empty;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            wptr    <= '0;
            rptr    <= '0;
            rd_data <= '0;
        end else begin
            if (do_wr) begin
                mem[wptr[ADDR_W-1:0]] <= wr_data;
                wptr <= wptr + 1'b1;
            end
            if (do_rd) begin
                rd_data <= mem[rptr[ADDR_W-1:0]];
                rptr <= rptr + 1'b1;
            end
        end
    end
endmodule
