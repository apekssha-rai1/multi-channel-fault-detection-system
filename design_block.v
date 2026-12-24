/ ============================================================
// PROJECT: MULTI-CHANNEL INTELLIGENT FAULT DETECTION
//         AND EVENT LOGGING SYSTEM
//
// Four channels, each 8 bits
// Four independent 8-bit thresholds
// Fault detection, deviation calculation and event storage
// Priority-based event selection and 19-bit serial transmission
//
// Reset: Active HIGH, synchronous
// ============================================================


// ============================================================
// 1. TOP MODULE
// Connects all the individual hardware modules
// ============================================================
 
 module top_most #(
    parameter [23:0] COUNT_MAX = 24'd10000000
)(
    input clk,
    input reset,

    input [31:0] ch,
    input [31:0] thres,

    output fault,
    output serial_out,
    output busy,

    output [3:0] fault_status
);

    // Internal connections
    wire [1:0] sel;
    wire tick;
    wire scan_enable;

    wire [7:0] ch0, ch1, ch2, ch3;
    wire [7:0] thres0, thres1, thres2, thres3;

    wire [7:0] selected_ch;
    wire [7:0] selected_thres;
    wire [7:0] deviation;
    wire final_borrow;

 
    wire [18:0] event0, event1, event2, event3;
    wire [3:0] pending;

    wire [1:0] selected_channel;
    wire valid;

    wire [18:0] selected_event;
    wire [18:0] packet;
    wire piso_start;
    wire piso_busy;
    wire piso_done;

    wire packet_load;
       wire clear_event;

    // --------------------------------------------------------
    // Split 32-bit channel input into four 8-bit channels
    // --------------------------------------------------------

    assign ch0 = ch[7:0];
    assign ch1 = ch[15:8];
    assign ch2 = ch[23:16];
    assign ch3 = ch[31:24];

    // Split 32-bit threshold input into four 8-bit thresholds

    assign thres0 = thres[7:0];
    assign thres1 = thres[15:8];
    assign thres2 = thres[23:16];
    assign thres3 = thres[31:24];

    // --------------------------------------------------------
    // 2. CLOCK ENABLE GENERATOR
    // Generates a periodic pulse for scanning/transmission
    // --------------------------------------------------------

    clock_enable_generator #(
        .COUNT_MAX(COUNT_MAX)
    ) CE1 (
        .clk(clk),
        .reset(reset),
        .tick(tick)
    );

    // --------------------------------------------------------
    // 3. CHANNEL SCANNER
    // Selects CH0, CH1, CH2 and CH3 sequentially
    // --------------------------------------------------------

    channel_scanner SC1 (
        .clk(clk),
        .reset(reset),
        .enable(scan_enable),
        .sel(sel)
    );

    // --------------------------------------------------------
    // 4. INPUT MULTIPLEXER
    // Selects the channel and its corresponding threshold
    // --------------------------------------------------------

    mux_4to1 M1 (
        .ch0(ch0),
        .ch1(ch1),
        .ch2(ch2),
        .ch3(ch3),

        .thres0(thres0),
        .thres1(thres1),
        .thres2(thres2),
        .thres3(thres3),

        .sel(sel),
        .selected_ch(selected_ch),
        .selected_thres(selected_thres)
    );

    // --------------------------------------------------------
    // 5. COMPARATOR
    // Detects whether reading exceeds its threshold
    // --------------------------------------------------------

    comparator_8bit C1 (
        .selected_ch(selected_ch),
        .selected_thres(selected_thres),
        .fault(fault)
    );

    // --------------------------------------------------------
    // 6. 8-BIT SUBTRACTOR
    // Calculates deviation = reading - threshold
    // --------------------------------------------------------

    subtractor_8bit S1 (
        .A(selected_ch),
        .B(selected_thres),
        .Diff(deviation),
        .Bout(final_borrow)
    );

    // --------------------------------------------------------
    // 7. FAULT STATUS REGISTER
    // Stores the latest fault status of each channel
    // --------------------------------------------------------

    fault_status_register FR1 (
        .clk(clk),
        .reset(reset),
        .enable(scan_enable),
        .sel(sel),
        .fault(fault),
        .fault_status(fault_status)
    );

 
    // --------------------------------------------------------
    // 9. MULTI-EVENT RECORD REGISTER
    // Stores one 19-bit event record per channel
    // Also maintains the pending-event bitmap
    // --------------------------------------------------------

    multi_event_record MER1 (
        .clk(clk),
        .reset(reset),
        .enable(scan_enable),
        .fault(fault),
        .sel(sel),
        .selected_ch(selected_ch),
        .deviation(deviation),

        .clear_event(clear_event),
        .clear_channel(selected_channel),

        .event0(event0),
        .event1(event1),
        .event2(event2),
        .event3(event3),

        .pending(pending)
    );

    // --------------------------------------------------------
    // 10. PRIORITY ENCODER
    // Priority: CH3 > CH2 > CH1 > CH0
    // --------------------------------------------------------

    priority_encoder PE1 (
        .pending(pending),
        .selected_channel(selected_channel),
        .valid(valid)
    );

    // --------------------------------------------------------
    // 11. EVENT SELECTOR
    // Selects the event record chosen by priority encoder
    // --------------------------------------------------------

    event_selector ES1 (
        .event0(event0),
        .event1(event1),
        .event2(event2),
        .event3(event3),

        .selected_channel(selected_channel),
        .selected_event(selected_event)
    );

    // --------------------------------------------------------
    // 12. PACKET REGISTER
    // Temporarily stores the selected 19-bit event
    // --------------------------------------------------------

    packet_register PR1 (
        .clk(clk),
        .reset(reset),
        .load(packet_load),
        .selected_event(selected_event),
        .packet(packet)
    );

    // --------------------------------------------------------
    // 13. PISO SHIFT REGISTER
    // Transmits the 19-bit packet MSB first
    // --------------------------------------------------------

   piso_19bit PISO1 (
    .clk(clk),
    .reset(reset),
    .start(piso_start),
    .data_in(packet),
    .serial_out(serial_out),
    .busy(piso_busy),
    .done(piso_done)
    );

 
    // --------------------------------------------------------
    // 15. FSM CONTROLLER
    // Controls scanning, event storage and transmission
    // --------------------------------------------------------

    fsm_controller FSM1 (
    .clk(clk),
    .reset(reset),
    .tick(tick),
    .pending_valid(valid),
    .tx_done(piso_done),

    .scan_enable(scan_enable),
    .packet_load(packet_load),
    .piso_start(piso_start),
    .clear_event(clear_event),
    .busy(busy)
    );

