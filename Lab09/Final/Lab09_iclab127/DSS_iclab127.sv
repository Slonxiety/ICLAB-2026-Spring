//############################################################################
//++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
//    (C) Copyright System Integration and Silicon Implementation Laboratory
//    All Right Reserved
//		Date		: 2026/5
//		Version		: v1.0
//   	File Name   : DSS.sv
//   	Module Name : DSS
//++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
//############################################################################
module DSS(input clk, INF.DSS_inf inf);
import usertype::*;

parameter D_MAC = 2;

// LUT
logic [5:0] table_3 [0:7] [0:5];

always_comb begin
    table_3 = '{
    '{10, 5 , 0 , 3 , 0 , 12},
    '{20, 2 , 5 , 1 , 0 , 10},
    '{15, 8 , 4 , 6 , 10, 40},
    '{0 , 0 , 15, 5 , 2 , 18},
    '{4 , 3 , 0 , 12, 0 , 25},
    '{12, 3 , 8 , 2 , 4 , 20},
    '{8 , 10, 0 , 10, 0 , 28},
    '{15, 6 , 3 , 2 , 1 , 16}
};
end 

// State
typedef enum logic [2:0] { 
    S_IDLE    = 3'd0,
    S_READ_1  = 3'd1,
    S_C_DATE  = 3'd2,
    S_READ_2  = 3'd3,
    S_CALC    = 3'd4,
    S_WRITE_2 = 3'd5,
    S_WRITE_1 = 3'd6
} STATE;

STATE    state, state_d;
Warn_Msg warn, warn_d;

// Input
logic [2:0] in_counter, in_counter_d;

Data_No    dram_no, dram_no_d;
Action     act_type, act_type_d;
Date       act_date, act_date_d;
Order_Info order, order_d;

// Output
logic    out_valid_d;
logic    complete_d;
Warn_Msg warn_msg_d;

// Staff
Staff_t staff, staff_d;

Staff_t staff_sum;

Staff_t new_staff;
Staff_t delta_staff;
logic   staff_flag, staff_flag_d;

// Stocks
Stock   stocks   [4:0];
Stock   stocks_d [4:0];

logic  [4:0] stocks_carry, stocks_carry_d;
logic  [4:0] stocks_flag, stocks_flag_d;
logic [11:0] stocks_sum [4:0];

logic [11:0] new_stocks [4:0];
logic [10:0] stock_select, stock_select_d;

// Calc
logic [3:0] op_counter, op_counter_d;

logic [4:0] p_level, p_level_d;
logic [5:0] s_level, s_level_d;
logic [6:0] u_level, u_level_d;

logic [5:0] lut_output, lut_output_d;
logic [1:0] shift;

Dram_Data write_back;

// MAC
logic               mac_set_valid;
logic        [23:0] mac_set;
logic signed  [7:0] mac_a_d;
logic signed [15:0] mac_b_d;

logic signed [24:0] mac_out;

MAC u_MAC(
    .clk       (clk           ),
    .rst_n     (inf.rst_n     ),
    .set_valid (mac_set_valid ),
    .set       (mac_set       ),
    .a_d       (mac_a_d       ),
    .b_d       (mac_b_d       ),
    .mac_out   (mac_out       )
);

// Dram Bus
typedef enum logic [2:0] {  
    BS_IDLE     = 3'd0, 
    BS_AR_VALID = 3'd1,
    BS_R_READY  = 3'd2,
    BS_AW_VALID = 3'd3,
    BS_W_VALID  = 3'd4,
    BS_B_READY  = 3'd5,
    BS_COMPLETE = 3'd6
} BUS_STATE;

BUS_STATE bus_state, bus_state_d;

logic dram_complete;

logic        AR_VALID_d;
logic [16:0] AR_ADDR_d;
logic        R_READY_d;

logic        AW_VALID_d;
logic [16:0] AW_ADDR_d;
logic        W_VALID_d;
logic [63:0] W_DATA_d;
logic        B_READY_d;

