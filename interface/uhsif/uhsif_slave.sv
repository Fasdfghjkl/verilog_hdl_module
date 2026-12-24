module uhsif_slave #(
    parameter integer DATA_WIDTH = 16
)(
    input           clk,
    input           rstn,

    input           pclk,
    input           cs_n,
    input           wr_n,
    input           rd_n,
    input           oe_n,
    input           eop_n,
    input   [0:0]   sel,
    output          rdne,
    output          wrnf,
    output          af_n,
    output          ae,

    output          data_oe,
    input   [DATA_WIDTH-1:0] idata,
    output  [DATA_WIDTH-1:0] odata,

    input           rx_buf0_rd_en,
    input           tx_buf0_wr_en,
    output  [DATA_WIDTH-1:0] rx_data0,
    input   [DATA_WIDTH-1:0] tx_data0,

    output          rx_buf0_afull_cdc,
    output          rx_buf0_aempty_clk,
    output          rx_buf0_empty_clk,
    output          tx_buf0_afull_clk,
    output          tx_buf0_full_clk,
    output          tx_buf0_aempty_cdc,

    output          rx_zero_trig,
    output          rx_done_trig,
    output          tx_done_trig
);

// reset logic
logic uhsif_rstn;
assign uhsif_rstn = rstn & (rd_n | eop_n);

