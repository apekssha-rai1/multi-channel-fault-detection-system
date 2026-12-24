`timescale 1ns / 1ps

module tb_top_most;

    // Input signals
    reg clk;
    reg reset;
    reg [31:0] ch;
    reg [31:0] thres;

    // Output signals
    wire fault;
    wire serial_out;
    wire busy;
    wire [3:0] fault_status;

    // Instantiate complete design
    top_most #(
        .COUNT_MAX(24'd4)
    ) DUT (
        .clk(clk),
        .reset(reset),
        .ch(ch),
        .thres(thres),
        .fault(fault),
        .serial_out(serial_out),
        .busy(busy),
        .fault_status(fault_status)
    );

    // Clock generation: 10 ns period
    always #5 clk = ~clk;

    // Wait for specified clock cycles
    task wait_cycles;
        input integer n;
        integer i;
        begin
            for (i = 0; i < n; i = i + 1)
                @(posedge clk);
        end
    endtask

    // Reset task
    task reset_dut;
        begin
            @(negedge clk);
            reset = 1'b1;
            ch = 32'd0;
            thres = 32'd0;

            repeat (2) @(negedge clk);

            reset = 1'b0;
        end
    endtask

    // Monitor event packet loading
    always @(posedge clk) begin
        if (DUT.packet_load) begin
            $display(
                "EVENT SELECTED: Channel=%0d, Event=%019b, Time=%0t",
                DUT.selected_channel,
                DUT.selected_event,
                $time
            );
        end
    end

    initial begin

        // Initialize signals
        clk = 1'b0;
        reset = 1'b1;
        ch = 32'd0;
        thres = 32'd0;

        // Initial reset
        wait_cycles(2);
        @(negedge clk);
        reset = 1'b0;

        // =====================================
        // TEST 1: All channels normal
        // =====================================

        ch = {
            8'd40, 8'd30, 8'd20, 8'd10
        };

        thres = {
            8'd50, 8'd40, 8'd30, 8'd20
        };

        wait_cycles(20);
        @(negedge clk);

        $display("TEST 1: fault_status = %b", fault_status);

        if (fault_status !== 4'b0000)
            $display("TEST 1 FAILED");
        else
            $display("TEST 1 PASSED");

        // =====================================
        // TEST 2: Only CH1 faulty
        // =====================================

        reset_dut();

        ch = {
            8'd40, 8'd30, 8'd80, 8'd10
        };

        thres = {
            8'd50, 8'd40, 8'd30, 8'd20
        };

        // One complete scan of four channels
        wait_cycles(16);
        @(negedge clk);

        $display("TEST 2: fault_status = %b", fault_status);

        if (fault_status !== 4'b0010)
            $display("TEST 2 FAILED");
        else
            $display("TEST 2 PASSED");

        // Remove fault input to prevent repeated events
        ch = {
            8'd40, 8'd30, 8'd20, 8'd10
        };

        // Allow event transmission and normal scanning
        wait_cycles(100);
        @(negedge clk);

        // =====================================
        // TEST 3: CH1 and CH3 faulty
        // =====================================

       reset_dut();
       
            // Set channel readings
            ch = {
                8'd90,  // CH3: Faulty
                8'd30,  // CH2: Normal
                8'd80,  // CH1: Faulty
                8'd10   // CH0: Normal
            };
       
            // IMPORTANT: Restore thresholds after reset
            thres = {
                8'd50,  // TH3
                8'd40,  // TH2
                8'd30,  // TH1
                8'd20   // TH0
            };
       
            // Allow enough time to scan all channels
            wait_cycles(24);
            @(negedge clk);
       
            $display("TEST 3: fault_status = %b", fault_status);
       
            if (fault_status !== 4'b1010)
                $display("TEST 3 FAILED");
            else
                $display("TEST 3 PASSED");
       
            // Return all channels to normal
            ch = {
                8'd40,
                8'd30,
                8'd20,
                8'd10
            };
       
            // Allow pending events to transmit
            wait_cycles(150);
            @(negedge clk);
        // =====================================
        // TEST 4: Check event transmission
        // =====================================

        $display("TEST 4: pending = %b", DUT.pending);
        $display("TEST 4: piso_busy = %b", DUT.piso_busy);
        $display("TEST 4: busy = %b", busy);

        if (DUT.pending === 4'b0000 &&
            DUT.piso_busy === 1'b0)
            $display("TEST 4 PASSED: Events transmitted and cleared");
        else
            $display("TEST 4 FAILED: Events still pending or PISO busy");

        $display("Simulation completed");

        $finish;

    end

endmodule