Dram_Upper dram_upper, dram_upper_d;
Dram_Lower dram_lower, dram_lower_d;

//
// Dram handshake
//
logic handshake_dram_ar;
logic handshake_dram_r ;
logic handshake_dram_aw;
logic handshake_dram_w ;
logic handshake_dram_b ;

assign handshake_dram_ar = (inf.AR_VALID && inf.AR_READY);
assign handshake_dram_r  = (inf.R_VALID && inf.R_READY);

assign handshake_dram_aw = (inf.AW_VALID && inf.AW_READY);
assign handshake_dram_w  = (inf.W_VALID && inf.W_READY);
assign handshake_dram_b  = (inf.B_VALID && inf.B_READY);

//
// Shared
//

always_comb begin
    shift = 0;
    if (order.Mode == Family_Set) shift = 2;
    if (order.Mode == Party_Pack) shift = 3;
end

//
// Warning
//

logic date_warn;
logic no_staff_warn;
logic stock_warn;
logic calc_complete;

always_comb begin
    calc_complete = 0;
    if (state == S_CALC) begin
        case (act_type)
            Make_and_Sell: if (op_counter == 4 + 2 * D_MAC) calc_complete = 1;
            Restock      : if (op_counter == 8 + 2 * D_MAC) calc_complete = 1;
            Hire_Staff   : if (op_counter == 4 + 2 * D_MAC) calc_complete = 1;
            Pay_Day      : if (op_counter == 5 + 2 * D_MAC) calc_complete = 1;
        endcase
    end

    date_warn     = 0;
    no_staff_warn = 0;
    stock_warn    = 0;
    case (state)
        S_C_DATE: begin
            date_warn = (act_date < {dram_upper.M, dram_upper.D});
        end
        S_CALC: begin
            if (act_type inside {Make_and_Sell, Pay_Day} && dram_lower.Staff == 0) begin
                no_staff_warn = 1;
            end
            else if (act_type == Make_and_Sell && (|stocks_flag) && op_counter == 1) begin
                stock_warn = 1;
            end
        end
    endcase
end

always_comb begin
    warn_d  = warn;
    if (date_warn)     warn_d = Date_Warn;
    if (no_staff_warn) warn_d = No_Staff_Warn;
    if (stock_warn)    warn_d = Stock_Warn;
    if (calc_complete) begin
        case (act_type)
            Restock      : begin
                if (mac_out[24] == 1)   warn_d = Balance_Warn;
                else if (|stocks_flag) warn_d = Restock_Warn;
            end
            Hire_Staff   : begin
                if (mac_out[24] == 1)   warn_d = Balance_Warn;
                else if (staff_flag)    warn_d = Staff_Warn;
            end
            Pay_Day      : begin
                if (mac_out[24] == 1)   warn_d = Balance_Warn;
            end
        endcase
    end
    if (inf.out_valid) warn_d = No_Warn;
end

//
// State
//
always_comb begin
    state_d = state;
    case (state)
        S_IDLE: begin
            case (act_type)
                Make_and_Sell	: if (in_counter == 4) state_d = S_READ_1;
                Restock         : if (in_counter == 7) state_d = S_READ_1;
                Hire_Staff      : if (in_counter == 3) state_d = S_READ_1;
                Pay_Day         : if (in_counter == 2) state_d = S_READ_1;
                Check_Valid_Date: if (in_counter == 2) state_d = S_READ_1;
            endcase
        end
        S_READ_1: begin
            if (dram_complete) state_d = S_C_DATE;
        end
        S_C_DATE: begin
            if (act_type == Check_Valid_Date) state_d = S_WRITE_1;
            else if (date_warn)               state_d = S_IDLE;
            else                              state_d = S_READ_2;
        end
        S_READ_2: begin
            if (dram_complete) state_d = S_CALC;
        end
        S_CALC: begin
            if (no_staff_warn || stock_warn) begin
                state_d = S_WRITE_1;
            end

            if (calc_complete) begin
                if (warn_d == Balance_Warn && act_type != Pay_Day) 
                    state_d = S_WRITE_1;
                else
                    state_d = S_WRITE_2;
            end
        end
        S_WRITE_2: begin
            if (dram_complete) state_d = S_WRITE_1;
        end
        S_WRITE_1: begin
            if (dram_complete) state_d = S_IDLE;
        end
    endcase