// zero package
logic wr_zero_valid;
logic [1:0] wr_zero_flag_reg;
always_ff@(posedge pclk or negedge uhsif_rstn) begin
    if(uhsif_rstn == 1'b0) begin
        wr_zero_valid <= 1'b0;
    end else if((cs_n == 1'b0) && (wr_n == 1'b1) && (eop_n == 1'b0)) begin
        wr_zero_valid <= 1'b1;
    end else begin
        wr_zero_valid <= 1'b0;
    end
end
always_ff@(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        wr_zero_flag_reg <= 2'b0;
    end else begin
        wr_zero_flag_reg <= {wr_zero_flag_reg[0], wr_zero_valid};
    end
end
assign rx_zero_trig = wr_zero_flag_reg[0] & ~wr_zero_flag_reg[1];

// write data
logic eop_n_dy;
logic wr_end_flag;
logic wr_end_state;
logic rx_buf0_full;
logic rx_buf0_afull;
logic rx_sel;
always_ff@(posedge pclk or negedge uhsif_rstn) begin
    if(uhsif_rstn == 1'b0) begin
        eop_n_dy <= 1'b1;
    end else begin
        eop_n_dy <= eop_n;
    end
end
always_ff@(posedge pclk or negedge rstn) begin
    if(rstn == 1'b0) begin
        wr_end_flag <= 1'b0;
    end else begin
        wr_end_flag <= eop_n & ~eop_n_dy;
    end
end
always_ff@(posedge pclk or negedge rstn) begin
    if(rstn == 1'b0) begin
        wr_end_state <= 1'b0;
    end else if(wr_end_flag == 1'b1) begin
        wr_end_state <= 1'b1;
    end else begin
        wr_end_state <= 1'b0;
    end
end

assign wrnf = ~wr_end_state & ~rx_buf0_full;
assign af_n = ~wr_end_state & ~rx_buf0_full;
// assign af = wr_end_state | rx_buf0_afull;

assign rx_sel = 1'b0;

logic [1:0] wr_done_trig_cdc;
always_ff@(posedge clk or negedge uhsif_rstn) begin
    if(uhsif_rstn == 1'b0) begin
        wr_done_trig_cdc <= 2'b11;
    end else begin
        wr_done_trig_cdc <= {wr_done_trig_cdc[0], (wr_n & eop_n)};
    end
end
assign rx_done_trig = wr_done_trig_cdc[0] & ~wr_done_trig_cdc[1];

// read data
logic rd_n_dy;
logic rd_end_flag;
logic rd_end_state;
logic tx_buf0_empty;
logic tx_buf0_aempty;
logic tx_sel;
always_ff@(posedge pclk or negedge uhsif_rstn) begin
    if(uhsif_rstn == 1'b0) begin
        rd_n_dy <= 1'b1;
    end else begin
        rd_n_dy <= rd_n;
    end
end
always_ff@(posedge pclk or negedge uhsif_rstn) begin
    if(uhsif_rstn == 1'b0) begin
        rd_end_flag <= 1'b0;
    end else begin
        rd_end_flag <= rd_n & ~rd_n_dy;
    end
end
always_ff@(posedge pclk or negedge rstn) begin
    if(rstn == 1'b0) begin
        rd_end_state <= 1'b0;
    end else if(rd_end_flag == 1'b1) begin
        rd_end_state <= 1'b1;
    end else begin
        rd_end_state <= 1'b0;
    end
end

assign rdne = ~rd_end_state & ~tx_buf0_empty;
// assign ae_n = ~rd_end_state & ~tx_buf0_aempty;
assign ae = rd_end_state | tx_buf0_empty;

assign tx_sel = 1'b0;

assign data_oe = ~cs_n & ~oe_n;

logic [1:0] oe_n_cdc;
always_ff@(posedge clk or negedge uhsif_rstn) begin
    if(uhsif_rstn == 1'b0) begin
        oe_n_cdc <= 2'b11;
    end else begin
        oe_n_cdc <= {oe_n_cdc[0], oe_n};
    end
end
assign tx_done_trig = oe_n_cdc[0] & ~oe_n_cdc[1];

// data fifo rx0
logic fifo_rx_wr_en0;
assign fifo_rx_wr_en0 = uhsif_rstn & ~cs_n & ~rx_sel & ~wr_n & eop_n;

fifo_uhsif fifo_uhsif_rx0 (
    .wr_clk(pclk),          // input wire wr_clk
    .rd_clk(clk),          // input wire rd_clk

    .din(idata),                // input wire [15 : 0] din
    .wr_en(fifo_rx_wr_en0),            // input wire wr_en
    .rd_en(rx_buf0_rd_en),            // input wire rd_en
    .dout(rx_data0),              // output wire [15 : 0] dout
    
    .full(rx_buf0_full),              // output wire full
    .almost_full(rx_buf0_afull),      // output wire almost_full
    .prog_full(),          // output wire prog_full
    .empty(rx_buf0_empty_clk),            // output wire empty
    .almost_empty(rx_buf0_aempty_clk),    // output wire almost_empty

    .rd_data_count(),  // output wire [11 : 0] rd_data_count
    .wr_data_count()  // output wire [11 : 0] wr_data_count
);
// fifo_uhsif fifo_uhsif_rx0 (
// 	.Data(idata), //input [15:0] Data

// 	.WrClk(pclk), //input WrClk
// 	.RdClk(clk), //input RdClk
// 	.WrEn(fifo_rx_wr_en0), //input WrEn
// 	.RdEn(rx_buf0_rd_en), //input RdEn
// 	.Wnum(), //output [11:0] Wnum
// 	.Rnum(), //output [11:0] Rnum
// 	.Almost_Empty(rx_buf0_aempty_clk), //output Almost_Empty
// 	.Almost_Full(rx_buf0_afull), //output Almost_Full

// 	.Q(rx_data0), //output [15:0] Q

// 	.Empty(rx_buf0_empty_clk), //output Empty
// 	.Full(rx_buf0_full) //output Full
// );

logic rx_buf0_afull_reg;
always_ff@(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        rx_buf0_afull_reg <= 1'b0;
    end else begin
        rx_buf0_afull_reg <= rx_buf0_afull;
    end
end
assign rx_buf0_afull_cdc = rx_buf0_afull_reg;

// data fifo tx0
logic fifo_tx_rd;
logic [1:0] csn_pipe;
logic fifo_tx_rd_en0;
always_ff@(posedge pclk or negedge uhsif_rstn) begin
    if(uhsif_rstn == 1'b0) begin
        fifo_tx_rd <= 1'b0;
        csn_pipe <= 2'b0;
    end else begin
        fifo_tx_rd <= ~rd_n_dy;
        csn_pipe <= {csn_pipe[0], cs_n};
    end
end
assign fifo_tx_rd_en0 = ~csn_pipe[1] & ~tx_sel & fifo_tx_rd;

fifo_uhsif fifo_uhsif_tx0 (
    .wr_clk(clk),          // input wire wr_clk
    .rd_clk(pclk),          // input wire rd_clk

    .din(tx_data0),                // input wire [15 : 0] din
    .wr_en(tx_buf0_wr_en),            // input wire wr_en
    .rd_en(fifo_tx_rd_en0),            // input wire rd_en
    .dout(odata),              // output wire [15 : 0] dout
    
    .full(tx_buf0_full_clk),              // output wire full
    .almost_full(tx_buf0_afull_clk),      // output wire almost_full
    .prog_full(),          // output wire prog_full
    .empty(tx_buf0_empty),            // output wire empty
    .almost_empty(tx_buf0_aempty),    // output wire almost_empty

    .rd_data_count(),  // output wire [11 : 0] rd_data_count
    .wr_data_count()  // output wire [11 : 0] wr_data_count
);
// fifo_uhsif fifo_uhsif_tx0 (
// 	.Data(tx_data0), //input [15:0] Data

// 	.WrClk(clk), //input WrClk
// 	.RdClk(pclk), //input RdClk
// 	.WrEn(tx_buf0_wr_en), //input WrEn
// 	.RdEn(fifo_tx_rd_en0), //input RdEn
// 	.Wnum(), //output [11:0] Wnum
// 	.Rnum(), //output [11:0] Rnum
// 	.Almost_Empty(tx_buf0_aempty), //output Almost_Empty
// 	.Almost_Full(tx_buf0_afull_clk), //output Almost_Full

// 	.Q(odata), //output [15:0] Q

// 	.Empty(tx_buf0_empty), //output Empty
// 	.Full(tx_buf0_full_clk) //output Full
// );

logic tx_buf0_aempty_reg;
always_ff@(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        tx_buf0_aempty_reg <= 1'b0;
    end else begin
        tx_buf0_aempty_reg <= tx_buf0_aempty;
    end
end
assign tx_buf0_aempty_cdc = tx_buf0_aempty_reg;

endmodule
