`timescale 1ns / 1ps

module tb_top_module;
    reg clk; reg reset;
    reg btn_L; reg btn_R; reg btn_U; reg btn_D; reg btn_Start;
    wire [7:0] an; wire [6:0] seg;

    top_module #(
    .ONE_SEC_LIMIT(24'd40)
    ) uut (
        .clk(clk), .reset(reset),
        .btn_L(btn_L), .btn_R(btn_R), .btn_U(btn_U), .btn_D(btn_D), .btn_Start(btn_Start),
        .an(an), .seg(seg)
    );

    always #5 clk = ~clk; 

    // Zadania pomocnicze imitujące kliknięcia fizyczne
    task click_left; begin btn_L = 1; #20; btn_L = 0; #40; end endtask
    task click_right; begin btn_R = 1; #20; btn_R = 0; #40; end endtask
    task click_up; begin btn_U = 1; #20; btn_U = 0; #40; end endtask
    task click_down; begin btn_D = 1; #20; btn_D = 0; #40; end endtask
    task click_start; begin btn_Start = 1; #20; btn_Start = 0; #40; end endtask

    integer i;

    initial begin
        $dumpfile("dump.vcd"); $dumpvars(0, tb_top_module);
        clk = 0; reset = 1; btn_L = 0; btn_R = 0; btn_U = 0; btn_D = 0; btn_Start = 0;
        #20 reset = 0; #40;

        // Przycisk lewo
        click_left(); // Wejście na 7
        click_left(); // Wejście na 6
        click_left(); // Wejście na 5
        click_left(); // Wejście na 4 (Zniknięcie zaznaczenia)
        click_left(); // Powrót na Slot 8

        // Powrót na slot 7
        click_left();

        // Zapętlone zmienianie zaznaczenia slota
        for(i=0; i<6; i=i+1) begin
            click_right();
        end

        // Zapętlone zmienianie wartości minutnika
        for(i=0; i<10; i=i+1) click_up();
        for(i=0; i<10; i=i+1) click_down();

        // Przycisk góra
        click_up();

        // Przycisk prawo
        click_right();

        // Zapętlone zmienianie trybów
        for(i=0; i<4; i=i+1) click_up();
        for(i=0; i<4; i=i+1) click_down();

        // Przycisk Start/Accept
        click_start();
        
        // Odliczanie i animacja wężyka
        #1200;

        // Przycisk Reset
        reset = 1; #20; reset = 0;

        #200;
        $finish;
    end
endmodule
