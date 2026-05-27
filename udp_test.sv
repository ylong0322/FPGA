
`timescale 1ns / 1ps

module udp_test 
(
    input  logic                                        clk                 ,
    input  logic                                        rst_n               ,

    input  logic [1:0]                                  udp_test_en         , // 00:禁止，01:每秒发送一次，02:触发一次发送一次
    input  logic                                        udp_test_trigger    , // 

    input  logic [47:0]                                 ipv4_destin_mac     ,
    input  logic [47:0]                                 ipv4_source_mac     ,
    input  logic [31:0]                                 ipv4_destin_ip      ,
    input  logic [31:0]                                 ipv4_source_ip      ,
    input  logic [15:0]                                 ipv4_destin_port    ,
    input  logic [15:0]                                 ipv4_source_port    ,

    input  logic                                        tx_axis_tready      ,
    output logic [31:0]                                 tx_axis_tdata       ,
    output logic [03:0]                                 tx_axis_tkeep       ,
    output logic                                        tx_axis_tlast       ,
    output logic                                        tx_axis_tvalid                  
);

localparam PACKET_CNT      = 6'd36;                     // 总包长 36 字节（9拍32bit）
localparam CLK_FREQ        = 32'd125_000_000;           // 125MHz 时钟，可根据实际修改
localparam ONE_SEC_CNT     = CLK_FREQ - 1'b1;           // 1秒计数器最大值
localparam PAYLOAD_LEN     = 32'd4;                     // UDP数据长度：4字节（可修改）
localparam UDP_TOTAL_LEN   = 16'd8 + PAYLOAD_LEN[15:0]; // UDP总长度=头8+数据
localparam IP_TOTAL_LEN    = 16'd20 + UDP_TOTAL_LEN;    // IP总长度=头20+UDP

logic   [31:0]                                          sec_cnt;            // 秒计数器
logic                                                   sec_pulse;          // 1秒脉冲 
logic   [1:0]                                           trigger_sync_ff;
logic                                                   trigger_pulse;      // 触发脉冲
logic                                                   tx_en;              // 发送使能
logic   [5:0]                                           pkt_cnt;            // 包发计数器
logic                                                   tx_busy;            // 发送忙

// 秒计数器
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        sec_cnt   <= 'b0;
        sec_pulse <= 'b0;
    end else begin
        sec_cnt   <= (sec_cnt == ONE_SEC_CNT) ? 0    : (sec_cnt + 1'b1);
        sec_pulse <= (sec_cnt == ONE_SEC_CNT) ? 1'b1 : 1'b0;
    end
end

// 触发信号同步
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        trigger_sync_ff <= 0;
    end else begin
        trigger_sync_ff <= {trigger_sync_ff[0], udp_test_trigger};
    end
end

assign trigger_pulse = (trigger_sync_ff == 2'b01) ? 1'b1 : 1'b0;

// 发送启动控制
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        tx_en <= 1'b0;
    end else begin
        case (udp_test_en) 
            2'b01  : tx_en <= sec_pulse;
            2'b10  : tx_en <= trigger_pulse;
            default: tx_en <= 1'b0;
        endcase
    end
end

// AXI发送时序控制
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        pkt_cnt <= '0;
        tx_busy <= 1'b0;
    end else if(tx_en && !tx_busy) begin
        tx_busy <= 1'b1;
        pkt_cnt <= '0;
    end else if(tx_busy && tx_axis_tready) begin
        if(pkt_cnt == PACKET_CNT - 1'b1) begin
            tx_busy <= 1'b0;
            pkt_cnt <= '0;
        end else begin
            pkt_cnt <= pkt_cnt + 1'b1;
        end
    end
end

// 组包：以太网 + IP + UDP + 数据
always @(posedge clk) begin  
    tx_axis_tkeep  = 4'b1111;
    tx_axis_tvalid = (tx_busy & tx_axis_tready                                   ) ? 1'b1 : 1'b0; 
    tx_axis_tlast  = (tx_busy && tx_axis_tready && (pkt_cnt == PACKET_CNT - 1'b1)) ? 1'b1 : 1'b0; 
end

always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        tx_axis_tdata = '0;  
    end else if(tx_busy && tx_axis_tready) begin
        case(pkt_cnt)
            // 以太网头 14字节
            6'd0    : tx_axis_tdata = {ipv4_destin_mac[47:16]};                            // 目的MAC[47:16]
            6'd1    : tx_axis_tdata = {ipv4_destin_mac[15:0], ipv4_source_mac[47:32]};     // 目的MAC[15:0]+源MAC[47:32]
            6'd2    : tx_axis_tdata = {ipv4_source_mac[31:0]};                             // 源MAC[31:0]
            6'd3    : tx_axis_tdata = {16'h0800, 16'd0};                                   // 类型0800(IP)
            
            // IP头 20字节
            6'd4    : tx_axis_tdata = {8'h45, 8'h00, IP_TOTAL_LEN};                        // 版本+总长度
            6'd5    : tx_axis_tdata = {32'h00004000};                                      // ID+标志
            6'd6    : tx_axis_tdata = {8'h40, 8'h11, 16'h0000};                            // TTL+UDP协议+校验
            6'd7    : tx_axis_tdata = {ipv4_source_ip};                                    // 源IP
            6'd8    : tx_axis_tdata = {ipv4_destin_ip};                                    // 目的IP
            
            // UDP头 8字节
            6'd9    : tx_axis_tdata = {ipv4_source_port, ipv4_destin_port};                // 源端口+目的端口
            6'd10   : tx_axis_tdata = {UDP_TOTAL_LEN, 16'h0000};                           // UDP长度+校验
 
            6'd11   : tx_axis_tdata = {32'h12345678};  
            default : tx_axis_tdata = {32'h12345678};  
        endcase
    end else begin 
        tx_axis_tdata = '0;   
    end
end

endmodule