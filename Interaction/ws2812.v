module ws2812 (
    input           clk,
    input           rstn,

    input           send_flag,
    input   [23:0]  rgb_data,

    output          sdata
);

localparam LED_RST_CNT     = 'd30000;
localparam DATA_PERIOD_CNT = 'd125;
localparam DATA_HT_CNT     = 'd65;
localparam DATA_LT_CNT     = 'd3;

// state matchine
localparam
RS_INIT = 2'b00,
RS_SEND = 2'b01,
RS_WAIT = 2'b10,
RS_RESET = 2'b11;
reg     [1:0]   rgb_send_state;
localparam
DS_INIT = 2'b00,
DS_HIGH = 2'b01,
DS_LOW = 2'b10;
reg     [1:0]   sdata_send_state;

// global value
reg 	[23:0]  reg_rgb_data;
reg     [4:0]   rgb_data_position;
reg     [14:0]  led_delay_cnt;
reg             sdata_reg;
assign sdata = sdata_reg;

always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        rgb_send_state <= RS_INIT;
        reg_rgb_data <= 24'h0;
    end
    else begin
        case(rgb_send_state)
            RS_INIT: begin
                if(send_flag == 1'b1) begin
                    reg_rgb_data <= rgb_data;
                    rgb_send_state <= RS_SEND;
                end
            end
            RS_SEND: begin
                if((led_delay_cnt == DATA_PERIOD_CNT - 'd1) && (rgb_data_position == 1'b0)) begin
                    rgb_send_state <= RS_WAIT;
                end
            end
            RS_WAIT: begin
                // reg_rgb_data <= rgb_data;
                rgb_send_state <= RS_RESET;
            end
            RS_RESET: begin
                if(led_delay_cnt == LED_RST_CNT - 'd1) begin
                    rgb_send_state <= RS_INIT;
                end
            end
            default: begin
                rgb_send_state <= RS_INIT;
                reg_rgb_data <= 24'h0;
            end
        endcase
    end
end

always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        led_delay_cnt <= 14'b0;
    end
    else begin
        case(rgb_send_state)
            RS_INIT: begin
                led_delay_cnt <= 14'b0;
            end
            RS_SEND: begin
                if(led_delay_cnt == DATA_PERIOD_CNT - 'd1) begin
                    led_delay_cnt <= 14'd0;
                end
                else begin
                    led_delay_cnt <= led_delay_cnt + 14'd1;
                end
            end
            RS_WAIT: begin
                led_delay_cnt <= 14'b0;
            end
            RS_RESET: begin
                led_delay_cnt <= led_delay_cnt + 14'd1;
            end
            default: begin
                led_delay_cnt <= 14'b0;
            end
        endcase
    end
end

always @(posedge clk or negedge rstn) begin
    if(rstn == 1'b0) begin
        sdata_send_state <= DS_INIT;
        rgb_data_position <= 5'd23;
        sdata_reg <= 1'b0;
    end
    else begin
        case(sdata_send_state)
            DS_INIT: begin
                if((rgb_send_state == RS_SEND) && (led_delay_cnt != DATA_PERIOD_CNT - 'd1)) begin
                    sdata_send_state <= DS_HIGH;
                    sdata_reg <= 1'b1;
                end
            end
            DS_HIGH: begin
                if((reg_rgb_data[rgb_data_position] == 1'b0) && (led_delay_cnt == DATA_LT_CNT - 'd1)) begin
                    sdata_send_state <= DS_LOW;
                    sdata_reg <= 1'b0;
                end
                else if(led_delay_cnt == DATA_HT_CNT - 'd1) begin
                    sdata_send_state <= DS_LOW;
                    sdata_reg <= 1'b0;
                end
            end
            DS_LOW: begin
                if(led_delay_cnt == DATA_PERIOD_CNT - 'd1) begin
                    if(rgb_data_position == 1'b0) begin
                        sdata_send_state <= DS_INIT;
                        sdata_reg <= 1'b0;
                        rgb_data_position <= 5'd23;
                    end
                    else begin
                        sdata_send_state <= DS_HIGH;
                        rgb_data_position <= rgb_data_position - 5'd1;
                        sdata_reg <= 1'b1;
                    end
                end
            end
            default: begin
                sdata_send_state <= DS_INIT;
                sdata_reg <= 1'b0;
                rgb_data_position <= 5'd23;
            end
        endcase
    end
end

endmodule