end
always_ff @(posedge clk, negedge inf.rst_n) begin
    if (!inf.rst_n) begin
        state <= S_IDLE;
        warn  <= No_Warn;
    end
    else begin
        state <= state_d;
        warn  <= warn_d;
    end
end

//
// Input
//
assign act_type_d = inf.sel_action_valid? inf.D.d_act[0]     : act_type;
assign dram_no_d  = inf.data_no_valid?    inf.D.d_data_no[0] : dram_no;
assign act_date_d = inf.date_valid?       inf.D.d_date[0]    : act_date;

always_comb begin
    order_d = order;
    if (inf.type_valid) order_d.Type = inf.D.d_type[0];
    if (inf.mode_valid) order_d.Mode = inf.D.d_mode[0];

    in_counter_d = in_counter;
    if (|{inf.type_valid, inf.mode_valid, inf.date_valid,
            inf.staff_valid, inf.data_no_valid, inf.restock_valid}) begin
        in_counter_d = in_counter + 1;
    end
    if (state == S_IDLE && state_d == S_READ_1) begin
        in_counter_d = 0;
    end
end

always_ff @(posedge clk, negedge inf.rst_n) begin
    if (!inf.rst_n) begin
        act_type <= Make_and_Sell;
        dram_no  <= 0;
        act_date <= 0;
        order    <= 0;
        
        in_counter <= 0;
    end
    else begin
        act_type <= act_type_d;
        dram_no  <= dram_no_d ;
        act_date <= act_date_d;
        order    <= order_d   ;
        
        in_counter <= in_counter_d;
    end
end

//
// Staff
//

always_comb begin
    staff_d = staff;
    if (inf.staff_valid) begin
        staff_d = inf.D.d_staff[0];
    end

    staff_sum = dram_lower.Staff + staff;

    staff_flag_d = (staff_sum > 100);

    new_staff   = staff_flag? 100 : staff_sum;
    delta_staff = staff_flag? (100 - dram_lower.Staff) : staff;
end

always_ff @(posedge clk, negedge inf.rst_n) begin
    if (!inf.rst_n) begin
        staff      <= 0;
        staff_flag <= 0;
    end
    else begin
        staff      <= staff_d;
        staff_flag <= staff_flag_d;
    end
end


//
// Stocks
//

