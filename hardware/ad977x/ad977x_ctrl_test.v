module ad977x_ctrl_test (
    input           clk,       // ad9779_dclk, 125 MHz in normal operation
    input           rstn,      // Clock Wizard locked, asynchronous to clk

    input           sinc_en,
    input           duc_en,
    input   [3:0]   duc_val,  // Table 19 mode, 4'h2 = +125 MHz at 1 GSPS

    output          sclk,
    output          csb,
    output          sdata_oe,
    input           sdi,
    output          sdo
);

// Assert reset asynchronously and release both blocks together on DCLK.
(* ASYNC_REG = "TRUE" *) reg [1:0] rstn_sync;
wire dclk_rstn = rstn_sync[1];

always @(posedge clk or negedge rstn) begin
    if(!rstn)
        rstn_sync <= 2'b00;
    else
        rstn_sync <= {rstn_sync[0], 1'b1};
end

// VIO and the SPI controller share DCLK.
wire [3:0] duc_req = duc_en ? duc_val : 4'h0;

// The same two register writes are used at startup and during operation.
localparam [3:0] SET_SINC     = 4'd6,
                 SET_DUC      = 4'd7,
                 AUTO_LOCK    = 4'd12,
                 READ_BAND    = 4'd13,
                 FIX_BAND     = 4'd14,
                 FINAL_LOCK   = 4'd15;

reg  [3:0]  step;
reg  [15:0] frame;
reg  [5:0]  pll_band;

// Single-byte SPI frames, {instruction, data}. The initial all-zero write
// restores MSB first even if an earlier FPGA image selected LSB first.
// AD9779ABSVZ, Rev. C, Tables 14, 19, 22 and 23.
always @(*) begin
    case(step)
        4'd0:         frame = 16'h00_00;
        4'd1:         frame = 16'h00_20; // Assert soft reset
        4'd2:         frame = 16'h00_00; // Release soft reset
        4'd3:         frame = 16'h00_80; // Bidirectional SDIO, MSB first
        4'd4:         frame = 16'h04_00; // Clear previous DATACLK delay
        4'd5:         frame = 16'h03_40; // Bit 6 must be 1, extra divider = 1
        SET_SINC:     frame = {8'h02, 4'b0000, sinc_en, 3'b000}; // Signed parallel I/Q
        SET_DUC:      frame = {8'h01, 2'b11, duc_req, 2'b00};    // 8x, no zero stuffing
        4'd8:         frame = 16'h0A_0F; // PLL loop bandwidth
        4'd9:         frame = 16'h08_17; // Start near 1 GHz (band 5), drive = 11
        4'd10:        frame = 16'h09_93; // PLL on, N1 = 1, N2 = 8, bias = 011
        4'd11:        frame = 16'h08_FF; // Start automatic band selection
        AUTO_LOCK,
        FINAL_LOCK:   frame = 16'h80_00; // PLL lock in 0x00[1]
        READ_BAND:    frame = 16'h88_00;
        FIX_BAND:     frame = {8'h08, pll_band, 2'b11}; // Room-temperature test
    endcase
end

// REFCLK * N2 = 1 GHz DACCLK. DATACLK = DACCLK / 8 = 125 MHz.
localparam [2:0] GAP       = 3'd0,
                 LOAD_DATA = 3'd1,
                 SEND_CMD  = 3'd2,
                 WAIT_SPI  = 3'd3,
                 RESULT    = 3'd4,
                 IDLE      = 3'd5;

reg  [2:0]  state;
reg  [10:0] gap_cnt;
reg         initialized;
reg         sinc_sent;
reg  [3:0]  duc_sent;
wire        sinc_pending = (sinc_en != sinc_sent);
wire        duc_pending  = (duc_req != duc_sent);
wire [31:0] rdata;
wire        busy = rdata[0]; // CMD register selected in WAIT_SPI

always @(posedge clk or negedge dclk_rstn) begin
    if(!dclk_rstn) begin
        state <= GAP;
        step <= 4'd0;
        gap_cnt <= 0;
        pll_band <= 0;
        initialized <= 1'b0;
        sinc_sent <= 1'b0;
        duc_sent <= 4'h0;
    end
    else begin
        case(state)
            GAP: begin
                // 1250 DCLK cycles: 10 us at 125 MHz, longer before PLL lock.
                if(gap_cnt == 11'd1249) begin
                    gap_cnt <= 0;
                    state <= frame[15] ? SEND_CMD : LOAD_DATA;
                end
                else
                    gap_cnt <= gap_cnt + 1'b1;
            end
            LOAD_DATA: begin
                // Record the exact payload staged in the SPI driver. Any
                // later input change remains pending until the frame ends.
                if(step == SET_SINC)
                    sinc_sent <= frame[3];
                if(step == SET_DUC)
                    duc_sent <= frame[5:2];
                state <= SEND_CMD;
            end
            SEND_CMD:  state <= WAIT_SPI;
            WAIT_SPI:  if(!busy) state <= initialized ? IDLE : RESULT;
            RESULT: begin
                state <= GAP;
                case(step)
                    AUTO_LOCK: if(rdata[1]) step <= READ_BAND;
                    READ_BAND: begin
                        if(rdata[7:2] != 6'd63) begin
                            pll_band <= rdata[7:2];
                            step <= FIX_BAND;
                        end
                    end
                    FINAL_LOCK: if(rdata[1]) begin
                        initialized <= 1'b1;
                        state <= IDLE;
                    end
                    default: step <= step + 1'b1;
                endcase
            end
            IDLE: begin
                // Alternate when both registers need updates.
                if(sinc_pending || duc_pending) begin
                    if(sinc_pending && (!duc_pending || step != SET_SINC))
                        step <= SET_SINC;
                    else
                        step <= SET_DUC;
                    state <= LOAD_DATA;
                end
            end
        endcase
    end
end

// Stage the payload at word 1, issue the command at word 0 and poll busy.
axi_ad977x_serial #(
    .SCK_DIV(8) // 200 MHz / 8 = 25 MHz
) axi_ad977x_serial_inst (
    .clk(clk),
    .rstn(dclk_rstn),

    .waddr(state == LOAD_DATA ? 4'd1 : 4'd0),
    .raddr(state == RESULT ? 4'd1 : 4'd0),
    .wdata({24'b0, state == LOAD_DATA ? frame[7:0] : frame[15:8]}),
    .wr_en(state == LOAD_DATA || state == SEND_CMD),
    .wstrb(4'b0001),
    .rdata(rdata),

    .sclk(sclk),
    .csb(csb),
    .sdata_oe(sdata_oe),
    .sdi(sdi),
    .sdo(sdo)
);

endmodule
