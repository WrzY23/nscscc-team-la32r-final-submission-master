`include "../defs.svh"

module BRUQ (
    input                   clk,
    input                   rst,
    input                   flush_bruq,
    input                   stall_in,
    output                  full_bruq,

    input                   ready_pc        [2 : 0],
    input       [ 5 : 0]    Pj              [2 : 0],
    input                   valid_Pj        [2 : 0],
    input       [ 5 : 0]    Pd_old          [2 : 0],
    input                   valid_Pd_old    [2 : 0],
    input       [ 2 : 0]    Type            [2 : 0],
    input       [ 3 : 0]    Conf            [2 : 0],
    // JIRL
    input       [31 : 0]    target_predict  [2 : 0],
    input       [31 : 0]    imm             [2 : 0],

    output  reg             ready_awake,
    output  reg [ 5 : 0]    Pj_awake,
    output  reg [ 5 : 0]    Pd_old_awake,
    output  reg [ 3 : 0]    Conf_awake,
    output  reg [`X : 0]    tag_rob_awake,
    // JIRL
    output  reg [31 : 0]    target_predict_awake,
    output  reg [31 : 0]    imm_awake,

    // from ROB
    input       [`X : 0]    tag_rob         [2 : 0],

    // from CDB
    input                   ready_cdb       [4 : 0],
    input                   RegWr_cdb       [4 : 0],
    input       [ 5 : 0]    Pd_cdb          [4 : 0]
);

    typedef struct packed {
        reg     [ 5 : 0]    Pj;
        reg     [ 5 : 0]    Pd_old;
        reg     [ 3 : 0]    Conf;
        reg     [`X : 0]    tag_rob;
        reg     [31 : 0]    target_predict;
        reg     [31 : 0]    imm;
        reg     [ 2 : 0]    age;
    } bruq_entry;

    bruq_entry          bruq_list       [7 : 0];

    reg     [7 : 0]     ready_list;
    reg     [7 : 0]     ready_Pj_list;
    reg     [7 : 0]     ready_Pd_old_list;

    integer             empty_entry     [2 : 0];
    integer             awake_entry;

    // TODO: 1
    // 为待写入的微指令分配 age 和 index
    // 计算 youngest_age 递增个数

    reg         [2 : 0]     youngest_age;
    wire        [2 : 0]     write_in_age    [2 : 0];
    reg         [1 : 0]     write_in_index  [2 : 0];
    reg         [2 : 0]     write_in_num;
    wire        [2 : 0]     write_in_token;

    generate
        for (genvar i = 0; i < 3; i = i + 1) begin
            assign  write_in_age[i]     =   youngest_age + i;
            assign  write_in_token[i]   =   ((Type[i] == `BRU_TYPE || Type[i] == `JIRL_TYPE) && ready_pc[i])? 1 : 0;
        end
    endgenerate

    always @(*) begin
        case (write_in_token)
            3'b000:     {write_in_index[2], write_in_index[1], write_in_index[0], write_in_num} =   {2'd3, 2'd3, 2'd3, 3'd0};
            3'b001:     {write_in_index[2], write_in_index[1], write_in_index[0], write_in_num} =   {2'd3, 2'd3, 2'd0, 3'd1};
            3'b010:     {write_in_index[2], write_in_index[1], write_in_index[0], write_in_num} =   {2'd3, 2'd0, 2'd3, 3'd1};
            3'b011:     {write_in_index[2], write_in_index[1], write_in_index[0], write_in_num} =   {2'd3, 2'd1, 2'd0, 3'd2};
            3'b100:     {write_in_index[2], write_in_index[1], write_in_index[0], write_in_num} =   {2'd0, 2'd3, 2'd3, 3'd1};
            3'b101:     {write_in_index[2], write_in_index[1], write_in_index[0], write_in_num} =   {2'd1, 2'd3, 2'd0, 3'd2};
            3'b110:     {write_in_index[2], write_in_index[1], write_in_index[0], write_in_num} =   {2'd1, 2'd0, 2'd3, 3'd2};
            3'b111:     {write_in_index[2], write_in_index[1], write_in_index[0], write_in_num} =   {2'd2, 2'd1, 2'd0, 3'd3};
        endcase
    end

    // end TODO: 1

    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            ready_list                                      <=  '0;
            ready_Pj_list                                   <=  '0;
            ready_Pd_old_list                               <=  '0;
            for (integer i = 0; i < 8; i = i + 1) begin
                bruq_list[i]                                <=  '0;
            end
            ready_awake             <=  '0;
            Pj_awake                <=  '0;
            Pd_old_awake            <=  '0;
            Conf_awake              <=  '0;
            tag_rob_awake           <=  '0;
            target_predict_awake    <=  '0;
            imm_awake               <=  '0;
            youngest_age                                    <=  '0;
        end
        else begin
            if (flush_bruq) begin
                ready_list                                  <=  '0;
                ready_Pj_list                               <=  '0;
                ready_Pd_old_list                           <=  '0;
                for (integer i = 0; i < 8; i = i + 1) begin
                    bruq_list[i]                            <=  '0;
                end
                ready_awake             <=  '0;
                Pj_awake                <=  '0;
                Pd_old_awake            <=  '0;
                Conf_awake              <=  '0;
                tag_rob_awake           <=  '0;
                target_predict_awake    <=  '0;
                imm_awake               <=  '0;
                youngest_age                                <=  '0;
            end
            else begin
                
                // TODO: 2
                // 在 empty_entry[2:0] 处写入微指令
                // 写入对应分配的 age
                // youngest_age 递增

                // write in 3 uop's
                if (!full_bruq && !stall_in) begin
                    for (integer i = 0; i < 3; i = i + 1) begin
                        if (Type[i] == `BRU_TYPE && ready_pc[i]) begin
                            ready_list[empty_entry[i]]          <=  1;
                            ready_Pj_list[empty_entry[i]]       <=  (Pj[i] == Pd_cdb[0] && ready_cdb[0] && RegWr_cdb[0]) ||
                                                                    (Pj[i] == Pd_cdb[1] && ready_cdb[1] && RegWr_cdb[1]) ||
                                                                    (Pj[i] == Pd_cdb[2] && ready_cdb[2] && RegWr_cdb[2]) ||
                                                                    (Pj[i] == Pd_cdb[3] && ready_cdb[3] && RegWr_cdb[3]) ||
                                                                    (Pj[i] == Pd_cdb[4] && ready_cdb[4] && RegWr_cdb[4])? 1 : valid_Pj[i];
                            ready_Pd_old_list[empty_entry[i]]   <=  (Pd_old[i] == Pd_cdb[0] && ready_cdb[0] && RegWr_cdb[0]) ||
                                                                    (Pd_old[i] == Pd_cdb[1] && ready_cdb[1] && RegWr_cdb[1]) ||
                                                                    (Pd_old[i] == Pd_cdb[2] && ready_cdb[2] && RegWr_cdb[2]) ||
                                                                    (Pd_old[i] == Pd_cdb[3] && ready_cdb[3] && RegWr_cdb[3]) ||
                                                                    (Pd_old[i] == Pd_cdb[4] && ready_cdb[4] && RegWr_cdb[4])? 1 : valid_Pd_old[i];
                            bruq_list[empty_entry[i]]           <=  {Pj[i], Pd_old[i], Conf[i], tag_rob[i], 32'd0, 32'd0,
                                                                        write_in_age[write_in_index[i]]};
                        end
                        if (Type[i] == `JIRL_TYPE && ready_pc[i]) begin
                            ready_list[empty_entry[i]]          <=  1;
                            ready_Pj_list[empty_entry[i]]       <=  (Pj[i] == Pd_cdb[0] && ready_cdb[0] && RegWr_cdb[0]) ||
                                                                    (Pj[i] == Pd_cdb[1] && ready_cdb[1] && RegWr_cdb[1]) ||
                                                                    (Pj[i] == Pd_cdb[2] && ready_cdb[2] && RegWr_cdb[2]) ||
                                                                    (Pj[i] == Pd_cdb[3] && ready_cdb[3] && RegWr_cdb[3]) ||
                                                                    (Pj[i] == Pd_cdb[4] && ready_cdb[4] && RegWr_cdb[4])? 1 : valid_Pj[i];
                            ready_Pd_old_list[empty_entry[i]]   <=  1;
                            bruq_list[empty_entry[i]]           <=  {Pj[i], 6'b0, Conf[i], tag_rob[i], target_predict[i], imm[i],
                                                                        write_in_age[write_in_index[i]]};
                        end
                    end
                    youngest_age    <=  youngest_age + write_in_num;
                end

                // end TODO: 2

                // awake 1 uop
                if (awake_entry != 8) begin
                    ready_awake             <=  ready_list[awake_entry];
                    Pj_awake                <=  bruq_list[awake_entry].Pj;
                    Pd_old_awake            <=  bruq_list[awake_entry].Pd_old;
                    Conf_awake              <=  bruq_list[awake_entry].Conf;
                    tag_rob_awake           <=  bruq_list[awake_entry].tag_rob;
                    target_predict_awake    <=  bruq_list[awake_entry].target_predict;
                    imm_awake               <=  bruq_list[awake_entry].imm;
                    ready_list[awake_entry]                         <=  '0;
                    ready_Pj_list[awake_entry]                      <=  '0;
                    ready_Pd_old_list[awake_entry]                  <=  '0;
                    bruq_list[awake_entry]                          <=  '0;
                end
                else begin
                    ready_awake             <=  '0;
                    Pj_awake                <=  '0;
                    Pd_old_awake            <=  '0;
                    Conf_awake              <=  '0;
                    tag_rob_awake           <=  '0;
                    target_predict_awake    <=  '0;
                    imm_awake               <=  '0;
                end

                // CDB
                for (integer i = 0; i < 5; i = i + 1) begin
                    if (ready_cdb[i] && RegWr_cdb[i]) begin
                        for (integer j = 0; j < 8; j = j + 1) begin
                            if (bruq_list[j].Pj == Pd_cdb[i] && ready_list[j] == 1) begin
                                ready_Pj_list[j]        <=  1;
                            end
                            if (bruq_list[j].Pd_old == Pd_cdb[i] && ready_list[j] == 1) begin
                                ready_Pd_old_list[j]    <=  1;
                            end
                        end
                    end
                end
            end
        end
    end

    // TODO: 3
    // 基于局部年龄的选择机制
    // 选择距离 youngest_age 最远的

    // generate 1 oldest-first awake_entry
    reg     [3: 0]  age_shifted [7 : 0];
    integer         compare_1   [3 : 0];
    integer         compare_2   [1 : 0];
    integer         compare_3;
    always @(*) begin
        for (integer i = 0; i < 8; i = i + 1) begin
            age_shifted[i]  =   (ready_list[i] & ready_Pj_list[i] & ready_Pd_old_list[i])? (youngest_age - bruq_list[i].age) & 4'b0111 : 4'b1000;
        end
        for (integer i = 0; i < 4; i = i + 1) begin
            compare_1[i]    =   (age_shifted[2*i] < age_shifted[2*i+1])? 2*i : 2*i+1;
        end
        for (integer i = 0; i < 2; i = i + 1) begin
            compare_2[i]    =   (age_shifted[compare_1[2*i]] < age_shifted[compare_1[2*i+1]])? compare_1[2*i] : compare_1[2*i+1];
        end
        compare_3       =   (age_shifted[compare_2[0]] < age_shifted[compare_2[1]])? compare_2[0] : compare_2[1];
        awake_entry     =   (age_shifted[compare_3] == 4'b1000)? 8 : compare_3;
    end

    // end TODO: 3

    // generate 3 empty_entry's
    wire    [7 : 0]    ready_list_wire [ 2 : 0];
    assign  ready_list_wire[0]  =   ready_list;
    assign  ready_list_wire[1]  =   ready_list_wire[0] | (8'd1 << empty_entry[0]);
    assign  ready_list_wire[2]  =   ready_list_wire[1] | (8'd1 << empty_entry[1]);
    assign  full_bruq           =   (empty_entry[0] == 8 || empty_entry[1] == 8 || empty_entry[2] == 8)? 1 : 0;

    generate
        for (genvar i = 0; i < 3; i = i + 1) begin
            always @(*) begin
                casez (ready_list_wire[i])
                    8'b????_???0:   empty_entry[i]  =   0;
                    8'b????_??01:   empty_entry[i]  =   1;
                    8'b????_?011:   empty_entry[i]  =   2;
                    8'b????_0111:   empty_entry[i]  =   3;

                    8'b???0_1111:   empty_entry[i]  =   4;
                    8'b??01_1111:   empty_entry[i]  =   5;
                    8'b?011_1111:   empty_entry[i]  =   6;
                    8'b0111_1111:   empty_entry[i]  =   7;

                    default:        empty_entry[i]  =   8;
                endcase
            end
        end
    endgenerate

endmodule