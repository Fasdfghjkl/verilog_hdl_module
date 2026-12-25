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

    // ad9258 connectiion
    input   [13:0]  ad9258_da,
    input           ad9258_dcoa,
    input           ad9258_ora,
    input   [13:0]  ad9258_db,
    input           ad9258_dcob,
    input           ad9258_orb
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

// ad9258
logic da_over;
logic db_over;
logic m_axis_da_tvalid;
logic [15:0] m_axis_da_tdata;
logic m_axis_db_tvalid;
logic [15:0] m_axis_db_tdata;

ad9258 ad9258_isnt (
    .clk(sys_clk),
    .rstn(sys_rstn),

    // axis
    .m_axis_da_tvalid(m_axis_da_tvalid),
    .m_axis_da_tdata(m_axis_da_tdata),
    .m_axis_db_tvalid(m_axis_db_tvalid),
    .m_axis_db_tdata(m_axis_db_tdata),

    // indcate
    .da_over(da_over),
    .db_over(db_over),

    // ad9258 connectiion
    .ad9258_da(ad9258_da),
    .ad9258_dcoa(ad9258_dcoa),
    .ad9258_ora(ad9258_ora),
    .ad9258_db(ad9258_db),
    .ad9258_dcob(ad9258_dcob),
    .ad9258_orb(ad9258_orb)
);

// ila
ila_adda ila_adda_inst (
	.clk(sys_clk), // input wire clk

	.probe0(da_over), // input wire [0:0]  probe0  
	.probe1(m_axis_da_tvalid), // input wire [0:0]  probe1 
	.probe2(m_axis_da_tdata), // input wire [15:0]  probe2 
	.probe3(db_over), // input wire [0:0]  probe3 
	.probe4(m_axis_db_tvalid), // input wire [0:0]  probe4 
	.probe5(m_axis_db_tdata) // input wire [15:0]  probe5
);

endmodule
