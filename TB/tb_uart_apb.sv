
`timescale 1ns / 1ps

module tb_uart_apb;

    // ------------------------------------------------
    // PARAMETERS
    // ------------------------------------------------
    localparam FIFO_DEPTH      = 16;
    localparam APB_WAIT_STATES = 2;

    localparam ADDR_CTRL     = 32'h00;
    localparam ADDR_TX_DATA  = 32'h04;
    localparam ADDR_STATUS   = 32'h08;
    localparam ADDR_RX_DATA  = 32'h0C;
    localparam ADDR_BAUD_DIV = 32'h10;

    // ------------------------------------------------
    // DUT SIGNALS
    // ------------------------------------------------
    logic        PCLK;
    logic        PRESETn;

    logic        PSEL;
    logic        PENABLE;
    logic        PWRITE;
    logic [31:0] PADDR;
    logic [31:0] PWDATA;

    wire [31:0] PRDATA;
    wire        PREADY;
    wire        PSLVERR;

    wire uart_tx;
    wire uart_rx;

    logic [31:0] read_data;
    logic        transfer_error;

    integer error_count;
    integer i;

    // ------------------------------------------------
    // CLOCK GENERATION: 100 MHz
    // ------------------------------------------------
    initial begin
        PCLK = 1'b0;
        forever #5 PCLK = ~PCLK;
    end

    // ------------------------------------------------
    // UART LOOPBACK
    // ------------------------------------------------
    assign uart_rx = uart_tx;

    // ------------------------------------------------
    // DUT INSTANCE
    // ------------------------------------------------
    uart_apb_top #(
        .FIFO_DEPTH(FIFO_DEPTH),
        .APB_WAIT_STATES(APB_WAIT_STATES)
    ) dut (
        .PCLK    (PCLK),
        .PRESETn (PRESETn),

        .PSEL    (PSEL),
        .PENABLE (PENABLE),
        .PWRITE  (PWRITE),
        .PADDR   (PADDR),
        .PWDATA  (PWDATA),

        .PRDATA  (PRDATA),
        .PREADY  (PREADY),
        .PSLVERR (PSLVERR),

        .uart_tx (uart_tx),
        .uart_rx (uart_rx)
    );

    // ------------------------------------------------
    // APB WRITE TASK
    // ------------------------------------------------
    task automatic apb_write(
        input  logic [31:0] addr,
        input  logic [31:0] data,
        output logic        err
    );

        integer timeout_count;

        begin
            err = 1'b0;
            timeout_count = 0;

            // SETUP PHASE
            @(negedge PCLK);

            PSEL    = 1'b1;
            PENABLE = 1'b0;
            PWRITE  = 1'b1;
            PADDR   = addr;
            PWDATA  = data;

            // ACCESS PHASE
            @(negedge PCLK);
            PENABLE = 1'b1;

            // WAIT FOR PREADY
            do begin
                @(posedge PCLK);
                timeout_count = timeout_count + 1;

                if (timeout_count > 20) begin
                    $fatal(
                        1,
                        "APB WRITE TIMEOUT: ADDR=%h DATA=%h",
                        addr,
                        data
                    );
                end

            end while (PREADY !== 1'b1);

            // TRANSFER ACCEPTED
            err = PSLVERR;

            $display(
                "[APB WRITE] time=%0t addr=%h data=%h error=%b",
                $time, addr, data, err
            );

            // RETURN BUS TO IDLE
            @(negedge PCLK);

            PSEL    = 1'b0;
            PENABLE = 1'b0;
            PWRITE  = 1'b0;
            PADDR   = 32'h0;
            PWDATA  = 32'h0;

            @(negedge PCLK);
        end

    endtask

    // ------------------------------------------------
    // APB READ TASK
    // ------------------------------------------------
    task automatic apb_read(
        input  logic [31:0] addr,
        output logic [31:0] data,
        output logic        err
    );

        integer timeout_count;

        begin
            data = 32'h0;
            err  = 1'b0;
            timeout_count = 0;

            // SETUP PHASE
            @(negedge PCLK);

            PSEL    = 1'b1;
            PENABLE = 1'b0;
            PWRITE  = 1'b0;
            PADDR   = addr;
            PWDATA  = 32'h0;

            // ACCESS PHASE
            @(negedge PCLK);
            PENABLE = 1'b1;

            // WAIT FOR PREADY
            do begin
                @(posedge PCLK);
                timeout_count = timeout_count + 1;

                if (timeout_count > 20) begin
                    $fatal(
                        1,
                        "APB READ TIMEOUT: ADDR=%h",
                        addr
                    );
                end

            end while (PREADY !== 1'b1);

            // TRANSFER ACCEPTED
            data = PRDATA;
            err  = PSLVERR;

            $display(
                "[APB READ] time=%0t addr=%h data=%h error=%b",
                $time, addr, data, err
            );

            // RETURN BUS TO IDLE
            @(negedge PCLK);

            PSEL    = 1'b0;
            PENABLE = 1'b0;
            PWRITE  = 1'b0;
            PADDR   = 32'h0;
            PWDATA  = 32'h0;

            @(negedge PCLK);
        end

    endtask

    // ------------------------------------------------
    // APB DEBUG MONITOR
    // ------------------------------------------------
    always @(negedge PCLK) begin

        if (PRESETn && PSEL && PENABLE) begin

            $display(
                "[APB DEBUG] time=%0t addr=%h write=%b ready=%b wait_count=%0d wr_en=%b",
                $time,
                PADDR,
                PWRITE,
                PREADY,
                dut.u_apb_slave.wait_count,
                dut.tx_fifo_wr_en
            );

        end

    end

    // ------------------------------------------------
    // FIFO AND UART DEBUG MONITOR
    // ------------------------------------------------
    always @(posedge PCLK) begin

        if (PRESETn && dut.tx_fifo_wr_en) begin

            $display(
                "[FIFO WRITE] time=%0t data=%h",
                $time,
                dut.tx_fifo_wr_data
            );

        end

        if (PRESETn && dut.tx_fifo_rd_en) begin

            $display(
                "[TX FIFO READ] time=%0t data=%h",
                $time,
                dut.tx_fifo_rd_data
            );

        end

        if (PRESETn && dut.tx_start) begin

            $display(
                "[UART TX START] time=%0t data=%h",
                $time,
                dut.tx_data
            );

        end

        if (PRESETn && dut.rx_valid) begin

            $display(
                "[UART RX VALID] time=%0t data=%h framing_error=%b",
                $time,
                dut.rx_data,
                dut.rx_framing_error
            );

        end

        if (PRESETn && dut.rx_fifo_rd_en) begin

            $display(
                "[RX FIFO READ] time=%0t data=%h",
                $time,
                dut.rx_fifo_rd_data
            );

        end

    end

    // ------------------------------------------------
    // MAIN TEST
    // ------------------------------------------------
    initial begin

        error_count = 0;

        // INITIALIZE APB
        PSEL    = 1'b0;
        PENABLE = 1'b0;
        PWRITE  = 1'b0;
        PADDR   = 32'h0;
        PWDATA  = 32'h0;

        PRESETn = 1'b0;

        $display("------------------------------------");
        $display("       UART APB TEST STARTED");
        $display("------------------------------------");

        // RESET
        repeat (5) @(negedge PCLK);
        PRESETn = 1'b1;

        repeat (3) @(negedge PCLK);

        $display("[%0t] RESET COMPLETE", $time);

        // --------------------------------------------
        // TEST 1: CONFIGURE BAUD DIVIDER
        // --------------------------------------------
        $display("[%0t] WRITING BAUD_DIV", $time);

        apb_write(
            ADDR_BAUD_DIV,
            32'd8,
            transfer_error
        );

        if (transfer_error) begin
            $display("ERROR: BAUD_DIV WRITE FAILED");
            error_count = error_count + 1;
        end
        else begin
            $display("BAUD_DIV WRITE PASS");
        end

        // --------------------------------------------
        // TEST 2: ENABLE UART, TX AND RX
        // --------------------------------------------
        $display("[%0t] WRITING CTRL", $time);

        apb_write(
            ADDR_CTRL,
            32'h00000007,
            transfer_error
        );

        if (transfer_error) begin
            $display("ERROR: CTRL WRITE FAILED");
            error_count = error_count + 1;
        end
        else begin
            $display("CTRL WRITE PASS");
        end

        // --------------------------------------------
        // TEST 3: TRANSMIT FIRST BYTE
        // --------------------------------------------
        $display("[%0t] WRITING FIRST TX BYTE: A5", $time);

        apb_write(
            ADDR_TX_DATA,
            32'h000000A5,
            transfer_error
        );

        if (transfer_error) begin
            $display("ERROR: FIRST TX WRITE FAILED");
            error_count = error_count + 1;
        end
        else begin
            $display("FIRST TX WRITE PASS");
        end

        // --------------------------------------------
        // TEST 4: TRANSMIT SECOND BYTE
        // --------------------------------------------
        $display("[%0t] WRITING SECOND TX BYTE: 3C", $time);

        apb_write(
            ADDR_TX_DATA,
            32'h0000003C,
            transfer_error
        );

        if (transfer_error) begin
            $display("ERROR: SECOND TX WRITE FAILED");
            error_count = error_count + 1;
        end
        else begin
            $display("SECOND TX WRITE PASS");
        end

        // --------------------------------------------
        // TEST 5: RECEIVE FIRST BYTE
        // --------------------------------------------
        $display("[%0t] WAITING FOR FIRST RX BYTE", $time);

        wait (dut.rx_fifo_empty == 1'b0);

        $display("[%0t] FIRST RX BYTE AVAILABLE", $time);

        apb_read(
            ADDR_RX_DATA,
            read_data,
            transfer_error
        );

        if (transfer_error) begin
            $display("ERROR: FIRST RX READ FAILED");
            error_count = error_count + 1;
        end
        else if (read_data[7:0] !== 8'hA5) begin
            $display(
                "ERROR: FIRST RX MISMATCH. EXPECTED A5, GOT %h",
                read_data[7:0]
            );
            error_count = error_count + 1;
        end
        else begin
            $display("FIRST RX PASS: %h", read_data[7:0]);
        end

        // --------------------------------------------
        // TEST 6: RECEIVE SECOND BYTE
        // --------------------------------------------
        $display("[%0t] WAITING FOR SECOND RX BYTE", $time);

        wait (dut.rx_fifo_empty == 1'b0);

        $display("[%0t] SECOND RX BYTE AVAILABLE", $time);

        apb_read(
            ADDR_RX_DATA,
            read_data,
            transfer_error
        );

        if (transfer_error) begin
            $display("ERROR: SECOND RX READ FAILED");
            error_count = error_count + 1;
        end
        else if (read_data[7:0] !== 8'h3C) begin
            $display(
                "ERROR: SECOND RX MISMATCH. EXPECTED 3C, GOT %h",
                read_data[7:0]
            );
            error_count = error_count + 1;
        end
        else begin
            $display("SECOND RX PASS: %h", read_data[7:0]);
        end

        // --------------------------------------------
        // TEST 7: TX_DATA READ ERROR
        // --------------------------------------------
        $display("[%0t] TESTING TX_DATA READ ERROR", $time);

        apb_read(
            ADDR_TX_DATA,
            read_data,
            transfer_error
        );

        if (!transfer_error) begin
            $display("ERROR: TX_DATA READ SHOULD HAVE FAILED");
            error_count = error_count + 1;
        end
        else begin
            $display("TX_DATA READ ERROR CHECK PASS");
        end

        // --------------------------------------------
        // TEST 8: STATUS WRITE ERROR
        // --------------------------------------------
        $display("[%0t] TESTING STATUS WRITE ERROR", $time);

        apb_write(
            ADDR_STATUS,
            32'h12345678,
            transfer_error
        );

        if (!transfer_error) begin
            $display("ERROR: STATUS WRITE SHOULD HAVE FAILED");
            error_count = error_count + 1;
        end
        else begin
            $display("STATUS WRITE ERROR CHECK PASS");
        end

        // --------------------------------------------
        // TEST 9: INVALID ADDRESS ERROR
        // --------------------------------------------
        $display("[%0t] TESTING INVALID ADDRESS", $time);

        apb_read(
            32'h00000020,
            read_data,
            transfer_error
        );

        if (!transfer_error) begin
            $display("ERROR: INVALID ADDRESS SHOULD HAVE FAILED");
            error_count = error_count + 1;
        end
        else begin
            $display("INVALID ADDRESS CHECK PASS");
        end

        // --------------------------------------------
        // TEST 10: TX FIFO FULL CONDITION
        // --------------------------------------------
        // CTRL = 5:
        // bit 0 = UART ENABLE
        // bit 1 = TX DISABLED
        // bit 2 = RX ENABLED
        //
        // TX is disabled so FIFO data will not
        // be removed by the TX controller.
        // This allows us to fill all 16 locations.

        $display("------------------------------------");
        $display("TESTING TX FIFO FULL CONDITION");

        apb_write(
            ADDR_CTRL,
            32'h00000005,
            transfer_error
        );

        if (transfer_error) begin
            $display("ERROR: CTRL WRITE FAILED");
            error_count = error_count + 1;
        end

        // WRITE 16 BYTES INTO TX FIFO
        for (i = 0; i < FIFO_DEPTH; i = i + 1) begin

            apb_write(
                ADDR_TX_DATA,
                i,
                transfer_error
            );

            if (transfer_error) begin
                $display(
                    "ERROR: TX FIFO WRITE FAILED AT INDEX %0d",
                    i
                );
                error_count = error_count + 1;
            end

        end

        // CHECK STATUS REGISTER
        apb_read(
            ADDR_STATUS,
            read_data,
            transfer_error
        );

        if (transfer_error) begin
            $display("ERROR: STATUS READ FAILED");
            error_count = error_count + 1;
        end
        else if (read_data[1] !== 1'b1) begin
            $display(
                "ERROR: TX FIFO FULL BIT NOT SET. STATUS=%h",
                read_data
            );
            error_count = error_count + 1;
        end
        else begin
            $display("TX FIFO FULL STATUS CHECK PASS");
        end

        // TRY ONE MORE WRITE
        // THIS WRITE SHOULD PRODUCE PSLVERR.

        apb_write(
            ADDR_TX_DATA,
            32'h000000FF,
            transfer_error
        );

        if (!transfer_error) begin
            $display("ERROR: TX FIFO FULL WRITE SHOULD HAVE FAILED");
            error_count = error_count + 1;
        end
        else begin
            $display("TX FIFO FULL WRITE ERROR CHECK PASS");
        end

        // --------------------------------------------
        // TEST 11: RX FIFO FULL CONDITION
        // --------------------------------------------
        // Reset first to clear the full TX FIFO and start
        // this test with empty TX and RX FIFOs.
        $display("------------------------------------");
        $display("PREPARING RX FIFO FULL TEST");

        @(negedge PCLK);
        PRESETn = 1'b0;
        repeat (5) @(negedge PCLK);
        PRESETn = 1'b1;
        repeat (2) @(negedge PCLK);

        // Configure baud divider and enable UART, TX and RX.
        apb_write(ADDR_BAUD_DIV, 32'd8, transfer_error);
        if (transfer_error) begin
            $display("ERROR: BAUD_DIV WRITE FAILED BEFORE RX FIFO TEST");
            error_count = error_count + 1;
        end

        apb_write(ADDR_CTRL, 32'h00000007, transfer_error);
        if (transfer_error) begin
            $display("ERROR: CTRL WRITE FAILED BEFORE RX FIFO TEST");
            error_count = error_count + 1;
        end

        // Send 16 bytes. Do not read RX_DATA, so the RX FIFO fills.
        $display("TESTING RX FIFO FULL CONDITION");
        for (i = 0; i < FIFO_DEPTH; i = i + 1) begin
            apb_write(
                ADDR_TX_DATA,
                32'h00000040 + i,
                transfer_error
            );

            if (transfer_error) begin
                $display("ERROR: TX WRITE FAILED WHILE FILLING RX FIFO AT INDEX %0d", i);
                error_count = error_count + 1;
            end
        end

        // Wait until all 16 transmitted bytes have reached the RX FIFO.
        wait (dut.rx_fifo_full == 1'b1);

        apb_read(ADDR_STATUS, read_data, transfer_error);
        if (transfer_error) begin
            $display("ERROR: STATUS READ FAILED DURING RX FIFO FULL TEST");
            error_count = error_count + 1;
        end
        else if (read_data[3] !== 1'b1) begin
            $display("ERROR: RX FIFO FULL BIT NOT SET. STATUS=%h", read_data);
            error_count = error_count + 1;
        end
        else begin
            $display("RX FIFO FULL STATUS CHECK PASS");
        end

        // --------------------------------------------
        // TEST 12: RESET BEHAVIOR
        // --------------------------------------------
        // Assert reset while RX FIFO is full. Reset should
        // clear both FIFOs and return the status to empty.
        $display("TESTING RESET BEHAVIOR");

        @(negedge PCLK);
        PRESETn = 1'b0;
        repeat (5) @(negedge PCLK);
        PRESETn = 1'b1;
        repeat (2) @(negedge PCLK);

        apb_read(ADDR_STATUS, read_data, transfer_error);
        if (transfer_error) begin
            $display("ERROR: STATUS READ FAILED AFTER RESET");
            error_count = error_count + 1;
        end
        else if (read_data[6:0] !== 7'b0000101) begin
            $display("ERROR: RESET STATUS INCORRECT. EXPECTED 00000005, GOT %h", read_data);
            error_count = error_count + 1;
        end
        else begin
            $display("RESET STATUS CHECK PASS");
        end

        if (dut.u_apb_slave.ctrl_reg !== 32'h00000000) begin
            $display("ERROR: CTRL REGISTER NOT CLEARED BY RESET. CTRL=%h", dut.u_apb_slave.ctrl_reg);
            error_count = error_count + 1;
        end
        else begin
            $display("CTRL RESET CHECK PASS");
        end

        // --------------------------------------------
        // FINAL RESULT
        // --------------------------------------------
        $display("------------------------------------");

        if (error_count == 0) begin
            $display("       UART APB TEST: PASS");
        end
        else begin
            $display("       UART APB TEST: FAIL");
            $display("       ERROR COUNT = %0d", error_count);
        end

        $display("------------------------------------");

        $finish;

    end

    // ------------------------------------------------
    // GLOBAL SIMULATION TIMEOUT: 200 us
    // ------------------------------------------------
    initial begin
        #200000;
        $fatal(1, "TESTBENCH GLOBAL TIMEOUT");
    end

endmodule
