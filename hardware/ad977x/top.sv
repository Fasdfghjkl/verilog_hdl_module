`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/12/22 20:14:45
// Design Name: 
// Module Name: top
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module top(
    input           clk,

    // ad9779 connectiion
    output          ad9779_sclk,
    output          ad9779_csb,
    inout           ad9779_sdio,

    input           ad9779_dclk,
    output  [13:0]  ad9779_di,
    output  [13:0]  ad9779_dq
);

// system clock
logic sys_clk;
logic sys_rstn;
clk_wiz_sys clk_wiz_sys_inst (
    // Clock out ports
    .clk_out1(sys_clk),     // output clk_out1
    // Status and control signals
    .locked(sys_rstn),       // output locked
    // Clock in ports
    .clk_in1(clk)      // input clk_in1
);

// vio control
logic sinc_en;
logic duc_en;
logic [3:0] duc_val;
vio_adda vio_adda_inst (
    .clk(sys_clk),                // input wire clk

    .probe_out0(sinc_en),  // output wire [0 : 0] probe_out0
    .probe_out1(duc_en),  // output wire [0 : 0] probe_out1
    .probe_out2(duc_val)  // output wire [3 : 0] probe_out2
);

logic rom_en;
logic [13:0] addr_di;
logic [13:0] addr_dq;
vio_freq vio_freq_inst (
  .clk(ad9779_dclk),                // input wire clk

  .probe_out0(rom_en),  // output wire [0 : 0] probe_out0
  .probe_out1(addr_di),  // output wire [13 : 0] probe_out1
  .probe_out2(addr_dq)  // output wire [13 : 0] probe_out2
);

// ad9779 control
logic ad9779_sdata_oe;
logic ad9779_sdi;
logic ad9779_sdo;

ad977x_ctrl_test ad977x_ctrl_test_inst (
    .clk(sys_clk),
    .rstn(sys_rstn),

    .sinc_en(sinc_en),
    .duc_en(duc_en),
    .duc_val(duc_val),

    .sclk(ad9779_sclk),
    .csb(ad9779_csb),
    .sdata_oe(ad9779_sdata_oe),
    .sdi(ad9779_sdi),
    .sdo(ad9779_sdo)
);
assign ad9779_sdi = ad9779_sdio;
assign ad9779_sdio = (ad9779_sdata_oe == 1'b1) ? ad9779_sdo : 1'bz;

// ad9779 data
logic [13:0] addr_acc_di;
logic [13:0] addr_acc_dq;
logic [13:0] ad9779_rom_di;
logic [13:0] ad9779_rom_dq;

always_ff@(posedge ad9779_dclk or negedge sys_rstn) begin
    if(sys_rstn == 1'b0) begin
        addr_acc_di <= 14'h0;
        addr_acc_dq <= 14'h0;
    end else begin
        addr_acc_di <= addr_acc_di + addr_di;
        addr_acc_dq <= addr_acc_dq + addr_dq;
    end
end

blk_mem_gen_wave blk_mem_gen_wave_di (
    .clka(ad9779_dclk),    // input wire clka
    .addra(addr_acc_di),  // input wire [13 : 0] addra
    .douta(ad9779_rom_di)  // output wire [13 : 0] douta
);
blk_mem_gen_wave blk_mem_gen_wave_dq (
    .clka(ad9779_dclk),    // input wire clka
    .addra(addr_acc_dq),  // input wire [13 : 0] addra
    .douta(ad9779_rom_dq)  // output wire [13 : 0] douta
);

assign ad9779_di = (rom_en == 1'b1) ? ad9779_rom_di : 14'h1000;
assign ad9779_dq = (rom_en == 1'b1) ? ad9779_rom_dq : 14'h0;

endmodule
