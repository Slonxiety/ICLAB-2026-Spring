
`include "Usertype.sv"
`define CYCLE_TIME 10.0

`define SEED 42
`define PATNUM 10000

// Execution flow
`define GENERATE_DRAM    0
`define LEGAL_DRAM_CHECK 1
`define CHECK_DRAM       1

// Display
`define PRINT_TESTCASE 0
`define REPORT_CASES   1
`define REPORT_LATENCY 1

// Random: from 0 to 100
`define ZERO_STAFF_CHANCE   60
`define NEW_YEAR_EVE_CHANCE 80

program automatic PATTERN(input clk, INF.PATTERN inf);
import usertype::*;

//================================================================
// parameters & integer
//================================================================
parameter DRAM_p_r = "../00_TESTBED/DRAM/dram.dat";
parameter MAX_CYCLE=10000;
parameter simulation_cycle = `CYCLE_TIME;

//================================================================
// wire & registers 
//================================================================
logic [7:0] golden_DRAM [((65536+8*256)-1):(65536+0)];
integer patnum;

integer latency, total_latency;

logic    golden_complete;
Warn_Msg golden_warn_msg;

integer i, j;

integer table_3 [0:7] [0:5] = '{
    '{100, 50 , 0  , 30 , 0  , 120},
    '{200, 20 , 50 , 10 , 0  , 100},
    '{150, 80 , 40 , 60 , 100, 400},
    '{0  , 0  , 150, 50 , 20 , 180},
    '{40 , 30 , 0  , 120, 0  , 250},
    '{120, 30 , 80 , 20 , 40 , 200},
    '{80 , 100, 0  , 100, 0  , 280},
    '{150, 60 , 30 , 20 , 10 , 160}
};

typedef struct {
    int count;
    int latency;
} Latency_Pair;

Latency_Pair latency_table [4:0] [6:0];

//================================================================
// class random
//================================================================

class rand_data_dir;
    rand Data_Dir value;
    
    function new (int seed);
        this.srandom(seed);
    endfunction

    constraint distribution_constraint
    {
        value.Staff dist {
            0       := (`ZERO_STAFF_CHANCE),
            [1:100] :/ (100 - `ZERO_STAFF_CHANCE)
        };
    }

    constraint default_constraint
    {
        //value.Flour 
        //value.Butter
        //value.Milk  
        //value.Sugar 
        //value.Fruit 
        //value.Sales  
        //value.Balance

        value.Staff   inside { [0 : 100] };
        value.Level   inside { [0 : 100] };
        
        value.M inside { [1 : 12] };
        (value.M inside {1, 3, 5, 7, 8, 10, 12}) -> value.D inside { [1 : 31] };
        (value.M inside {4, 6, 9, 11})           -> value.D inside { [1 : 30] };
        (value.M == 2)                           -> value.D inside { [1 : 28] };
    }
    constraint level_constraint
    {
        (value.Level inside { [0 : 9] })   -> value.Sales inside { [0 : 9] };
        (value.Level inside { [10 : 99] }) -> value.Sales < 10 * (value.Level / 10);
    }
endclass

function logic [127:0] data_dir_to_dram_data (Data_Dir val);
    data_dir_to_dram_data = {
        val.Fruit, val.Sales, val.Staff, val.Balance, val.Level,
        val.Flour, val.Butter, 4'b0, val.M, val.Milk, val.Sugar, 3'b0, val.D
    };
endfunction

function Data_Dir dram_data_to_data_dir (logic [127:0] data);
    logic [3:0] m_pad;
    logic [2:0] d_pad;
    {
        dram_data_to_data_dir.Fruit,
        dram_data_to_data_dir.Sales,
        dram_data_to_data_dir.Staff,
        dram_data_to_data_dir.Balance,
        dram_data_to_data_dir.Level,
        dram_data_to_data_dir.Flour,
        dram_data_to_data_dir.Butter,
        m_pad,
        dram_data_to_data_dir.M,
        dram_data_to_data_dir.Milk,
        dram_data_to_data_dir.Sugar,
        d_pad,
        dram_data_to_data_dir.D
    } = data;
endfunction

class rand_testcase;
    rand Action       d_act;
    rand Dessert_Type d_dessert; // 3
    rand Order_Mode   d_order; // 2
    rand Staff_t      d_staff; // 8
    rand Date         d_date; // 9
    rand Data_No      d_dram; // 8
    rand Stock        d_stock [4:0];  // 12

    rand bit new_year_eve;

    function new (int seed);
        this.srandom(seed);
    endfunction
    
    constraint distribution_constraint
    {
        solve new_year_eve before d_date;
        
        new_year_eve dist {
            1 := (`NEW_YEAR_EVE_CHANCE),
            0 := (100 - `NEW_YEAR_EVE_CHANCE)
        };

        new_year_eve -> (d_date.M == 12 && d_date.D == 31);

        d_act dist {
            0     := 35,
            [1:4] :/ 65
        };
    }

    constraint default_constraint
    {
        solve d_act before d_dessert, d_order, d_staff, d_stock;
        d_act inside { [0 : 4] };
        d_dessert inside { [Cookie : Scone] };
        d_order inside { Single, Family_Set, Party_Pack };

        d_date.M inside { [1 : 12] };
        (d_date.M inside {1, 3, 5, 7, 8, 10, 12}) -> d_date.D inside { [1 : 31] };
        (d_date.M inside {4, 6, 9, 11})           -> d_date.D inside { [1 : 30] };
        (d_date.M == 2)                           -> d_date.D inside { [1 : 28] };
        
        d_dram inside { [0 : 127] };

        (d_act == Hire_Staff) -> d_staff inside { [1 : 30] };
        foreach (d_stock[i]) d_stock[i] inside { [0 : 2047] };
    }
    constraint action_constraint
    {
        (d_act != 0) -> {
            d_dessert == 0;
            d_order == 0;
        }
        (d_act != 1) -> {
            foreach (d_stock[i]) d_stock[i] == 0;
        }
        (d_act != 2) -> {
            d_staff == 0;
        }
    }
endclass

rand_testcase testcase   = new(`SEED);
rand_data_dir r_data_dir = new(`SEED);

//================================================================
// initial
//================================================================

initial begin
    if (`GENERATE_DRAM) begin
        generate_dram;
    end
    
    $readmemh(DRAM_p_r, golden_DRAM);
    $readmemh(DRAM_p_r, dram_r.DRAM);

    if (`LEGAL_DRAM_CHECK) begin
        check_legal_dram;
    end

    async_reset_task;
    
    total_latency = 0;
    for (patnum = 0; patnum < `PATNUM; patnum += 1) begin
        repeat($urandom_range(4, 1)) @(negedge clk);

        generate_pattern_task;
        calculate_golden;
        if (`PRINT_TESTCASE) $display(testcase);

	    await_out_valid;
        verify_answer;
        if (`CHECK_DRAM) verify_dram;

        $display("\033[32m--- PASS PATTERN %d, latency = %d ---\033[0m", patnum, latency);
        total_latency += latency;
        latency_table[testcase.d_act][golden_warn_msg].count += 1;
        latency_table[testcase.d_act][golden_warn_msg].latency += latency;
    end
    
    YOU_PASS_task;