always_comb begin
    stocks_d[4:0] = '{default: 0};
    if (inf.restock_valid) begin
        stocks_d[4:1] = stocks[3:0];
        stocks_d[0]   = inf.D.d_stock[0];
    end
    else if (act_type == Make_and_Sell) begin
        for (int i = 0; i < 5; i = i + 1) begin
            stocks_d[i] = -(table_3[order.Type][4 - i] * 10) * (1 << shift);
        end
    end
    else if (act_type == Restock) begin
        stocks_d[4:0] = stocks[4:0];
    end

    // Two cycle sum
    {stocks_carry_d[4], stocks_sum[4][5:0]} = dram_upper.Flour[5:0]  + stocks[4][5:0];
    {stocks_carry_d[3], stocks_sum[3][5:0]} = dram_upper.Butter[5:0] + stocks[3][5:0];
    {stocks_carry_d[2], stocks_sum[2][5:0]} = dram_upper.Milk[5:0]   + stocks[2][5:0];
    {stocks_carry_d[1], stocks_sum[1][5:0]} = dram_upper.Sugar[5:0]  + stocks[1][5:0];
    {stocks_carry_d[0], stocks_sum[0][5:0]} = dram_lower.Fruit[5:0]  + stocks[0][5:0];

    {stocks_flag_d[4], stocks_sum[4][11:6]} = dram_upper.Flour[11:6]  + {stocks[4][11], stocks[4][11:6]} + stocks_carry[4];
    {stocks_flag_d[3], stocks_sum[3][11:6]} = dram_upper.Butter[11:6] + {stocks[3][11], stocks[3][11:6]} + stocks_carry[3];
    {stocks_flag_d[2], stocks_sum[2][11:6]} = dram_upper.Milk[11:6]   + {stocks[2][11], stocks[2][11:6]} + stocks_carry[2];
    {stocks_flag_d[1], stocks_sum[1][11:6]} = dram_upper.Sugar[11:6]  + {stocks[1][11], stocks[1][11:6]} + stocks_carry[1];
    {stocks_flag_d[0], stocks_sum[0][11:6]} = dram_lower.Fruit[11:6]  + {stocks[0][11], stocks[0][11:6]} + stocks_carry[0];

    for (int i = 0; i < 5; i = i + 1) begin
        new_stocks[i] = stocks_flag[i]? 4095 : stocks_sum[i];
    end

    stock_select_d = 0;
    case (op_counter)
        0, 4 + D_MAC: stock_select_d = (stocks_flag[4])? ~dram_upper.Flour  : stocks[4];
        1:            stock_select_d = (stocks_flag[3])? ~dram_upper.Butter : stocks[3];
        2, 6 + D_MAC: stock_select_d = (stocks_flag[2])? ~dram_upper.Milk   : stocks[2];
        3:            stock_select_d = (stocks_flag[1])? ~dram_upper.Sugar  : stocks[1];
        4:            stock_select_d = (stocks_flag[0])? ~dram_lower.Fruit  : stocks[0];
    endcase
end

always_ff @(posedge clk, negedge inf.rst_n) begin
    if (!inf.rst_n) begin
        stocks[4:0]  <= '{default: 0};
        stocks_carry <= 0;
        stocks_flag  <= 0;
        stock_select <= 0;
    end
    else begin
        stocks[4:0]  <= stocks_d[4:0];
        stocks_carry <= stocks_carry_d;
        stocks_flag  <= stocks_flag_d;
        stock_select <= stock_select_d;
    end
end

//
// Calculation & MAC
//

