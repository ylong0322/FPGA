c:\Users\work\Desktop\axi_stream_arbiter.v
module axi_stream_arbiter # (
    parameter DATA_WIDTH = 32,
    parameter USER_WIDTH = 1
)(
    input  wire                   clk,
    input  wire                   rst_n,
    
    input  wire [2:0]             ch_enable,
    
    input  wire [DATA_WIDTH-1:0]  s0_axis_tdata,
    input  wire                   s0_axis_tvalid,
    output wire                   s0_axis_tready,
    input  wire                   s0_axis_tlast,
    input  wire [USER_WIDTH-1:0]  s0_axis_tuser,
    
    input  wire [DATA_WIDTH-1:0]  s1_axis_tdata,
    input  wire                   s1_axis_tvalid,
    output wire                   s1_axis_tready,
    input  wire                   s1_axis_tlast,
    input  wire [USER_WIDTH-1:0]  s1_axis_tuser,
    
    input  wire [DATA_WIDTH-1:0]  s2_axis_tdata,
    input  wire                   s2_axis_tvalid,
    output wire                   s2_axis_tready,
    input  wire                   s2_axis_tlast,
    input  wire [USER_WIDTH-1:0]  s2_axis_tuser,
    
    output wire [DATA_WIDTH-1:0]  m_axis_tdata,
    output wire                   m_axis_tvalid,
    input  wire                   m_axis_tready,
    output wire                   m_axis_tlast,
    output wire [USER_WIDTH-1:0]  m_axis_tuser,
    
    output wire [2:0]             sel_channel
);
    reg [3:0]   current_channel, next_channel; 

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            current_channel <= 2'b00;
        end else begin
            current_channel <= next_channel;
        end
    end

    always @(*) begin
        case (current_channel) 
            0       : next_channel = ( s0_axis_tvalid & ch_enable[0]                ) ？1 : A;
            A       : next_channel = ( s1_axis_tvalid & ch_enable[1]                ) ？2 : B;
            B       : next_channel = ( s2_axis_tvalid & ch_enable[2]                ) ？3 : 0
            1       : next_channel = ( m_axis_tvalid & m_axis_tlast & m_axis_tready ) ? A : 1;
            2       : next_channel = ( m_axis_tvalid & m_axis_tlast & m_axis_tready ) ? B : 2; 
            3       : next_channel = ( m_axis_tvalid & m_axis_tlast & m_axis_tready ) ? 0 : 3; 
            default : next_channel = 0;
        endcase
    end

    assign m_axis_tdata     = ( current_channel == 1 ) ? s0_axis_tdata   : 
                              ( current_channel == 2 ) ? s1_axis_tdata   : 
                              ( current_channel == 3 ) ? s2_axis_tdata   : s0_axis_tdata;
 
    assign m_axis_tvalid    = ( current_channel == 1 ) ? s0_axis_tvalid  : 
                              ( current_channel == 2 ) ? s1_axis_tvalid  : 
                              ( current_channel == 3 ) ? s2_axis_tvalid  : s0_axis_tvalid;
 
    assign m_axis_tlast     = ( current_channel == 1 ) ? s0_axis_tlast   : 
                              ( current_channel == 2 ) ? s1_axis_tlast   : 
                              ( current_channel == 3 ) ? s2_axis_tlast   : s0_axis_tlast;
 
 
    assign m_axis_tuser     = ( current_channel == 1 ) ? s0_axis_tuser   : 
                              ( current_channel == 2 ) ? s1_axis_tuser   : 
                              ( current_channel == 3 ) ? s2_axis_tuser   : s0_axis_tuser;
  
    assign s0_axis_tready   = ( current_channel == 1 ) ? m_axis_tready   : 0;
    assign s1_axis_tready   = ( current_channel == 2 ) ? m_axis_tready   : 0;
    assign s2_axis_tready   = ( current_channel == 3 ) ? m_axis_tready   : 0;
 
    assign sel_channel      = ( current_channel == 1 ) ? 1 : 
                              ( current_channel == 2 ) ? 2 : 
                              ( current_channel == 3 ) ? 4 : 0;
     
endmodule