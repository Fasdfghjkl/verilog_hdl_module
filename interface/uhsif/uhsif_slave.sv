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
    output          ae_n,

    output          data_oe,
    input   [DATA_WIDTH-1:0] idata,
    output  [DATA_WIDTH-1:0] odata,

    input           rx_buf0_rd_en,
    input           tx_buf0_wr_en,
    output  [DATA_WIDTH-1:0] rx_data0,
    input   [DATA_WIDTH-1:0] tx_data0,

    output          rx_buf0_empty,
    output          tx_buf0_full,

    output          wt_zero_flag
);

// write data
logic eop_n_dy;
logic wr_end_flag;
logic wr_end_state;
logic rx_buf0_full;
logic rx_buf0_afull;
logic rx_sel;
always_ff@(posedge pclk or negedge rstn) begin
    if(rstn == 1'b0) begin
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
assign af_n = ~wr_end_state & ~rx_buf0_afull;

assign rx_sel = 1'b0;

// zero package
logic wt_zero_valid;
logic [2:0] wt_zero_flag_reg;
always_ff@(posedge pclk or negedge rstn) begin
    if(rstn == 1'b0) begin
        wt_zero_valid <= 1'b0;
    end else if((cs_n == 1'b0) && (wr_n == 1'b1) && (eop_n == 1'b0)) begin
        wt_zero_valid <= 1'b1;
    end else begin
        wt_zero_valid <= 1'b0;
    end
end
always_ff@(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        wt_zero_flag_reg <= 3'b0;
    end else begin
        wt_zero_flag_reg <= {wt_zero_flag_reg[1:0], wt_zero_valid};
    end
end
assign wt_zero_flag = ~wt_zero_flag_reg[2] & wt_zero_flag_reg[1];

// read data
logic rd_n_dy;
logic rd_end_flag;
logic rd_end_state;
logic tx_buf0_empty;
logic tx_buf0_aempty;
logic tx_sel;
always_ff@(posedge pclk or negedge rstn) begin
    if(rstn == 1'b0) begin
        rd_n_dy <= 1'b1;
    end else begin
        rd_n_dy <= rd_n;
    end
end
always_ff@(posedge pclk or negedge rstn) begin
    if(rstn == 1'b0) begin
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
assign ae_n = ~rd_end_state & ~tx_buf0_aempty;

assign tx_sel = 1'b0;

assign data_oe = ~oe_n;

// data fifo
logic fifo_rx_wr_en0;
assign fifo_wr_en0 = ~rx_sel & ~wr_n;
fifo_uhsif fifo_uhsif_rx0 (
    .rst(~rstn),                // input wire rst
    .wr_clk(pclk),          // input wire wr_clk
    .rd_clk(clk),          // input wire rd_clk

    .din(idata),                // input wire [15 : 0] din
    .wr_en(fifo_wr_en0),            // input wire wr_en
    .rd_en(rx_buf0_rd_en),            // input wire rd_en
    .dout(rx_data0),              // output wire [15 : 0] dout
    
    .full(rx_buf0_full),              // output wire full
    .empty(rx_buf0_empty),            // output wire empty
    .prog_full(rx_buf0_afull),    // output wire prog_full
    .prog_empty()  // output wire prog_empty
);

logic fifo_tx_rd;
logic fifo_tx_rd_en0;
always_ff@(posedge pclk or negedge rstn) begin
    if(rstn == 1'b0) begin
        fifo_tx_rd <= 1'b0;
    end else begin
        fifo_tx_rd <= ~rd_n_dy;
    end
end
assign fifo_tx_rd_en0 = ~tx_sel & fifo_tx_rd;
fifo_uhsif fifo_uhsif_tx0 (
    .rst(~rstn),                // input wire rst
    .wr_clk(clk),          // input wire wr_clk
    .rd_clk(pclk),          // input wire rd_clk

    .din(tx_data0),                // input wire [15 : 0] din
    .wr_en(tx_buf0_wr_en),            // input wire wr_en
    .rd_en(fifo_tx_rd_en0),            // input wire rd_en
    .dout(odata),              // output wire [15 : 0] dout
    
    .full(tx_buf0_full),              // output wire full
    .empty(tx_buf0_empty),            // output wire empty
    .prog_full(),    // output wire prog_full
    .prog_empty(tx_buf0_aempty)  // output wire prog_empty
);

endmodule
