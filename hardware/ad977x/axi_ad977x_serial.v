module axi_ad977x_serial #(
    parameter integer AXI_DATA_WIDTH = 32,
    parameter integer AXI_ADDR_LEN = 4,
    parameter integer SCK_DIV = 8       // even divider, 200 MHz / 8 = 25 MHz
)(
    input           clk,
    input           rstn,

    input   [AXI_ADDR_LEN - 1:0]   waddr,
    input   [AXI_ADDR_LEN - 1:0]   raddr,
    input   [AXI_DATA_WIDTH - 1:0]  wdata,
    input           wr_en,
    input   [3:0]   wstrb,
    output  [AXI_DATA_WIDTH - 1:0]  rdata,

    output reg      sclk,
    output          csb,
    output reg      sdata_oe,
    input           sdi,
    output          sdo
);

// Word addresses, as in axi_rom. For writes, stage DATA before issuing CMD.
// Writing CMD byte 0 starts one frame when idle. Busy commands are ignored.
// CMD  W[7:0] = {read, N1, N0, addr[4:0]}, R[0] = busy
// DATA W = TX payload, R = last completed RX payload (both right aligned)
// For an MSB-first burst, addr is the highest register address.
localparam [AXI_ADDR_LEN-1:0] AXI_CMD  = 0;
localparam [AXI_ADDR_LEN-1:0] AXI_DATA = 1;

reg         busy;
reg  [31:0] tx_data;
reg  [31:0] rx_data;
wire        start = wr_en && (waddr == AXI_CMD) && wstrb[0] && !busy;

assign rdata = (raddr == AXI_CMD)  ? {31'b0, busy} :
               (raddr == AXI_DATA) ? rx_data : 32'b0;

integer i;
always @(posedge clk or negedge rstn) begin
    if(!rstn) begin
        tx_data <= 32'b0;
    end
    else if(wr_en && (waddr == AXI_DATA)) begin
        for(i = 0; i < 4; i = i + 1) begin
            if(wstrb[i])
                tx_data[8*i +: 8] <= wdata[8*i +: 8];
        end
    end
end

// AD9779 Rev. A, Table 10: N1:N0 = 00/01/10/11 for 1/3/2/4 bytes.
wire [1:0]  bytes_minus_one = {wdata[5], wdata[6]};
wire [31:0] tx_aligned = tx_data << {~bytes_minus_one, 3'b000};

// Mode 0. Both SCK edges are clock enables in the system clock domain.
reg  [$clog2(SCK_DIV)-1:0] div_cnt;
wire sck_rise = busy && (div_cnt == SCK_DIV/2 - 1);
wire sck_fall = busy && (div_cnt == SCK_DIV - 1);

always @(posedge clk or negedge rstn) begin
    if(!rstn) begin
        div_cnt <= 0;
        sclk <= 1'b0;
    end
    else if(sck_fall) begin
        div_cnt <= 0;
        sclk <= 1'b0;
    end
    else if(busy) begin
        div_cnt <= div_cnt + 1'b1;
        if(sck_rise)
            sclk <= 1'b1;
    end
end

reg         is_read;
reg  [5:0]  bit_cnt;
reg  [5:0]  last_bit;
reg  [39:0] tx_shift;
reg  [31:0] rx_shift;

assign csb = ~busy;
assign sdo = tx_shift[39];

// For 3-wire SPI at the top level:
// assign SDIO = sdata_oe ? sdo : 1'bz;
// assign sdi = SDIO;
always @(posedge clk or negedge rstn) begin
    if(!rstn) begin
        busy <= 1'b0;
        sdata_oe <= 1'b0;
        is_read <= 1'b0;
        bit_cnt <= 0;
        last_bit <= 0;
        tx_shift <= 0;
        rx_shift <= 0;
        rx_data <= 0;
    end
    else if(start) begin
        busy <= 1'b1;
        sdata_oe <= 1'b1;
        is_read <= wdata[7];
        bit_cnt <= 0;
        last_bit <= 6'd15 + {1'b0, bytes_minus_one, 3'b000}; // 15, 23, 31 or 39
        tx_shift <= {wdata[7:0], wdata[7] ? 32'b0 : tx_aligned};
        rx_shift <= 0;
    end
    else if(busy) begin
        // Release SDIO one clk after A0 is sampled, before the DAC drives D7.
        if(is_read && (bit_cnt == 7) && (div_cnt == SCK_DIV/2))
            sdata_oe <= 1'b0;

        if(sck_rise && is_read && (bit_cnt >= 8))
            rx_shift <= {rx_shift[30:0], sdi};

        if(sck_fall) begin
            tx_shift <= {tx_shift[38:0], 1'b0};
            bit_cnt <= bit_cnt + 1'b1;
            if(bit_cnt == last_bit) begin
                busy <= 1'b0;
                sdata_oe <= 1'b0;
                if(is_read)
                    rx_data <= rx_shift;
            end
        end
    end
end

endmodule