always_comb begin
    lut_output_d = 0;
    if (state == S_CALC) begin
        if (act_type == Make_and_Sell) begin
            lut_output_d = table_3[order.Type][5];
        end
        if (act_type == Restock) begin
            case (op_counter)
                0: lut_output_d = 1;
                1: lut_output_d = 6;
                2: lut_output_d = 2;
                3: lut_output_d = 1;
                4: lut_output_d = 8;
            endcase
        end 
    end

    p_level_d = 10 + (dram_lower.Level / 10);
    //s_level_d = (dram_lower.Level * dram_lower.Level) / 200;
    s_level_d = 0;
    case (dram_lower.Level)
        0: s_level_d = 0;
        1: s_level_d = 0;
        2: s_level_d = 0;
        3: s_level_d = 0;
        4: s_level_d = 0;
        5: s_level_d = 0;
        6: s_level_d = 0;
        7: s_level_d = 0;
        8: s_level_d = 0;
        9: s_level_d = 0;
        10: s_level_d = 0;
        11: s_level_d = 0;
        12: s_level_d = 0;
        13: s_level_d = 0;
        14: s_level_d = 0;
        15: s_level_d = 1;
        16: s_level_d = 1;
        17: s_level_d = 1;
        18: s_level_d = 1;
        19: s_level_d = 1;
        20: s_level_d = 2;
        21: s_level_d = 2;
        22: s_level_d = 2;
        23: s_level_d = 2;
        24: s_level_d = 2;
        25: s_level_d = 3;
        26: s_level_d = 3;
        27: s_level_d = 3;
        28: s_level_d = 3;
        29: s_level_d = 4;
        30: s_level_d = 4;
        31: s_level_d = 4;
        32: s_level_d = 5;
        33: s_level_d = 5;
        34: s_level_d = 5;
        35: s_level_d = 6;
        36: s_level_d = 6;
        37: s_level_d = 6;
        38: s_level_d = 7;
        39: s_level_d = 7;
        40: s_level_d = 8;
        41: s_level_d = 8;
        42: s_level_d = 8;
        43: s_level_d = 9;
        44: s_level_d = 9;
        45: s_level_d = 10;
        46: s_level_d = 10;
        47: s_level_d = 11;
        48: s_level_d = 11;
        49: s_level_d = 12;
        50: s_level_d = 12;
        51: s_level_d = 13;
        52: s_level_d = 13;
        53: s_level_d = 14;
        54: s_level_d = 14;
        55: s_level_d = 15;
        56: s_level_d = 15;
        57: s_level_d = 16;
        58: s_level_d = 16;
        59: s_level_d = 17;
        60: s_level_d = 18;
        61: s_level_d = 18;
        62: s_level_d = 19;
        63: s_level_d = 19;
        64: s_level_d = 20;
        65: s_level_d = 21;
        66: s_level_d = 21;
        67: s_level_d = 22;
        68: s_level_d = 23;
        69: s_level_d = 23;
        70: s_level_d = 24;
        71: s_level_d = 25;
        72: s_level_d = 25;
        73: s_level_d = 26;
        74: s_level_d = 27;
        75: s_level_d = 28;
        76: s_level_d = 28;
        77: s_level_d = 29;
        78: s_level_d = 30;
        79: s_level_d = 31;
        80: s_level_d = 32;
        81: s_level_d = 32;
        82: s_level_d = 33;
        83: s_level_d = 34;
        84: s_level_d = 35;
        85: s_level_d = 36;
        86: s_level_d = 36;
        87: s_level_d = 37;
        88: s_level_d = 38;
        89: s_level_d = 39;
        90: s_level_d = 40;
        91: s_level_d = 41;
        92: s_level_d = 42;
        93: s_level_d = 43;
        94: s_level_d = 44;
        95: s_level_d = 45;
        96: s_level_d = 46;
        97: s_level_d = 47;
        98: s_level_d = 48;
        99: s_level_d = 49;
        100: s_level_d = 50;
    endcase
    u_level_d = (dram_lower.Level < 10)? 10 : 10 * (dram_lower.Level / 10);

    op_counter_d = 0;
    if (state == S_CALC) op_counter_d = op_counter + 1;
end

always_ff @(posedge clk, negedge inf.rst_n) begin
    if (!inf.rst_n) begin
        op_counter <= 0;
        lut_output <= 0;

        p_level <= 0;
        s_level <= 0;
        u_level <= 0;
    end
    else begin
        op_counter <= op_counter_d;
        lut_output <= lut_output_d;

        p_level <= p_level_d;
        s_level <= s_level_d;
        u_level <= u_level_d;
    end
end