end

typedef enum logic [2:0] {
    V_ACTION,
    V_DESSERT,
    V_ORDER,
    V_STAFF,
    V_DATE,
    V_DRAM,
    V_RESTOCK,
    V_NONE
} Valid_t;

task set_valid (Valid_t valid_t, logic [12:0] value); begin
    inf.sel_action_valid = 0;
    inf.type_valid       = 0;
    inf.mode_valid       = 0;
    inf.date_valid       = 0;
    inf.staff_valid      = 0;
    inf.data_no_valid    = 0;
    inf.restock_valid    = 0;
    inf.D = 'bx;
    case (valid_t)
        V_ACTION  : {inf.D.d_act[0]    , inf.sel_action_valid} = {value, 1'b1};
        V_DESSERT : {inf.D.d_type[0]   , inf.type_valid      } = {value, 1'b1};
        V_ORDER   : {inf.D.d_mode[0]   , inf.mode_valid      } = {value, 1'b1};
        V_STAFF   : {inf.D.d_staff[0]  , inf.staff_valid     } = {value, 1'b1};
        V_DATE    : {inf.D.d_date[0]   , inf.date_valid      } = {value, 1'b1};
        V_DRAM    : {inf.D.d_data_no[0], inf.data_no_valid   } = {value, 1'b1};
        V_RESTOCK : {inf.D.d_stock[0]  , inf.restock_valid   } = {value, 1'b1};
    endcase
end endtask

task create_input_gap; begin
    @(negedge clk); set_valid(V_NONE, 0);
    repeat($urandom_range(3, 0)) @(negedge clk);
end endtask

task generate_dram; 
    logic [127:0] dram_data;
    integer f;
    begin
        for (i = 0; i < 128; i = i + 1) begin
            if (r_data_dir.randomize() == 0) begin
                $display("Error when randomizing data_dir");
                $finish();
            end

            dram_data = data_dir_to_dram_data(r_data_dir.value);
            golden_DRAM[65536 + 16 * i +: 16] = {>>{dram_data}};
        end
        
        f = $fopen(DRAM_p_r, "w");
        for (i = 0; i < 128 * 4; i = i + 1) begin
            $fdisplay(f, "@%5h", 65536 + i * 4);
            $fdisplay(f, "%2h %2h %2h %2h", golden_DRAM[65536 + 4 * i + 0], 
                                            golden_DRAM[65536 + 4 * i + 1],
                                            golden_DRAM[65536 + 4 * i + 2], 
                                            golden_DRAM[65536 + 4 * i + 3]);
        end
        $fclose(f);
    end 
endtask

task check_legal_dram;
    logic [127:0] dram_data;
    Data_Dir data_dir;
    bit f_range, f_sales_level, f_date;
    begin
        for (i = 0; i < 128; i = i + 1) begin
            dram_data = {>>{dram_r.DRAM[65536 + 16 * i +: 16]}};
            data_dir  = dram_data_to_data_dir(dram_data);
            
            f_range = (data_dir.Flour   >     4095) ||
                      (data_dir.Butter  >     4095) ||
                      (data_dir.Milk    >     4095) ||
                      (data_dir.Sugar   >     4095) ||
                      (data_dir.Fruit   >     4095) ||
                      (data_dir.Sales   >     4095) ||
                      (data_dir.Staff   >      100) ||
                      (data_dir.Level   >      100) ||
                      (data_dir.Balance > 16777215);

            f_sales_level = (data_dir.Level < 10)?  (data_dir.Sales >= 10):
                            (data_dir.Level < 100)? (data_dir.Sales >= (data_dir.Level / 10) * 10) : 0;

            f_date = !(((data_dir.M inside {1, 3, 5, 7, 8, 10, 12}) && (data_dir.D inside {[1 : 31]})) ||
                       ((data_dir.M inside {4, 6, 9, 11}          ) && (data_dir.D inside {[1 : 30]})) ||
                       ((data_dir.M == 2                          ) && (data_dir.D inside {[1 : 28]})));

            if (f_range || f_sales_level || f_date) begin
                $display("\033[31m*******************************************************************************\033[0m");
                $display("\033[31m*                            Illegal DRAM Data found                          *\033[0m");
                $display();

                if (f_range)       $display(" >> Data larger than max value found");
                if (f_date)        $display(" >> Illegal date found");
                if (f_sales_level) $display(" >> Illegal sales-level relation found");
                $display();
                
                $display("%15s | %8s | %8s | %8s | %8s | %8s | %8s | %8s | %8s | %8s | %8s | %8s", 
                        $sformatf("Shop no. %3d", i), "Fruit", "Sales", "Staff", "Balance", "Level", "Flour", "Butter", "Month", "Milk", "Sugar", "Day");

                $display("%s", {136{"-"}});
                
                $display("%15s | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d", 
                        "Recieved", data_dir.Fruit, data_dir.Sales, data_dir.Staff, data_dir.Balance, data_dir.Level, 
                        data_dir.Flour, data_dir.Butter, data_dir.M, data_dir.Milk, data_dir.Sugar, data_dir.D);
                
                $display();
                $display("\033[31m*******************************************************************************\033[0m");
                $finish();
            end
        end
    end
endtask

task verify_dram;
    bit f_flag;
    logic [127:0] dram_data, golden_dram_data;
    Data_Dir data_dir, golden_data_dir;
    begin
        f_flag = 0;
        for (i = 0; i < 128; i = i + 1) begin
            dram_data = {>>{dram_r.DRAM[65536 + 16 * i +: 16]}};
            data_dir  = dram_data_to_data_dir(dram_data);

            golden_dram_data = {>>{golden_DRAM[65536 + 16 * i +: 16]}};
            golden_data_dir = dram_data_to_data_dir(golden_dram_data);
            
            if (data_dir !== golden_data_dir) begin
                if (f_flag == 0) begin
                    f_flag = 1;
                    $display("\033[31m*******************************************************************************\033[0m");
                    $display("\033[31m*                             DRAM Data mismatched                            *\033[0m");
                    $display();
                end

                $display("%15s | %8s | %8s | %8s | %8s | %8s | %8s | %8s | %8s | %8s | %8s | %8s", 
                        $sformatf("Shop no. %3d", i), "Fruit", "Sales", "Staff", "Balance", "Level", "Flour", "Butter", "Month", "Milk", "Sugar", "Day");

                $display("%s", {136{"-"}});

                $display("%15s | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d", 
                        "Golden", golden_data_dir.Fruit, golden_data_dir.Sales, golden_data_dir.Staff, 
                        golden_data_dir.Balance, golden_data_dir.Level, golden_data_dir.Flour, golden_data_dir.Butter, 
                        golden_data_dir.M, golden_data_dir.Milk, golden_data_dir.Sugar, golden_data_dir.D);
                
                $display("%15s | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d | %8d", 
                        "Recieved", data_dir.Fruit, data_dir.Sales, data_dir.Staff, data_dir.Balance, data_dir.Level, 
                        data_dir.Flour, data_dir.Butter, data_dir.M, data_dir.Milk, data_dir.Sugar, data_dir.D);
                
                $display();
            end
        end

        if (f_flag) begin
            $display();
            $display("\033[31m*******************************************************************************\033[0m");
            $finish();
        end
    end
endtask

task async_reset_task; begin
    set_valid(V_NONE, 0);

    inf.rst_n = 1;

    #(40.0);  inf.rst_n = 0;
    #(120.0); inf.rst_n = 1;

    if (inf.out_valid !== 0 || 
        inf.complete  !== 0 || 
        inf.warn_msg  !== 0) begin
        
        $display("\033[31m*******************************************************************************\033[0m");
        $display("\033[31m*                      Outputs should be zero after reset                     *\033[0m");
        $display("\033[31m*******************************************************************************\033[0m");
        $finish();
    end


    #(40.0);
end endtask

task generate_pattern_task; begin
    if (testcase.randomize() == 0) begin
        $display("Error when randomizing testcase");
        $finish();
    end

    set_valid(V_ACTION, testcase.d_act); create_input_gap();

    case (testcase.d_act)
        Make_and_Sell: begin
            set_valid(V_DESSERT, testcase.d_dessert);  create_input_gap();
            set_valid(V_ORDER,   testcase.d_order);    create_input_gap();
            set_valid(V_DATE,    testcase.d_date);     create_input_gap();
            set_valid(V_DRAM,    testcase.d_dram);
        end
        Restock: begin
            set_valid(V_DATE,    testcase.d_date);     create_input_gap();
            set_valid(V_DRAM,    testcase.d_dram);     create_input_gap();
            
            set_valid(V_RESTOCK, testcase.d_stock[0]); create_input_gap();
            set_valid(V_RESTOCK, testcase.d_stock[1]); create_input_gap();
            set_valid(V_RESTOCK, testcase.d_stock[2]); create_input_gap();
            set_valid(V_RESTOCK, testcase.d_stock[3]); create_input_gap();
            set_valid(V_RESTOCK, testcase.d_stock[4]);
        end
        Hire_Staff: begin
            set_valid(V_STAFF,   testcase.d_staff);    create_input_gap();
            set_valid(V_DATE,    testcase.d_date);     create_input_gap();
            set_valid(V_DRAM,    testcase.d_dram);
        end
        Pay_Day: begin
            set_valid(V_DATE,    testcase.d_date);     create_input_gap();
            set_valid(V_DRAM,    testcase.d_dram);
        end
        Check_Valid_Date: begin
            set_valid(V_DATE,    testcase.d_date);     create_input_gap();
            set_valid(V_DRAM,    testcase.d_dram);
        end
    endcase

    @(negedge clk); set_valid(V_NONE, 0);
end endtask

task calculate_golden;
    logic [127:0] dram_data;
    Data_Dir data_dir;
    begin
        golden_warn_msg = No_Warn;

        dram_data = {>>{golden_DRAM[65536 + 16 * testcase.d_dram +: 16]}};
        data_dir = dram_data_to_data_dir(dram_data);

        if (testcase.d_act == Check_Valid_Date) begin
            if (testcase.d_date < {data_dir.M, data_dir.D}) begin
                golden_warn_msg = Date_Warn;
            end
            {data_dir.M, data_dir.D} = testcase.d_date;
        end
        else if (testcase.d_date < {data_dir.M, data_dir.D}) begin
            golden_warn_msg = Date_Warn;
        end
        else begin
            {data_dir.M, data_dir.D} = testcase.d_date;
            case (testcase.d_act)
                Make_and_Sell: begin
                    if (data_dir.Staff == 0) begin
                        golden_warn_msg = No_Staff_Warn;
                    end
                    else begin
                        int mult = (testcase.d_order == Single)?     1:
                                   (testcase.d_order == Family_Set)? 4:
                                   (testcase.d_order == Party_Pack)? 8 : 0;

                        int unit_price = (table_3[testcase.d_dessert][5] * (10 + (data_dir.Level / 10)) / 10) 
                                + (data_dir.Level * data_dir.Level / 200);

                        int next_level_sales = (data_dir.Level < 10)? 10 : 10 * (data_dir.Level / 10);
                        
                        if (data_dir.Flour  < table_3[testcase.d_dessert][0] * mult || 
                            data_dir.Butter < table_3[testcase.d_dessert][1] * mult || 
                            data_dir.Milk   < table_3[testcase.d_dessert][2] * mult || 
                            data_dir.Sugar  < table_3[testcase.d_dessert][3] * mult || 
                            data_dir.Fruit  < table_3[testcase.d_dessert][4] * mult) begin
                            
                            golden_warn_msg = Stock_Warn;
                        end
                        else begin
                            data_dir.Flour  -= table_3[testcase.d_dessert][0] * mult;
                            data_dir.Butter -= table_3[testcase.d_dessert][1] * mult;
                            data_dir.Milk   -= table_3[testcase.d_dessert][2] * mult;
                            data_dir.Sugar  -= table_3[testcase.d_dessert][3] * mult;
                            data_dir.Fruit  -= table_3[testcase.d_dessert][4] * mult;

                            if (data_dir.Balance + unit_price * mult > 16777215) begin
                                data_dir.Balance = 16777215;
                            end
                            else begin
                                data_dir.Balance += unit_price * mult;
                            end

                            if (data_dir.Sales + mult > 4095) begin
                                data_dir.Sales = 4095;
                            end
                            else begin
                                data_dir.Sales += mult;
                            end

                            if (data_dir.Level != 100 && data_dir.Sales >= next_level_sales) begin
                                data_dir.Sales -= next_level_sales;
                                data_dir.Level += 1;
                            end
                        end
                    end
                end
                Restock: begin
                    int cost_flour  = (15 * (10 + (data_dir.Level / 10)) / 10);
                    int cost_butter = (60 * (10 + (data_dir.Level / 10)) / 10);
                    int cost_milk   = (25 * (10 + (data_dir.Level / 10)) / 10);
                    int cost_sugar  = (10 * (10 + (data_dir.Level / 10)) / 10);
                    int cost_fruit  = (80 * (10 + (data_dir.Level / 10)) / 10);

                    int next_flour  = (data_dir.Flour  + testcase.d_stock[0]);
                    int next_butter = (data_dir.Butter + testcase.d_stock[1]);
                    int next_milk   = (data_dir.Milk   + testcase.d_stock[2]);
                    int next_sugar  = (data_dir.Sugar  + testcase.d_stock[3]);
                    int next_fruit  = (data_dir.Fruit  + testcase.d_stock[4]);

                    bit flag = (next_flour > 4095 || next_butter > 4095 || next_milk > 4095 || next_sugar > 4095 || next_fruit > 4095);
                    int cost;
                    
                    if (next_flour  > 4095) next_flour  = 4095;
                    if (next_butter > 4095) next_butter = 4095;
                    if (next_milk   > 4095) next_milk   = 4095;
                    if (next_sugar  > 4095) next_sugar  = 4095;
                    if (next_fruit  > 4095) next_fruit  = 4095;

                    cost = (next_flour  - data_dir.Flour ) * cost_flour  +
                           (next_butter - data_dir.Butter) * cost_butter +
                           (next_milk   - data_dir.Milk  ) * cost_milk   +
                           (next_sugar  - data_dir.Sugar ) * cost_sugar  +
                           (next_fruit  - data_dir.Fruit ) * cost_fruit ;

                    if (data_dir.Balance < cost) begin
                        golden_warn_msg = Balance_Warn;
                    end
                    else begin
                        if (flag) begin
                            golden_warn_msg = Restock_Warn;
                        end

                        data_dir.Balance -= cost;
                        data_dir.Flour  = next_flour ;
                        data_dir.Butter = next_butter;
                        data_dir.Milk   = next_milk  ;
                        data_dir.Sugar  = next_sugar ;
                        data_dir.Fruit  = next_fruit ;
                    end
                end
                Hire_Staff: begin
                    int cost_hire_staff = 2000 + data_dir.Level * 100 + (data_dir.Level / 10) * 200;
                    int next_staff = (data_dir.Staff + testcase.d_staff);
                    bit flag = (next_staff > 100);
                    int cost;

                    if (next_staff > 100) next_staff = 100;
                    cost = (next_staff - data_dir.Staff) * cost_hire_staff;

                    if (data_dir.Balance < cost) begin
                        golden_warn_msg = Balance_Warn;
                    end
                    else begin
                        if (flag) begin
                            golden_warn_msg = Staff_Warn;
                        end
                        data_dir.Balance -= cost;
                        data_dir.Staff = next_staff;
                    end
                end
                Pay_Day: begin
                    if (data_dir.Staff == 0) begin
                        golden_warn_msg = No_Staff_Warn;
                    end
                    else begin
                        int salary = 20000 + data_dir.Level * 200 + (data_dir.Level / 10) * 1000;
                        if (data_dir.Balance < data_dir.Staff * salary) begin
                            golden_warn_msg = Balance_Warn;
                            data_dir.Staff = (data_dir.Staff == 1)? 1 : (data_dir.Staff / 2);
                            data_dir.Level = (data_dir.Level < 10)? 0 : (data_dir.Level - 10);
                            data_dir.Sales = 0;
                        end
                        else begin
                            data_dir.Balance -= data_dir.Staff * salary;
                        end
                    end
                end
            endcase
        end

        golden_complete = (golden_warn_msg == No_Warn);

        dram_data = data_dir_to_dram_data(data_dir);
        golden_DRAM[65536 + 16 * testcase.d_dram +: 16] = {>>{dram_data}};
    end 
endtask

task await_out_valid; begin
    latency = 1;
    while (inf.out_valid === 0) begin
        @(negedge clk);
        latency += 1;
        
        if (latency >= 1000) begin
		    $display("\033[31m*************************************************************************\033[0m");
            $display("\033[31m                       Latency exceed 1000 cycles                        \033[0m");
            $display("\033[31m*************************************************************************\033[0m");
            $finish;
        end
    end
end endtask


task verify_answer; begin
    if ((inf.complete !== golden_complete) || (inf.warn_msg !== golden_warn_msg)) begin
		$display("\033[31m*************************************************************************\033[0m");
        $display("\033[31m                              Wrong Answer                               \033[0m");
        $display("                                                  ");
        $display(" >> Golden   {complete, warn_msg} = {%b, %b} (%s) ", golden_complete, golden_warn_msg, golden_warn_msg.name());
        $display(" >> Recieved {complete, warn_msg} = {%b, %b} (%s) ", inf.complete, inf.warn_msg, inf.warn_msg.name());
        $display("                                                  ");
        $display("\033[31m*************************************************************************\033[0m");
        $finish;
    end
end endtask

task YOU_PASS_task;
    int cases_latency [4:0];
    int cases_count [4:0];
    begin
        $display("                                                   ....... ... ....... ..... ... ......                 ");
        $display("                                              ......:-+#&@@@&#+-:..-+#@@@@@&+:.....                 ");
        $display("                                        .......:+#@@@@@@&&&&&@@@@@@@@@@&&&&@@@@@*:....              ");
        $display("                                        ....:*@@@@&*=-:::..:*@@@@&+--:::::::::=#@@*....             ");
        $display("                                     .....-&@@@#-::::....-@@@@#-:::::::.........=@@:...             ");
        $display("                                  .  ...=@@@&=::::.....=&@@&=::::::...........:*@@*...              ");
        $display("                                  . ...*@@&-::::.....-&@@&-::::::..........:+&@@@+. ..              ");
        $display("                               .. ....&@@+:::::.....+@@&=::::::.........:*&@@@&-... ..              ");
        $display("                              .. ....&@@=::::.....:+@@&::::::.......:+@@@@@@+......                 ");
        $display("                     ........:-+#@@@@@@=:::...:@@@@@@@@&-::...:-+&@@@@@&*-.......                   ");
        $display("                     ....=*&@@@@@@#*+=:........---::---:......@@@@@@@&+-.........                   ");
        $display("                 ....:*@@@@@&+::..............................::-+#@@@@@@&#-.....                   ");
        $display("              ....:*@@@@&+......::-=+*+:...............................+&@@@@&-........             ");
        $display("             ...=&@@@&+:...:=#@@@@&&###-.................#@@@@&#+-:.......:+#@@@*:.....             ");
        $display("           ...=&@@@*-....-#@@#-:.........................:---=+&@@@&+:.......:=@@@#:......          ");
        $display("         ...:@@@@=.....:&@@+.....................................:#@@@*.........-&@@&:...           ");
        $display("        ...*@@@+......=@@#..........................................=&@@+.........=@@@+... .        ");
        $display("        .:#@@#:......+@@=.............................................=@@#:.........#@@#.....       ");
        $display("    .....&@@+.......-@@=...............................................:&@@:.........+@@&:...       ");
        $display("    ....&@@=........#@#:................................................-&@@:.........+@@#:.        ");
        $display("    ...*@@+........:@@+..................................................=@@#:.........+@@+..       ");
        $display("    ..-@@#:........:@@=...................................................#@@-..........#@@:.       ");
        $display("    .:*@@-..........-=.....................................................+=...........-@@#...     ");
        $display("    .=@@#........................+@@@@#-...................=&@@#:.......................:*@@-...    ");
        $display(" ....#@@-.....................:*@@=..:@@*................*@@*:=#@&:......................=@@#...    ");
        $display(" ...:@@&......................=@@&..-&@@&...............+@@#....#@@......................:&@&:.     ");
        $display(" ...=@@*......................=@@@@@@@@@*...............+@@@@&&@@@@:......................*@@=..    ");
        $display("  ..+@@+.......................*@@+=*@@#:...............:#@&=++#@@=.......................*@@+..    ");
        $display("  ..*@@=............::::::::::...=**+=:...................-#@@@@#-..:::::::::.............*@@+..    ");
        $display(" ...+@@+..........::+@#:::+:::+-...............:*-................::-=:::::::::...........*@@+..    ");
        $display(" ...-@@#.........::=@@-:-@#-:#@+:.........#@=..+@@-..==..........::=@#::&&-:&&-:.........:#@@=..    ");
        $display(" ....&@@..........:#@=::&@=:+@*::.........=@@@&@@@@=#@@-.........:-@#-:*@+:*@*::.........-&@&:..    ");
        $display(" ....+@@+.........::::::-:::::::...........:#@@@@@@@@+...........:=*=::**-:#*:::.........+@@*...    ");
        $display(" ....:&@@-..........:::::::::::.............*@&=&#:@@=............::::::::::::..........:&@@:...    ");
        $display("  ....=@@&:.................................*@&:=::@@=.................::...............#@@-....    ");
        $display("    ...+@@*:................................=@@=:::@@-................................:&@@+....     ");
        $display("    ....*@@&:................................#@&+-#@#:...............................-&@@*....      ");
        $display("     ....=@@@*................................=@@@@#:...............................*@@@=.....      ");
        $display("        ..-&@@@+..............................:...................................*@@@&.....        ");
        $display("         ...+@@@@+:..........................:@&+#&:...........................:+@@@@+......        ");
        $display("         .....+@@@@#=.........................:+*+-..........................=#@@@@+.........       ");
        $display("           .  ..-&@@@@@*:................................................:*&@@@@&-..........        ");
        $display("              .....=&@@@@@@#=-::..................................::-=#@@@@@@&=.....                ");
        $display("                 .....:+#@@@@@@@@&#+=-:::................:::-=+*&@@@@@@@@#+:.......                 ");
        $display("                 ..........:-=#@@@@@@@@@@@@@@&&&&&&&&@@@@@@@@@@@@@@#=-:........                     ");
        $display("                           .........:-=+*#&&&&@@@@@@&&&&#*+--:..... ..                              ");
        $display("                           ..          .. .. ...             .  .. ..                           ");
        $display("                                                     ");
        $display("                                                      ");
        $display("                          \033[0;32m \033[5m    //   ) )     // | |     //   ) )     //   ) )\033[m");
        $display("                          \033[0;32m \033[5m   //___/ /     //__| |    ((           ((\033[m");
        $display("                          \033[0;32m \033[5m  / ____ /     / ___  |      \\           \\\033[m");
        $display("                          \033[0;32m \033[5m //           //    | |        ) )          ) )\033[m");
        $display("                          \033[0;32m \033[5m//           //     | | ((___ / /    ((___ / /\033[m");
        $display("                                                      ");
		$display("\033[35m*************************************************************************\033[0m");
        $display("\033[35m                            Congratulations!                             \033[0m");
        $display("\033[35m                   Simulation Cycles: %d                              \033[0m", total_latency);
        $display("\033[35m*************************************************************************\033[0m");
        
        if (`REPORT_CASES || `REPORT_LATENCY) begin
	        $display(" %s ", {146{"-"}});
        end

        if (`REPORT_CASES) begin
        	// Count by cases
	        $display(" Pattern count:");
	
	        $write("%20s |", "");
	        for (int i = 0; i < 5; i++) begin
	            Action act = Action'(i);
	            $write("%23s |", $sformatf("%s (%b)", act.name(), act));
	        end
	        $display();
	
	        for (int i = 0; i < 7; i++) begin
	            Warn_Msg warn = Warn_Msg'(i);
	            $write("%20s |", $sformatf("%s (%b)", warn.name(), warn));
	
	            for (int j = 0; j < 5; j++) begin
	                Action act = Action'(j);
	                $write("%13s%10d |", "", latency_table[act][warn].count);
	            end
	            $display();
	        end
	        $display();
        end

        if (`REPORT_LATENCY) begin
	        // Average latency by cases
	        $display(" Average latency:");
	
	        $write("%20s |", "");
	        for (int i = 0; i < 5; i++) begin
	            Action act = Action'(i);
	            $write("%23s |", $sformatf("%s (%b)", act.name(), act));
	        end
	        $display();
	
	        for (int i = 0; i < 7; i++) begin
	            Warn_Msg warn = Warn_Msg'(i);
	            $write("%20s |", $sformatf("%s (%b)", warn.name(), warn));
	
	            for (int j = 0; j < 5; j++) begin
	                Action act = Action'(j);
	                if (latency_table[act][warn].count == 0) $write("%23s |", "-");
	                else begin
	                    $write("%13s%10d |", "", latency_table[act][warn].latency / latency_table[act][warn].count);
	                    cases_count[act] += 1;
	                    cases_latency[act] += latency_table[act][warn].latency / latency_table[act][warn].count;
	                end
	            end
	            $display();
	        end
	        $display();
	        
	        $write("%20s |", "Average");
	        for (int i = 0; i < 5; i++) begin
	            Action act = Action'(i);
	            $write("%13s%10d |", "", cases_latency[act] / cases_count[act]);
	        end
	        $display();
        end
        
        if (`REPORT_CASES || `REPORT_LATENCY) begin
	        $display(" %s ", {146{"-"}});
        end
        
	    $finish();
    end 
endtask


endprogram
