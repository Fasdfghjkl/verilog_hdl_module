module ad9258 (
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

assign m_axis_da_tvalid = rstn;
assign m_axis_db_tvalid = rstn;

// cdc logic
reg [1:0] dcoa_buf_index;
reg [1:0] dcob_buf_index;
reg [1:0] dcoa_index_valid;
reg [1:0] dcob_index_valid;
reg [1:0] indexa_valid;
reg [1:0] indexb_valid;
reg [1:0] bufa_index;
reg [1:0] bufb_index;
wire [15:0] cdca_buf;
wire [15:0] cdcb_buf;

// dco area
always @(posedge ad9258_dcoa or negedge rstn) begin
    if(rstn == 1'b0) begin
        dcoa_buf_index <= 2'h0;
    end else begin
        dcoa_buf_index <= dcoa_buf_index + 1'h1;
    end
end
always @(posedge ad9258_dcob or negedge rstn) begin
    if(rstn == 1'b0) begin
        dcob_buf_index <= 2'h0;
    end else begin
        dcob_buf_index <= dcob_buf_index + 1'h1;
    end
end

always @(posedge ad9258_dcoa or negedge rstn) begin
    if(rstn == 1'b0) begin
        dcoa_index_valid <= 2'b0;
    end else begin
        case(dcoa_buf_index)
        2'h0: dcoa_index_valid <= 2'b00;
        2'h1: dcoa_index_valid <= 2'b01;
        2'h2: dcoa_index_valid <= 2'b11;
        2'h3: dcoa_index_valid <= 2'b10;
        endcase
    end
end
always @(posedge ad9258_dcob or negedge rstn) begin
    if(rstn == 1'b0) begin
        dcob_index_valid <= 2'b0;
    end else begin
        case(dcob_buf_index)
        2'h0: dcob_index_valid <= 2'b00;
        2'h1: dcob_index_valid <= 2'b01;
        2'h2: dcob_index_valid <= 2'b11;
        2'h3: dcob_index_valid <= 2'b10;
        endcase
    end
end

// clk area
always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        indexa_valid <= 2'b0;
    end else begin
        indexa_valid <= dcoa_index_valid;
    end
end
always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        indexb_valid <= 2'b0;
    end else begin
        indexb_valid <= dcob_index_valid;
    end
end

always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        bufa_index <= 2'h0;
    end else begin
        case(indexa_valid)
        2'b00: bufa_index <= 2'h0;
        2'b01: bufa_index <= 2'h1;
        2'b11: bufa_index <= 2'h2;
        2'b10: bufa_index <= 2'h3;
        default: bufa_index <= 2'h0;
        endcase
    end
end
always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        bufb_index <= 2'h0;
    end else begin
        case(indexb_valid)
        2'b00: bufb_index <= 2'h0;
        2'b01: bufb_index <= 2'h1;
        2'b11: bufb_index <= 2'h2;
        2'b10: bufb_index <= 2'h3;
        default: bufb_index <= 2'h0;
        endcase
    end
end

assign m_axis_da_tdata = {{3{~cdca_buf[13]}}, cdca_buf[12:0]};
assign m_axis_db_tdata = {{3{~cdcb_buf[13]}}, cdcb_buf[12:0]};

assign da_over = cdca_buf[14];
assign db_over = cdcb_buf[14];

// cdc area
blk_mem_gen_cdc blk_mem_gen_cdc_a (
  .clka(ad9258_dcoa),    // input wire clka
  .wea(rstn),      // input wire [0 : 0] wea
  .addra(dcoa_buf_index),  // input wire [1 : 0] addra
  .dina({1'b0, ad9258_ora, ad9258_da}),    // input wire [15 : 0] dina

  .clkb(clk),    // input wire clkb
  .addrb(bufa_index),  // input wire [1 : 0] addrb
  .doutb(cdca_buf)  // output wire [15 : 0] doutb
);

blk_mem_gen_cdc blk_mem_gen_cdc_b (
  .clka(ad9258_dcob),    // input wire clka
  .wea(rstn),      // input wire [0 : 0] wea
  .addra(dcob_buf_index),  // input wire [1 : 0] addra
  .dina({1'b0, ad9258_orb, ad9258_db}),    // input wire [15 : 0] dina

  .clkb(clk),    // input wire clkb
  .addrb(bufb_index),  // input wire [1 : 0] addrb
  .doutb(cdcb_buf)  // output wire [15 : 0] doutb
);

endmodule