always_comb begin
    mac_set_valid = 0;
    mac_set       = 0;
    mac_a_d       = 0;
    mac_b_d       = 0;
    if (state == S_CALC) begin
        case (act_type)
            Make_and_Sell: begin
                case (op_counter)
                    1: begin
                        mac_set_valid = 1;
                        mac_set       = 0;
                        mac_a_d       = p_level;
                        mac_b_d       = lut_output;
                    end
                    2: begin
                        mac_a_d       = 1;
                        mac_b_d       = s_level;
                    end
                    3 + D_MAC: begin
                        mac_set_valid = 1;
                        mac_set       = dram_lower.Balance;
                        mac_a_d       = (1 << shift);
                        mac_b_d       = mac_out;
                    end
                endcase
            end
            
            Restock: begin
                case (op_counter)
                    0: begin
                        mac_set_valid = 1;
                        mac_set       = 0;
                    end
                    1, 2, 3, 4, 5: begin
                        mac_a_d       = lut_output;
                        mac_b_d       = stock_select;
                    end
                    5 + D_MAC, 7 + D_MAC: begin
                        mac_a_d       = -(p_level / 2);
                        mac_b_d       = stock_select;
                    end
                    6 + D_MAC: begin
                        mac_set_valid = 1;
                        mac_set       = dram_lower.Balance;
                        mac_a_d       = -p_level;
                        mac_b_d       = mac_out;
                    end
                endcase
            end

            Hire_Staff: begin
                case (op_counter)
                    1: begin
                        mac_set_valid = 1;
                        mac_set       = 0;
                        mac_a_d       = p_level;
                        mac_b_d       = 200;
                    end
                    2: begin
                        mac_a_d       = dram_lower.Level;
                        mac_b_d       = 100;
                    end
                    3 + D_MAC: begin
                        mac_set_valid = 1;
                        mac_set       = dram_lower.Balance;
                        mac_a_d       = -delta_staff;
                        mac_b_d       = mac_out;
                    end
                endcase
            end

            Pay_Day: begin
                case (op_counter)
                    1: begin
                        mac_set_valid = 1;
                        mac_set       = 0;
                        mac_a_d       = p_level;
                        mac_b_d       = 1000;
                    end
                    2: begin
                        mac_a_d       = dram_lower.Level;
                        mac_b_d       = 200;
                    end
                    3: begin
                        mac_a_d       = 1;
                        mac_b_d       = 10000;
                    end
                    4 + D_MAC: begin
                        mac_set_valid = 1;
                        mac_set       = dram_lower.Balance;
                        mac_a_d       = -dram_lower.Staff;
                        mac_b_d       = mac_out;
                    end
                endcase
            end
        endcase
    end
    if (inf.out_valid) begin
        mac_set_valid = 1;
        mac_set       = 0;
    end
end

//
// Write back data
//
Dram_Upper wb_1;
Dram_Lower wb_2;

always_comb begin
    wb_1 = dram_upper;
    wb_2 = dram_lower;

    wb_1.M = act_date.M;
    wb_1.D = act_date.D;

    if ((act_type == Make_and_Sell && warn == No_Warn) ||
        (act_type == Restock && warn inside {No_Warn, Restock_Warn})) begin
        wb_1.Flour  = new_stocks[4];
        wb_1.Butter = new_stocks[3];
        wb_1.Milk   = new_stocks[2];
        wb_1.Sugar  = new_stocks[1];
        wb_2.Fruit  = new_stocks[0];
    end

    if (act_type == Make_and_Sell && warn == No_Warn) begin
        if (dram_lower.Sales + (1 << shift) >= u_level && dram_lower.Level != 100) begin
            wb_2.Sales = dram_lower.Sales + (1 << shift) - u_level;
            wb_2.Level = dram_lower.Level + 1;
        end
        else if (dram_lower.Sales + (1 << shift) >= 4096) begin
            wb_2.Sales = 4095;
        end
        else begin
            wb_2.Sales = dram_lower.Sales + (1 << shift);
        end

        wb_2.Balance = mac_out[24]? 24'hffffff : mac_out[23:0];
    end

    if (act_type == Restock && warn inside {No_Warn, Restock_Warn}) begin
        wb_2.Balance = mac_out[23:0];
    end
    
    if (act_type == Hire_Staff && warn inside {No_Warn, Staff_Warn}) begin
        wb_2.Staff = new_staff;
        wb_2.Balance = mac_out[23:0];
    end
    
    if (act_type == Pay_Day) begin
        if (warn == No_Warn) begin
            wb_2.Balance = mac_out[23:0];
        end
        if (warn == Balance_Warn) begin
            wb_2.Sales = 0;
            wb_2.Level = (dram_lower.Level < 10)? 0 : (dram_lower.Level - 10);
            wb_2.Staff = (dram_lower.Staff == 1)? 1 : (dram_lower.Staff / 2);
        end
    end

    write_back = 0;
    if (state == S_WRITE_1) write_back = wb_1;
    if (state == S_WRITE_2) write_back = wb_2;
