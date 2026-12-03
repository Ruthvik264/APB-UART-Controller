`timescale 1ns/1ps

module uart_apb_slave #(
    parameter int WAIT_STATES = 2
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

    output logic        tx_fifo_wr_en,
    output logic [7:0]  tx_fifo_wr_data,
    input  logic        tx_fifo_full,
    input  logic        tx_fifo_empty,

    output logic        rx_fifo_rd_en,
    input  logic [7:0]  rx_fifo_rd_data,
    input  logic        rx_fifo_empty,
    input  logic        rx_fifo_full,

    input  logic        tx_busy,
    input  logic        rx_busy,
    input  logic        framing_error,

    output logic        uart_enable,
    output logic        tx_enable,
    output logic        rx_enable,
    output logic [15:0] baud_div
);
    localparam logic [7:0] ADDR_CTRL     = 8'h00;
    localparam logic [7:0] ADDR_TX_DATA  = 8'h04;
    localparam logic [7:0] ADDR_STATUS   = 8'h08;
    localparam logic [7:0] ADDR_RX_DATA  = 8'h0C;
    localparam logic [7:0] ADDR_BAUD_DIV = 8'h10;

    localparam int COUNT_WIDTH = (WAIT_STATES < 1) ? 1 : $clog2(WAIT_STATES + 1);

    logic [COUNT_WIDTH-1:0] wait_count;
    logic [31:0] ctrl_reg;
    logic [15:0] baud_reg;
    logic addr_valid;
    logic base_ready, transfer_done;
    logic rx_fetch_started;

    always_comb begin
        addr_valid = 1'b1;
        case (PADDR)
            ADDR_CTRL, ADDR_BAUD_DIV: ;
            ADDR_TX_DATA, ADDR_STATUS, ADDR_RX_DATA: ;
            default: addr_valid = 1'b0;
        endcase
    end

    // APB programmable wait states.
    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            wait_count <= '0;
        else if (!PSEL || !PENABLE)
            wait_count <= '0;
        else if (wait_count < WAIT_STATES)
            wait_count <= wait_count + 1'b1;
    end
    assign base_ready = !(PSEL && PENABLE && (wait_count < WAIT_STATES));

    // Issue exactly one registered FIFO read during an RX_DATA access.
    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            rx_fetch_started <= 1'b0;
        else if (!PSEL || !PENABLE)
            rx_fetch_started <= 1'b0;
        else if (rx_fifo_rd_en)
            rx_fetch_started <= 1'b1;
    end

    assign rx_fifo_rd_en = PSEL && PENABLE && !PWRITE &&
                           (PADDR == ADDR_RX_DATA) &&
                           !rx_fifo_empty && !rx_fetch_started;

    // A non-empty RX read must wait until registered FIFO data is available.
    always_comb begin
        PREADY = base_ready;
        if (PSEL && PENABLE && !PWRITE && (PADDR == ADDR_RX_DATA) &&
            !rx_fifo_empty && !rx_fetch_started)
            PREADY = 1'b0;
    end

    assign transfer_done = PSEL && PENABLE && PREADY;

    assign tx_fifo_wr_en = transfer_done && PWRITE &&
                           (PADDR == ADDR_TX_DATA) && !tx_fifo_full;
    assign tx_fifo_wr_data = PWDATA[7:0];

    always_comb begin
        PSLVERR = 1'b0;
        if (transfer_done) begin
            if (!addr_valid)
                PSLVERR = 1'b1;
            else if (PWRITE && (PADDR == ADDR_TX_DATA) && tx_fifo_full)
                PSLVERR = 1'b1;
            else if (PWRITE && (PADDR == ADDR_STATUS || PADDR == ADDR_RX_DATA))
                PSLVERR = 1'b1;
            else if (!PWRITE && PADDR == ADDR_TX_DATA)
                PSLVERR = 1'b1;
            else if (!PWRITE && PADDR == ADDR_RX_DATA && !rx_fetch_started)
                PSLVERR = 1'b1;
        end
    end

    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            ctrl_reg <= 32'h0000_0000;
            baud_reg <= 16'd433; // 50 MHz clock / 115200 baud default
        end else if (transfer_done && PWRITE && addr_valid &&
                     (PADDR == ADDR_CTRL || PADDR == ADDR_BAUD_DIV)) begin
            if (PADDR == ADDR_CTRL)
                ctrl_reg <= PWDATA;
            else
                baud_reg <= PWDATA[15:0];
        end
    end

    assign uart_enable = ctrl_reg[0];
    assign tx_enable   = ctrl_reg[1];
    assign rx_enable   = ctrl_reg[2];
    assign baud_div    = baud_reg;

    // STATUS: [0] TX_EMPTY [1] TX_FULL [2] RX_EMPTY [3] RX_FULL
    //         [4] TX_BUSY  [5] RX_BUSY [6] FRAMING_ERROR (sticky at top level)
    always_comb begin
        PRDATA = 32'd0;
        if (PSEL && PENABLE && !PWRITE) begin
            case (PADDR)
                ADDR_CTRL: PRDATA = ctrl_reg;
                ADDR_STATUS: begin
                    PRDATA[0] = tx_fifo_empty;
                    PRDATA[1] = tx_fifo_full;
                    PRDATA[2] = rx_fifo_empty;
                    PRDATA[3] = rx_fifo_full;
                    PRDATA[4] = tx_busy;
                    PRDATA[5] = rx_busy;
                    PRDATA[6] = framing_error;
                end
                ADDR_RX_DATA: begin
                    if (rx_fetch_started)
                        PRDATA = {24'd0, rx_fifo_rd_data};
                end
                ADDR_BAUD_DIV: PRDATA = {16'd0, baud_reg};
                default: PRDATA = 32'd0;
            endcase
        end
    end
endmodule
