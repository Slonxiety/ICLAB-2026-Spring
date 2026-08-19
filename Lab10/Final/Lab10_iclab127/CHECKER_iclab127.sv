/*
++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
NYCU Institute of Electronic
2026 Spring IC Design Laboratory 
Lab10: SystemVerilog Coverage & Assertion
File Name   : CHECKER.sv
Module Name : CHECKER
Release version : v1.0 (Release Date: May-2026)
Author : Chia-Hsin Lee
//   (C) Copyright Laboratory System Integration and Silicon Implementation
//   All Right Reserved
++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
*/

`include "Usertype.sv"
module CHECKER(input clk, INF.CHECKER inf);
import usertype::*;

// integer fp_w;

// initial begin
// fp_w = $fopen("out_valid.txt", "w");
// end

/**
 * This section contains the definition of the class and the instantiation of the object.
 *  * 
 * The always_ff blocks update the object based on the values of valid signals.
 * When valid signal is true, the corresponding property is updated with the value of inf.D
 */

class Type_and_mode;
    Dessert_Type f_type;
    Order_Mode f_mode;
endclass
Type_and_mode fm_info = new();

always_ff @(posedge clk) begin
    if (inf.type_valid === 1) fm_info.f_type = inf.D.d_type[0];
    if (inf.mode_valid === 1) fm_info.f_mode = inf.D.d_mode[0];
end

//================================================================
// Coverages
//================================================================

covergroup cg_1 @(posedge clk);
    option.at_least     = 100;
    option.per_instance = 1;

    cp_dessert: coverpoint fm_info.f_type iff (inf.mode_valid) {
        bins types [] = { [Cookie : Scone] };
    }
    cp_order: coverpoint fm_info.f_mode iff (inf.mode_valid) {
        bins modes [] = { Single, Family_Set, Party_Pack };
    }
    cp_dessert_order_cross: cross cp_dessert, cp_order;
endgroup

covergroup cg_2 @(negedge clk);
    option.at_least     = 40;
    option.per_instance = 1;
    cp_warn_msg: coverpoint inf.warn_msg iff (inf.out_valid) {
        bins msgs [] = { [No_Warn : Staff_Warn] };
    }
endgroup

covergroup cg_3 @(posedge clk);
    option.at_least     = 200;
    option.per_instance = 1;

    cp_act: coverpoint inf.D.d_act[0] iff (inf.sel_action_valid) {
        bins trans [] = ( [Make_and_Sell : Check_Valid_Date] => [Make_and_Sell : Check_Valid_Date] );
    }
endgroup

covergroup cg_4 @(posedge clk);
    option.at_least     = 5;
    option.per_instance = 1;
    cp_stock: coverpoint inf.D.d_stock[0] iff (inf.restock_valid) {
        bins range [128] = { [0 : 2047] };
        illegal_bins out_of_range = { [2048 : 4095] };
    }
endgroup

covergroup cg_5 @(negedge clk);
    option.at_least     = 1500;
    option.per_instance = 1;
    cp_complete: coverpoint inf.complete iff (inf.out_valid) {
        ignore_bins dc = { 0 };
    }
endgroup

cg_1 coverage_123 = new();
cg_2 coverage_4   = new();
cg_3 coverage_5   = new();
cg_4 coverage_6   = new();
cg_5 coverage_7   = new();


//================================================================
// Assertions
//================================================================

sequence seq_input_1;
    (inf.sel_action_valid === 1 && inf.D.d_act[0] == Make_and_Sell) 
    ##[1:4] inf.type_valid ##[1:4] inf.mode_valid ##[1:4] inf.date_valid ##[1:4] inf.data_no_valid;
endsequence

sequence seq_input_2;
    (inf.sel_action_valid && inf.D.d_act[0] == Restock) 
    ##[1:4] inf.date_valid ##[1:4] inf.data_no_valid ##[1:4] inf.restock_valid ##[1:4] inf.restock_valid
    ##[1:4] inf.restock_valid ##[1:4] inf.restock_valid ##[1:4] inf.restock_valid;
endsequence

sequence seq_input_3;
    (inf.sel_action_valid && inf.D.d_act[0] == Hire_Staff) 
    ##[1:4] inf.staff_valid ##[1:4] inf.date_valid ##[1:4] inf.data_no_valid;
endsequence

sequence seq_input_4;
    (inf.sel_action_valid && inf.D.d_act[0] == Pay_Day) 
    ##[1:4] inf.date_valid ##[1:4] inf.data_no_valid;
endsequence

sequence seq_input_5;
    (inf.sel_action_valid && inf.D.d_act[0] == Check_Valid_Date) 
    ##[1:4] inf.date_valid ##[1:4] inf.data_no_valid;
endsequence

sequence seq_input;
    seq_input_1 or seq_input_2 or seq_input_3 or seq_input_4 or seq_input_5;
endsequence

wire [2:0] num_valid = (inf.sel_action_valid + inf.type_valid + inf.mode_valid
     + inf.date_valid + inf.staff_valid + inf.data_no_valid + inf.restock_valid);

spec_1: assert property (@(inf.rst_n) !inf.rst_n |-> |{inf.out_valid, inf.warn_msg, inf.complete,
        inf.AR_VALID, inf.AR_ADDR, inf.R_READY, inf.AW_VALID, inf.AW_ADDR, inf.W_VALID, inf.W_DATA, inf.B_READY} === 0) 
        else $fatal(0, "Assertion 1 is violated");

spec_2: assert property (@(negedge clk) seq_input |-> ##[1:1000] inf.out_valid)
        else $fatal(0, "Assertion 2 is violated");

spec_3: assert property (@(negedge clk) (inf.complete === 1) |-> (inf.warn_msg == No_Warn))
        else $fatal(0, "Assertion 3 is violated");

spec_4: assert property (@(posedge clk) inf.sel_action_valid |-> seq_input) 
        else $fatal(0, "Assertion 4 is violated");

spec_5: assert property (@(posedge clk) (num_valid <= 1))
        else $fatal(0, "Assertion 5 is violated");
        
//in_out_overlapped: assert property (@(negedge clk) not (inf.out_valid within seq_input))
in_out_overlapped: assert property (@(negedge clk) inf.sel_action_valid |-> (!inf.out_valid throughout seq_input))
        else $fatal(0, "Output valid asserted during input sequence");

spec_6: assert property (@(negedge clk) inf.out_valid |=> (!inf.out_valid until inf.sel_action_valid))
        else $fatal(0, "Assertion 6 is violated");

spec_7: assert property (@(posedge clk) inf.out_valid |-> ##[1:4] inf.sel_action_valid)
        else $fatal(0, "Assertion 7 is violated");

spec_8: assert property (@(posedge clk) inf.date_valid |-> 
        ((inf.D.d_date[0].M inside {1, 3, 5, 7, 8, 10, 12}) && (inf.D.d_date[0].D inside {[1 : 31]}) ||
         (inf.D.d_date[0].M inside {4, 6, 9, 11})           && (inf.D.d_date[0].D inside {[1 : 30]}) ||
         (inf.D.d_date[0].M == 2)                           && (inf.D.d_date[0].D inside {[1 : 28]})))
        else $fatal(0, "Assertion 8 is violated");

spec_9: assert property (@(negedge clk) !((inf.AR_VALID === 1) && (inf.AW_VALID === 1)))
        else $fatal(0, "Assertion 9 is violated");

// Input check
limit_restock: assert property (@(posedge clk) inf.restock_valid |-> (inf.D.d_stock[0] < 2048))
        else $fatal(0, "Restock amount out of range");

limit_staff: assert property (@(posedge clk) inf.staff_valid |-> (inf.D.d_staff[0] inside {[1 : 31]}))
        else $fatal(0, "Staff amount out of range");

// AXI
stable_ar: assert property (@(negedge clk) (inf.AR_VALID && !inf.AR_READY) |=> $stable({inf.AR_VALID, inf.AR_ADDR}))
        else $fatal(0, "AR signals should be stable until handshake");

stable_aw: assert property (@(negedge clk) (inf.AW_VALID && !inf.AW_READY) |=> $stable({inf.AW_VALID, inf.AW_ADDR}))
        else $fatal(0, "AW signals should be stable until handshake");

stable_w: assert property (@(negedge clk) (inf.W_VALID && !inf.W_READY) |=> $stable({inf.W_VALID, inf.W_DATA}))
        else $fatal(0, "W signals should be stable until handshake");

// guys he might just have slow internet with ping > 300 cycles
//
//timeout_r: assert property (@(negedge clk) inf.R_VALID |-> ##[0:300] inf.R_READY)
//        else $fatal(0, "R_READY should be asserted in 300 cycles after R_VALID asserted");
//
//timeout_b: assert property (@(negedge clk) inf.B_VALID |-> ##[0:300] inf.B_READY)
//        else $fatal(0, "B_READY should be asserted in 300 cycles after B_VALID asserted");

range_ar: assert property (@(negedge clk) inf.AR_VALID |-> (inf.AR_ADDR inside { [65536:65536+16*128-8]}))
        else $fatal(0, "AR ADDR out of range");

range_aw: assert property (@(negedge clk) inf.AW_VALID |-> (inf.AW_ADDR inside { [65536:65536+16*128-8]}))
        else $fatal(0, "AW ADDR out of range");

endmodule