end

//
// Bus state
//

assign dram_complete = (bus_state == BS_COMPLETE);

always_comb begin
    bus_state_d = bus_state;
    case (bus_state)
        BS_IDLE: begin
            if (state inside {S_READ_1, S_READ_2})   bus_state_d = BS_AR_VALID;
            if (state inside {S_WRITE_1, S_WRITE_2}) bus_state_d = BS_AW_VALID;
        end

        BS_AR_VALID: if (handshake_dram_ar) bus_state_d = BS_R_READY;
        BS_R_READY:  if (handshake_dram_r)  bus_state_d = BS_COMPLETE;
        
        BS_AW_VALID: if (handshake_dram_aw) bus_state_d = BS_W_VALID;
        BS_W_VALID:  if (handshake_dram_w)  bus_state_d = BS_B_READY;
        BS_B_READY:  if (handshake_dram_b)  bus_state_d = BS_COMPLETE;
        BS_COMPLETE: bus_state_d = BS_IDLE;
    endcase
end

always_ff @(posedge clk, negedge inf.rst_n) begin
    if (!inf.rst_n) begin
        bus_state   <= BS_IDLE;
    end
    else begin
        bus_state   <= bus_state_d;
    end
end

//
// AXI
//

always_comb begin
    // AR
    AR_VALID_d = inf.AR_VALID;
    AR_ADDR_d  = inf.AR_ADDR ;

    if (bus_state == BS_IDLE) begin
        if (state == S_READ_1) begin
            AR_VALID_d = 1;
            AR_ADDR_d  = {6'h20, dram_no[6:0], 4'h0};
        end
        else if (state == S_READ_2) begin
            AR_VALID_d = 1;
            AR_ADDR_d  = {6'h20, dram_no[6:0], 4'h8};
        end
    end

    if (handshake_dram_ar) begin
        AR_VALID_d = 0;
        AR_ADDR_d  = 0;
    end
    
    // R
    R_READY_d = (bus_state_d == BS_R_READY);

    // AW
    AW_VALID_d = inf.AW_VALID;
    AW_ADDR_d  = inf.AW_ADDR ;

    if (bus_state == BS_AW_VALID) begin
        if (state == S_WRITE_1) begin
            AW_VALID_d = 1;
            AW_ADDR_d  = {6'h20, dram_no[6:0], 4'h0};
        end
        else if (state == S_WRITE_2) begin
            AW_VALID_d = 1;
            AW_ADDR_d  = {6'h20, dram_no[6:0], 4'h8};
        end
    end
    
    if (handshake_dram_aw) begin
        AW_VALID_d = 0;
        AW_ADDR_d  = 0;
    end

    // W    
    W_VALID_d  = inf.W_VALID ;
    W_DATA_d   = inf.W_DATA  ;
    
    if (bus_state == BS_W_VALID) begin
        W_VALID_d  = 1;
        W_DATA_d   = write_back;
    end
    
    if (handshake_dram_w) begin
        W_VALID_d  = 0;
        W_DATA_d   = 0;
    end

    // B
    B_READY_d = (bus_state_d == BS_B_READY);
end

always_ff @(posedge clk, negedge inf.rst_n) begin
    if (!inf.rst_n) begin
        inf.AR_VALID <= 0;
        inf.AR_ADDR  <= 0;
        inf.R_READY  <= 0;

        inf.AW_VALID <= 0;
        inf.AW_ADDR  <= 0;
        inf.W_VALID  <= 0;
        inf.W_DATA   <= 0;
        inf.B_READY  <= 0;
    end
    else begin
        inf.AR_VALID <= AR_VALID_d;
        inf.AR_ADDR  <= AR_ADDR_d ;
        inf.R_READY  <= R_READY_d ;

        inf.AW_VALID <= AW_VALID_d;
        inf.AW_ADDR  <= AW_ADDR_d ;
        inf.W_VALID  <= W_VALID_d ;
        inf.W_DATA   <= W_DATA_d  ;
        inf.B_READY  <= B_READY_d ;
    end
