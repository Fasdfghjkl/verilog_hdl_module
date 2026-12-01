module ad9258 #(
    parameter integer CDC_BUF_DEPTH = 4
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

assign m_axis_da_tvalid = rstn;
assign m_axis_db_tvalid = rstn;

// cdc logic
reg [$clog2(CDC_BUF_DEPTH)-1:0] bufa_index;
reg [$clog2(CDC_BUF_DEPTH)-1:0] bufb_index;
reg signed [15:0] dcoa_buf[0:CDC_BUF_DEPTH-1];
reg signed [15:0] dcob_buf[0:CDC_BUF_DEPTH-1];
reg signed [15:0] da_buf;
reg signed [15:0] db_buf;
integer i;
// overflow logic
reg [1:0] da_over_reg;
reg [1:0] db_over_reg;

// dco area
always @(posedge ad9258_dcoa or negedge rstn) begin
    if(rstn == 1'b0) begin
        bufa_index <= 2'b0;
        for(i = 0; i < CDC_BUF_DEPTH; i = i + 1) begin
            dcoa_buf[i] <= 16'sb0;
        end
    end else begin
        dcoa_buf[bufa_index] <= {{3{~ad9258_da[13]}}, ad9258_da[12:0]};
        bufa_index <= bufa_index + 1'b1;
    end
end
always @(posedge ad9258_dcob or negedge rstn) begin
    if(rstn == 1'b0) begin
        bufb_index <= 2'b0;
        for(i = 0; i < CDC_BUF_DEPTH; i = i + 1) begin
            dcob_buf[i] <= 16'sb0;
        end
    end else begin
        dcob_buf[bufb_index] <= {{3{~ad9258_db[13]}}, ad9258_db[12:0]};
        bufb_index <= bufb_index + 1'b1;
    end
end

// clk area
always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        da_buf <= 16'sb0;
        db_buf <= 16'sb0;
    end else begin
        da_buf <= dcoa_buf[bufa_index-1];
        db_buf <= dcob_buf[bufb_index-1];
    end
end

assign m_axis_da_tdata = da_buf;
assign m_axis_db_tdata = db_buf;

// overflow logic
always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        da_over_reg <= 2'b0;
        db_over_reg <= 2'b0;
    end else begin
        da_over_reg <= {da_over_reg, ad9258_ora};
        db_over_reg <= {db_over_reg, ad9258_orb};
    end
end

assign da_over = da_over_reg[1:1];
assign db_over = db_over_reg[1:1];

endmodule
