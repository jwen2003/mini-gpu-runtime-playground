`timescale 1ns/1ps

module host_overlap_master #(
    parameter int unsigned FIFO_DEPTH = 4
) (
    input logic clk, rst_n,
    input logic submit_valid,
    output logic submit_ready,
    input logic [31:0] a_base, b_base, c_base,
    output logic busy, done, error,
    output logic [31:0] mem_araddr,
    output logic [7:0] mem_arlen,
    output logic [2:0] mem_arsize,
    output logic [1:0] mem_arburst,
    output logic mem_arvalid,
    input logic mem_arready,
    input logic [31:0] mem_rdata,
    input logic [1:0] mem_rresp,
    input logic mem_rlast, mem_rvalid,
    output logic mem_rready,
    output logic [31:0] mem_awaddr,
    output logic [7:0] mem_awlen,
    output logic [2:0] mem_awsize,
    output logic [1:0] mem_awburst,
    output logic mem_awvalid,
    input logic mem_awready,
    output logic [31:0] mem_wdata,
    output logic [3:0] mem_wstrb,
    output logic mem_wlast, mem_wvalid,
    input logic mem_wready,
    input logic [1:0] mem_bresp,
    input logic mem_bvalid,
    output logic mem_bready,
    output logic [31:0] lite_awaddr,
    output logic [31:0] lite_wdata,
    output logic [31:0] lite_araddr,
    input logic [31:0] lite_rdata,
    output logic [31:0] in_awaddr,
    output logic [31:0] in_wdata,
    output logic [31:0] c_araddr,
    input logic [31:0] c_rdata,
    output logic [3:0] lite_wstrb,
    output logic [3:0] in_wstrb,
    input logic [1:0] lite_bresp,
    input logic [1:0] lite_rresp,
    output logic [1:0] in_awburst,
    input logic [1:0] in_bresp,
    output logic [1:0] c_arburst,
    input logic [1:0] c_rresp,
    output logic [2:0] in_awsize,
    output logic [2:0] c_arsize,
    output logic [7:0] in_awlen,
    output logic [7:0] c_arlen,
    output logic lite_awvalid,
    input logic lite_awready,
    output logic lite_wvalid,
    input logic lite_wready,
    input logic lite_bvalid,
    output logic lite_bready,
    output logic lite_arvalid,
    input logic lite_arready,
    input logic lite_rvalid,
    output logic lite_rready,
    output logic in_awvalid,
    input logic in_awready,
    output logic in_wlast,
    output logic in_wvalid,
    input logic in_wready,
    input logic in_bvalid,
    output logic in_bready,
    output logic c_arvalid,
    input logic c_arready,
    input logic c_rlast,
    input logic c_rvalid,
    output logic c_rready
);
    // Idealized host with concurrent bus workers and no CPU reaction delay.
    logic [31:0] fifo [0:FIFO_DEPTH-1];
    int produced=0, consumed=0;
    wire [31:0] used=32'(produced-consumed);
    bit [1:0] loaded=0, requested=0, received=0;
    bit started_first=0;
    bit taking_c=0;
    logic [31:0] base_a, base_b, base_c;

    assign submit_ready=rst_n && !busy;
    assign error=0;
    assign mem_arsize=2;
    assign mem_arburst=1;
    assign mem_awsize=2;
    assign mem_awburst=1;
    assign in_awsize=2;
    assign in_awburst=1;
    assign mem_wstrb=4'hf;
    assign in_wstrb=4'hf;
    assign lite_wstrb=4'h1;
    assign lite_araddr=8;
    assign c_arsize=2;
    assign c_arburst=1;
    assign c_rready=rst_n && taking_c && used<FIFO_DEPTH;

    always @(posedge clk) if (rst_n) begin
        if (c_rvalid && c_rready) begin
            fifo[produced%FIFO_DEPTH]<=c_rdata;
            produced<=produced+1;
        end
        if (mem_wvalid && mem_wready) consumed<=consumed+1;
    end

    function automatic int burst_count(input logic [31:0] address, input int remaining);
        int count;
        count=(4096-int'(address % 4096))/4;
        if (count>16) count=16;
        return remaining<count ? remaining : count;
    endfunction

    task automatic load_matrix(input logic [31:0] source,target);
        logic [31:0] staging[0:15];
        int count;
        for (int offset=0; offset<16; offset+=count) begin
            count=burst_count(source+4*offset,16-offset);
            mem_araddr=source+4*offset;
            mem_arlen=8'(count-1);
            mem_arvalid=1;
            do @(posedge clk); while (!mem_arready);
            @(negedge clk);
            mem_arvalid=0;
            mem_rready=1;
            for (int i=0; i<count; i++) begin
                do @(posedge clk); while (!mem_rvalid);
                if (mem_rresp!=0 || mem_rlast!=(i==count-1)) $fatal(1,"host input R");
                staging[i]=mem_rdata;
            end
            @(negedge clk);
            mem_rready=0;
            in_awaddr=target+4*offset;
            in_awlen=8'(count-1);
            in_awvalid=1;
            do @(posedge clk); while (!in_awready);
            @(negedge clk);
            in_awvalid=0;
            for (int i=0; i<count; i++) begin
                in_wvalid=1;
                in_wdata=staging[i];
                in_wlast=i==count-1;
                do @(posedge clk); while (!in_wready);
                @(negedge clk);
            end
            in_wvalid=0;
            in_bready=1;
            do @(posedge clk); while (!in_bvalid);
            if (in_bresp!=0) $fatal(1,"host input B");
            @(negedge clk);
            in_bready=0;
        end
    endtask

    task automatic lite_write(input logic [31:0] address,data);
        lite_awaddr=address;
        lite_wdata=data;
        lite_awvalid=1;
        lite_wvalid=1;
        do begin
            bit aw, w;
            @(posedge clk);
            aw=lite_awready;
            w=lite_wready;
            @(negedge clk);
            if (aw) lite_awvalid=0;
            if (w) lite_wvalid=0;
        end while (lite_awvalid || lite_wvalid);
        lite_bready=1;
        do @(posedge clk); while (!lite_bvalid);
        if (lite_bresp!=0) $fatal(1,"host control B");
        @(negedge clk);
        lite_bready=0;
    endtask

    task automatic poll_device;
        bit observed;
        do begin
            lite_arvalid=1;
            do @(posedge clk); while (!lite_arready);
            @(negedge clk);
            lite_arvalid=0;
            lite_rready=1;
            do @(posedge clk); while (!lite_rvalid);
            if (lite_rresp!=0) $fatal(1,"host control R");
            observed=(lite_rdata & 32'h2)!=0;
            @(negedge clk);
            lite_rready=0;
        end while (!observed);
    endtask

    task automatic read_results;
        for (int bank=0; bank<2; bank++) begin
            wait(requested[bank]);
            for (int offset=0; offset<64; offset+=16) begin
                c_araddr=32'h3000+4*offset;
                c_arlen=15;
                c_arvalid=1;
                do @(posedge clk); while (!c_arready);
                @(negedge clk);
                c_arvalid=0;
                taking_c=1;
                for (int i=0; i<16; i++) begin
                    do @(posedge clk); while (!(c_rvalid && c_rready));
                    if (c_rresp!=0 || c_rlast!=(i==15)) $fatal(1,"host C R");
                end
                @(negedge clk);
                taking_c=0;
            end
            received[bank]=1;
        end
    endtask

    task automatic write_results;
        int count;
        for (int offset=0; offset<128; offset+=count) begin
            count=burst_count(base_c+4*offset,64-offset%64);
            do @(negedge clk); while (produced==consumed);
            mem_awaddr=base_c+4*offset;
            mem_awlen=8'(count-1);
            mem_awvalid=1;
            do @(posedge clk); while (!mem_awready);
            @(negedge clk);
            mem_awvalid=0;
            for (int i=0; i<count; i++) begin
                while (produced==consumed) @(negedge clk);
                mem_wdata=fifo[consumed%FIFO_DEPTH];
                mem_wlast=i==count-1;
                mem_wvalid=1;
                do @(posedge clk); while (!mem_wready);
                @(negedge clk);
                mem_wvalid=0;
            end
            mem_bready=1;
            do @(posedge clk); while (!mem_bvalid);
            if (mem_bresp!=0) $fatal(1,"host memory B");
            @(negedge clk);
            mem_bready=0;
        end
    endtask

    initial begin
        do @(posedge clk); while (!(submit_valid && submit_ready));
        base_a=a_base;
        base_b=b_base;
        base_c=c_base;
        @(negedge clk);
        busy=1;
        fork
            begin
                for (int bank=0; bank<2; bank++) begin
                    if (bank==1) wait(started_first);
                    load_matrix(base_a+64*bank,32'h4000+32'h4000*bank);
                    load_matrix(base_b+64*bank,32'h5000+32'h4000*bank);
                    loaded[bank]=1;
                end
            end
            begin
                for (int bank=0; bank<2; bank++) begin
                    wait(loaded[bank]);
                    lite_write(4,32'(1<<bank));
                    if (bank==0) started_first=1;
                    poll_device();
                    requested[bank]=1;
                    wait(received[bank]);
                    lite_write(12,1);
                end
            end
            begin read_results(); end
            begin write_results(); end
        join
        @(negedge clk);
        done=1;
        busy=0;
    end
endmodule