end

//
// Dram data
//
always_comb begin
    dram_upper_d = dram_upper;
    dram_lower_d = dram_lower;
    if (handshake_dram_r) begin
        if (state == S_READ_1) dram_upper_d = inf.R_DATA;
        if (state == S_READ_2) dram_lower_d = inf.R_DATA;
    end
end

always_ff @(posedge clk, negedge inf.rst_n) begin
    if (!inf.rst_n) begin
        dram_upper <= 0;
        dram_lower <= 0;
    end
    else begin
        dram_upper <= dram_upper_d;
        dram_lower <= dram_lower_d;
    end
end

//
// Output
//
always_comb begin
    out_valid_d = 0;
    complete_d  = 0;
    warn_msg_d  = No_Warn;
    if (state != S_IDLE && state_d == S_IDLE) begin
        out_valid_d = 1;
        complete_d  = (warn_d == No_Warn);
        warn_msg_d  = warn_d;
    end
end

always_ff @(posedge clk, negedge inf.rst_n) begin
    if (!inf.rst_n) begin
        inf.out_valid <= 0;
        inf.complete  <= 0;
        inf.warn_msg  <= No_Warn;
    end
    else begin
        inf.out_valid <= out_valid_d;
        inf.complete  <= complete_d ;
        inf.warn_msg  <= warn_msg_d ;
    end
end

endmodule

module MAC (
    input clk, rst_n,

    input               set_valid,
    input signed [23:0] set,

    input signed  [7:0] a_d,
    input        [15:0] b_d,

    output signed [24:0] mac_out
);

parameter W_SPLIT = 8;
parameter W_CUT   = W_SPLIT - 8;

// Registers
logic signed  [7:0] a;
logic        [15:0] b;

logic signed   [16-W_CUT:0] temp_1, temp_1_d;
logic signed [16-W_SPLIT:0] temp_2, temp_2_d;
logic         [W_SPLIT+1:0] temp_3, temp_3_d; // W_SPLIT + 1 (carry)

logic signed [24:0] sum, sum_d;

// Wires
wire signed  [8:0] b_upper, b_lower;
wire        [16:0] mult_upper, mult_lower;

wire [24:0] partials [3:0];

// s1
assign b_upper = {1'b0, b[15:8]};
assign b_lower = {1'b0, b[7:0]};

assign mult_upper = a * b_upper;
assign mult_lower = a * b_lower;

assign temp_1_d = mult_upper[16:W_CUT];
assign temp_2_d = mult_lower[16:W_SPLIT];
//assign temp_3_d = mult_lower[W_SPLIT-1:0] + sum_d[W_SPLIT-1:0] + (mult_upper[W_CUT-1:0] <<< 8);
assign temp_3_d = mult_lower[W_SPLIT-1:0] + sum_d[W_SPLIT-1:0]; // for W_SPLIT = 8

// s2
assign partials[0] = temp_3;
assign partials[1] = (temp_2 <<< W_SPLIT);
assign partials[2] = (temp_1 <<< W_SPLIT);
assign partials[3] = (sum[24:W_SPLIT] <<< W_SPLIT);

assign sum_d = set_valid? {1'b0, set} : (partials[0] + partials[1] + partials[2] + partials[3]);

// out
assign mac_out = sum;

always_ff @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        a <= 0;
        b <= 0;
        
        temp_1 <= 0;
        temp_2 <= 0;
        temp_3 <= 0;

        sum <= 0;
    end
    else begin
        a <= a_d;
        b <= b_d;

        temp_1 <= temp_1_d;
        temp_2 <= temp_2_d;
        temp_3 <= temp_3_d;

        sum <= sum_d;
    end
end

endmodule