endmodule


// ============================================================
// 2. CLOCK ENABLE GENERATOR
// Generates one pulse every COUNT_MAX clock cycles ( this is used bcz the fpga clock runs really quick so we cant see he clock pulse led blinking)
// ============================================================

module clock_enable_generator #(
    parameter [23:0] COUNT_MAX = 24'd10000000
)(
    input clk,
    input reset,
    output reg tick
);

    reg [23:0] count;

    always @(posedge clk) begin

        if (reset) begin
            count <= 24'd0;
            tick <= 1'b0;
        end

        else if (count == COUNT_MAX - 1'b1) begin
            count <= 24'd0;
            tick <= 1'b1;
        end

        else begin
            count <= count + 1'b1;
            tick <= 1'b0;
        end

    end

endmodule


// ============================================================
// 3. 2-BIT CHANNEL SCANNER
// Cycles through four channels(Use one comparator and switch between channels, checking them one after another:time-multiplexing.)
// ============================================================

module channel_scanner (
    input clk,
    input reset,
    input enable,
    output reg [1:0] sel
);

    always @(posedge clk) begin

        if (reset)
            sel <= 2'b00;

        else if (enable)
            sel <= sel + 1'b1;          //00+01=01 ch1

    end

endmodule


// ============================================================
// 4. DUAL 4:1 MULTIPLEXER
// Selects one channel and its corresponding threshold
// ============================================================

module mux_4to1 (
    input [7:0] ch0, ch1, ch2, ch3,

    input [7:0] thres0, thres1, thres2, thres3,

    input [1:0] sel,

    output reg [7:0] selected_ch,
    output reg [7:0] selected_thres
);

    always @(*) begin

        case (sel)

            2'b00: begin
                selected_ch = ch0;
                selected_thres = thres0;
            end

            2'b01: begin
                selected_ch = ch1;
                selected_thres = thres1;
            end

            2'b10: begin
                selected_ch = ch2;
                selected_thres = thres2;
            end

            2'b11: begin
                selected_ch = ch3;
                selected_thres = thres3;
            end

            default: begin
                selected_ch = 8'd0;
                selected_thres = 8'd0;
            end

        endcase

    end

endmodule


// ============================================================
// 5. 8-BIT COMPARATOR
// Fault occurs when reading > threshold
// ============================================================

module comparator_8bit (
    input [7:0] selected_ch,
    input [7:0] selected_thres,
    output fault
);

    assign fault = (selected_ch > selected_thres);

endmodule


// ============================================================
// 6. 1-BIT FULL SUBTRACTOR
// ============================================================

module full_subtractor (
    input A,
    input B,
    input Bin,

    output Diff,
    output Bout
);

    assign Diff = A ^ B ^ Bin;

    assign Bout = (~A & B) |
                  (~(A ^ B) & Bin);

endmodule


// ============================================================
// 7. 8-BIT RIPPLE-BORROW SUBTRACTOR
// Uses eight full subtractor instances
// ============================================================

module subtractor_8bit (
    input [7:0] A,
    input [7:0] B,

    output [7:0] Diff,
    output Bout
);

    wire [7:0] borrow;

    full_subtractor FS0 (
        .A(A[0]), .B(B[0]), .Bin(1'b0),
        .Diff(Diff[0]), .Bout(borrow[0])
    );

    full_subtractor FS1 (
        .A(A[1]), .B(B[1]), .Bin(borrow[0]),
        .Diff(Diff[1]), .Bout(borrow[1])
    );

    full_subtractor FS2 (
        .A(A[2]), .B(B[2]), .Bin(borrow[1]),
        .Diff(Diff[2]), .Bout(borrow[2])
    );

    full_subtractor FS3 (
        .A(A[3]), .B(B[3]), .Bin(borrow[2]),
        .Diff(Diff[3]), .Bout(borrow[3])
    );

    full_subtractor FS4 (
        .A(A[4]), .B(B[4]), .Bin(borrow[3]),
        .Diff(Diff[4]), .Bout(borrow[4])
    );

    full_subtractor FS5 (
        .A(A[5]), .B(B[5]), .Bin(borrow[4]),
        .Diff(Diff[5]), .Bout(borrow[5])
    );

    full_subtractor FS6 (
        .A(A[6]), .B(B[6]), .Bin(borrow[5]),
        .Diff(Diff[6]), .Bout(borrow[6])
    );

    full_subtractor FS7 (
        .A(A[7]), .B(B[7]), .Bin(borrow[6]),
        .Diff(Diff[7]), .Bout(borrow[7])
    );

    assign Bout = borrow[7];

endmodule


// ============================================================
// 8. FAULT STATUS REGISTER
// Remembers the latest status of all four channels( when it moves from ch0 to ch1 it should remember whether ch0 was faulty or not)
// ============================================================

module fault_status_register (
    input clk,
    input reset,
    input enable,

    input [1:0] sel,
    input fault,

    output reg [3:0] fault_status
);

    always @(posedge clk) begin

        if (reset)
            fault_status <= 4'b0000;

        else if (enable) begin

            case (sel)

                2'b00: fault_status[0] <= fault;
                2'b01: fault_status[1] <= fault; //If enable = 1, the register is allowed to update;enable = 0,register has previous value
                2'b10: fault_status[2] <= fault;
  // also we have assign fault = (selected_ch > selected_thres);so basically if selected_ch>selected_thres then it will store fault=1 that will be assigned here

                2'b11: fault_status[3] <= fault;

            endcase

        end

    end

endmodule




// ============================================================
// 10. FOUR EVENT RECORDS + PENDING BITMAP
//
// Event format:
// [18:17] = Channel ID
// [16:9]  = Sensor reading
// [8:1]   = Deviation
// [0]     = Fault flag
// ============================================================

module multi_event_record (
    input clk,
    input reset,
    input enable,
    input fault,

    input [1:0] sel,
    input [7:0] selected_ch,
    input [7:0] deviation,

    input clear_event,
    input [1:0] clear_channel,

    output reg [18:0] event0,
    output reg [18:0] event1,
    output reg [18:0] event2,
    output reg [18:0] event3,

    output reg [3:0] pending
);

    always @(posedge clk) begin

        if (reset) begin

            event0 <= 19'd0;
            event1 <= 19'd0;
            event2 <= 19'd0;
            event3 <= 19'd0;

            pending <= 4'b0000;

        end

        else begin

            // Clear the event that has been transmitted
            if (clear_event)
                pending[clear_channel] <= 1'b0;

            // Store new fault events
            if (enable && fault) begin   // That means the code enters the block only when a fault has been detected.Therefore, the fault flag is always 1 for a newly recorded event.means see ch1 and ch3 is faulty so only those will be selected for event logging so only the faulty one will be shown according to our project . but if we are recording both faulty and normal reading then in place of 1'b1 it should be fault everywhere and only if(enable ) and some changes in pending bits

                case (sel)

                    2'b00: begin
                        event0 <= {
                            sel, selected_ch, deviation, 1'b1};  //all are given fault as 1'b1 cuz If Channel 2 has no fault no new event is stored If Channel 2 has a fault an event is stored with its fault flag set to 1.
 
                        pending[0] <= 1'b1;                             //Channel 0 has a fault event waiting to be transmitted
                    end

                    2'b01: begin
                        event1 <= {
                            sel, selected_ch, deviation, 1'b1
                        };
                        pending[1] <= 1'b1;
                    end

                    2'b10: begin
                        event2 <= {
                            sel, selected_ch, deviation, 1'b1
                        };
                        pending[2] <= 1'b1;
                    end

                    2'b11: begin
                        event3 <= {
                            sel, selected_ch, deviation, 1'b1
                        };
                        pending[3] <= 1'b1;
                    end

                endcase

            end

        end

    end

endmodule             // pending will actually be like 1010


// ============================================================
// 11. PRIORITY ENCODER
// Priority: CH3 > CH2 > CH1 > CH0
// ============================================================

module priority_encoder (
    input [3:0] pending,

    output reg [1:0] selected_channel,
    output reg valid
);

    always @(*) begin

        if (pending[3]) begin
            selected_channel = 2'b11;
            valid = 1'b1;
        end

        else if (pending[2]) begin
            selected_channel = 2'b10;
            valid = 1'b1;
        end

        else if (pending[1]) begin
            selected_channel = 2'b01;
            valid = 1'b1;
        end

        else if (pending[0]) begin
            selected_channel = 2'b00;
            valid = 1'b1;
        end

        else begin
            selected_channel = 2'b00;
            valid = 1'b0;
        end

    end

endmodule


// ============================================================
// 12. EVENT SELECTOR
// Selects one 19-bit event record   (ACTUALLY A MUX )
// ============================================================

module event_selector (
    input [18:0] event0,
    input [18:0] event1,
    input [18:0] event2,
    input [18:0] event3,

    input [1:0] selected_channel,  // THIS A SELECT LINE

    output reg [18:0] selected_event
);

    always @(*) begin

        case (selected_channel)

            2'b00: selected_event = event0;
            2'b01: selected_event = event1;
            2'b10: selected_event = event2;
            2'b11: selected_event = event3;

            default: selected_event = 19'd0;

        endcase

    end

endmodule


// ============================================================
// 13. 19-BIT PIPO PACKET REGISTER
// Loads the selected event in parallel
// ============================================================

module packet_register (
    input clk,
    input reset,
    input load,

    input [18:0] selected_event,

    output reg [18:0] packet
);

    always @(posedge clk) begin

        if (reset)
            packet <= 19'd0;

        else if (load)
            packet <= selected_event;

    end

endmodule


// ============================================================
// 14. 19-BIT PISO SHIFT REGISTER
//
// ============================================================

module piso_19bit (
    input clk,
    input reset,
    input start,

    input [18:0] data_in,

    output reg serial_out,
    output reg busy,
    output reg done
);

    reg [18:0] shift_reg;
    reg [4:0] count;

    always @(posedge clk) begin

        if (reset) begin

            shift_reg <= 19'd0;
            count <= 5'd0;
            serial_out <= 1'b0;
            busy <= 1'b0;
            done <= 1'b0;

        end

        else begin

            // Done is normally LOW
            done <= 1'b0;

            // Start transmission when transmitter is idle
            if (start && !busy) begin

                shift_reg <= data_in;
                count <= 5'd0;
                busy <= 1'b1;

            end

            // Transmit one bit per clock cycle
            else if (busy) begin

                // Output the most significant bit
                serial_out <= shift_reg[18];

                // Shift remaining bits towards MSB
                shift_reg <= {shift_reg[17:0], 1'b0};

                // Count transmitted bits
                count <= count + 1'b1;

                // Stop after transmitting 19 bits
                if (count == 5'd18) begin

                    busy <= 1'b0;
                    done <= 1'b1;

                end

            end

        end

    end

endmodule



// ============================================================
// 16. FSM CONTROLLER
//
// Controls:
// IDLE -> SCAN -> CHECK_EVENTS -> SELECT_EVENT
// -> LOAD_PACKET -> LOAD_PISO -> TRANSMIT
// -> CLEAR_EVENT -> CHECK_EVENTS
//
// When no pending events remain, scanning starts again.
// ============================================================

module fsm_controller (
    input clk,
    input reset,
    input tick,
    input pending_valid,
    input tx_done,

    output reg scan_enable,
    output reg packet_load,
    output reg piso_start,
    output reg clear_event,
    output reg busy
);

    reg [3:0] state;
    reg [1:0] scan_count;

    // State declarations

    parameter IDLE         = 4'd0;
    parameter SCAN         = 4'd1;
    parameter CHECK_EVENTS = 4'd2;
    parameter SELECT_EVENT = 4'd3;
    parameter LOAD_PACKET  = 4'd4;
    parameter LOAD_PISO    = 4'd5;
    parameter TRANSMIT     = 4'd6;
    parameter CLEAR_EVENT  = 4'd7;

    // --------------------------------------------------------
    // Sequential state transition logic
    // --------------------------------------------------------

    always @(posedge clk) begin

        if (reset) begin

            state <= IDLE;
            scan_count <= 2'b00;

        end

        else begin

            case (state)

                // Start scanning
                IDLE: begin
                    state <= SCAN;
                    scan_count <= 2'b00;
                end

                // Scan four channels
                SCAN: begin

                    if (tick) begin

                        if (scan_count == 2'd3) begin

                            scan_count <= 2'd0;
                            state <= CHECK_EVENTS;

                        end

                        else begin

                            scan_count <= scan_count + 1'b1;

                        end

                    end

                end

                // Check whether events are waiting
                CHECK_EVENTS: begin

                    if (pending_valid)
                        state <= SELECT_EVENT;

                    else
                        state <= SCAN;

                end

                // Priority encoder has selected an event
                SELECT_EVENT: begin
                    state <= LOAD_PACKET;
                end

                // Load the packet register
                LOAD_PACKET: begin
                    state <= LOAD_PISO;
                end

                // Load the PISO register
                LOAD_PISO: begin
                    state <= TRANSMIT;
                end

                // Transmit all 19 bits
                TRANSMIT: begin

                    if (tx_done)
                        state <= CLEAR_EVENT;

                end

                // Clear the transmitted event
                CLEAR_EVENT: begin
                    state <= CHECK_EVENTS;
                end

                default: begin

                    state <= IDLE;
                    scan_count <= 2'b00;

                end

            endcase

        end

    end


    // --------------------------------------------------------
    // Moore FSM output logic
    // Outputs depend on current state
    // --------------------------------------------------------

    always @(*) begin

        // Default values prevent latch inference

        scan_enable = 1'b0;
        packet_load = 1'b0;
        piso_start = 1'b0;
        clear_event = 1'b0;
        busy = 1'b1;

        case (state)

            IDLE: begin
                busy = 1'b0;
            end

            SCAN: begin
                scan_enable = tick;
            end

            LOAD_PACKET: begin
                packet_load = 1'b1;
            end

            LOAD_PISO: begin
                piso_start = 1'b1;
            end

            CLEAR_EVENT: begin
                clear_event = 1'b1;
            end

            default: begin
                // Default outputs remain zero
            end

        endcase

    end

endmodule

// ============================================================
// END OF PROJECT RTL
// ============================================================ `
