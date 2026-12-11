module ad9258 #(
    parameter READ_FRAME_LOCATE = 3'h3
)(
    input           clk,
    input           rstn,

    // axis
    output          m_axis_da_tvalid,
    output signed [15:0]  m_axis_da_tdata,
    output          m_axis_db_tvalid,
    output signed [15:0]  m_axis_db_tdata,

    // indcate
    output          da_over,
    output          db_over,

    // ad9258 connectiion
    input   [13:0]  ad9258_da,
    input           ad9258_dcoa,
    input           ad9258_ora,
    input   [13:0]  ad9258_db,
    input           ad9258_dcob,
    input           ad9258_orb
);

// cdc logic
reg [2:0] dcoa_buf_index;
reg [2:0] dcob_buf_index;
reg framea_rd_valid;
reg frameb_rd_valid;
reg [1:0]frame_rd_valid_reg;
wire frame_rd_flag;
reg [2:0] buf_index;
reg data_valid;
reg data_valid_dy;
wire [15:0] cdca_buf;
wire [15:0] cdcb_buf;

// dco area
always @(posedge ad9258_dcoa or negedge rstn) begin
    if(rstn == 1'b0) begin
        dcoa_buf_index <= 3'h0;
    end else begin
        dcoa_buf_index <= dcoa_buf_index + 1'h1;
    end
end
always @(posedge ad9258_dcob or negedge rstn) begin
    if(rstn == 1'b0) begin
        dcob_buf_index <= 3'h0;
    end else begin
        dcob_buf_index <= dcob_buf_index + 1'h1;
    end
end

always @(posedge ad9258_dcoa or negedge rstn) begin
    if(rstn == 1'b0) begin
        framea_rd_valid <= 1'b0;
    end else if(dcoa_buf_index == 3'h0) begin
        framea_rd_valid <= 1'b0;
    end else if(dcoa_buf_index == READ_FRAME_LOCATE) begin
        framea_rd_valid <= 1'b1;
    end
end
always @(posedge ad9258_dcob or negedge rstn) begin
    if(rstn == 1'b0) begin
        frameb_rd_valid <= 1'b0;
    end else if(dcob_buf_index == 3'h0) begin
        frameb_rd_valid <= 1'b0;
    end else if(dcob_buf_index == READ_FRAME_LOCATE) begin
        frameb_rd_valid <= 1'b1;
    end
end

// clk area
always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        frame_rd_valid_reg <= 2'b0;
    end else begin
        frame_rd_valid_reg <= {frame_rd_valid_reg[0], (framea_rd_valid & frameb_rd_valid)};
    end
end
assign frame_rd_flag = frame_rd_valid_reg[0] & ~frame_rd_valid_reg[1];

always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        buf_index <= 3'h7;
    end else if(frame_rd_flag == 1'b1)begin
        buf_index <= 3'h0;
    end else if(buf_index != 3'h7) begin
        buf_index <= buf_index + 1'h1;
    end
end

always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        data_valid <= 1'b0;
    end else if(frame_rd_flag == 1'b1) begin
        data_valid <= 1'b1;
    end else if(buf_index == 3'h7) begin
        data_valid <= 1'b0;
    end
end

assign m_axis_da_tdata = {{3{~cdca_buf[13]}}, cdca_buf[12:0]};
assign m_axis_db_tdata = {{3{~cdcb_buf[13]}}, cdcb_buf[12:0]};

always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        data_valid_dy <= 1'b0;
    end else begin
        data_valid_dy <= data_valid;
    end
end
assign m_axis_da_tvalid = data_valid_dy;
assign m_axis_db_tvalid = data_valid_dy;

assign da_over = cdca_buf[14];
assign db_over = cdcb_buf[14];

// cdc area
blk_mem_gen_cdc blk_mem_gen_cdc_a (
  .clka(ad9258_dcoa),    // input wire clka
  .wea(rstn),      // input wire [0 : 0] wea
  .addra(dcoa_buf_index),  // input wire [2 : 0] addra
  .dina({1'b0, ad9258_ora, ad9258_da}),    // input wire [15 : 0] dina

  .clkb(clk),    // input wire clkb
  .addrb(buf_index),  // input wire [2 : 0] addrb
  .doutb(cdca_buf)  // output wire [15 : 0] doutb
);

blk_mem_gen_cdc blk_mem_gen_cdc_b (
  .clka(ad9258_dcob),    // input wire clka
  .wea(rstn),      // input wire [0 : 0] wea
  .addra(dcob_buf_index),  // input wire [2 : 0] addra
  .dina({1'b0, ad9258_orb, ad9258_db}),    // input wire [15 : 0] dina

  .clkb(clk),    // input wire clkb
  .addrb(buf_index),  // input wire [2 : 0] addrb
  .doutb(cdcb_buf)  // output wire [15 : 0] doutb
);

endmodule
