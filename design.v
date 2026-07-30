module top_module #(
    parameter ONE_SEC_LIMIT = 24'd100_000_000
)
  (
    input wire clk,
    input wire reset,
    input wire btn_L,     // Lewo
    input wire btn_R,     // Prawo
    input wire btn_U,     // Góra
    input wire btn_D,     // Dół
    input wire btn_Start, // Start / Accept
    output reg [7:0] an,  // Anody (wybór wyświetlacza)
    output reg [6:0] seg  // Segmenty
);

    // ----------------------------------------------------------------
    // 1. Rejestry systemowe i mapowanie wyświetlacza
    // ----------------------------------------------------------------
    // Kursor: 0(Slot 8), 1(Slot 7), 2(Slot 6), 3(Slot 5), 4(Slot 4)
    // Przykładowe rozmieszczenie slotów cyfr wyświetlacza: 1 2 3 4 | 5 6 7 8 - lewa strona zajęta na animację, prawa na minutnik

    reg [2:0] cursor;       
    reg [3:0] timer [3:0];  // timer[0]=Slot 8, timer[1]=Slot 7, timer[2]=Slot 6, timer[3]=Slot 5
    reg [1:0] wash_mode;    
    reg is_running;         
    reg end_mode;           // Flaga animacji końcowej (blokuje resztę)
    
    reg [15:0] refresh_counter; 
    reg [23:0] one_sec_counter; 
    reg [21:0] blink_counter;   

    reg [4:0] anim_counter; 
    reg [2:0] anim_frame;   // Klatka animacji (0-7)

    // ----------------------------------------------------------------
    // 2. Detekcja zboczy przycisków
    // ----------------------------------------------------------------

    reg [4:0] btn_r1, btn_r2;
    wire [4:0] btn_edge;
    
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            btn_r1 <= 5'b0; btn_r2 <= 5'b0;
        end else begin
            btn_r1 <= {btn_L, btn_R, btn_U, btn_D, btn_Start};
            btn_r2 <= btn_r1;
        end
    end
    assign btn_edge = btn_r1 & ~btn_r2;

    // ----------------------------------------------------------------
    // 3. Logika buttonów i kontrola stanów
    // ----------------------------------------------------------------

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            cursor <= 3'd0;
            timer[0] <= 4'd0; timer[1] <= 4'd0; timer[2] <= 4'd0; timer[3] <= 4'd0;
            wash_mode <= 2'b0;
            is_running <= 1'b0;
            end_mode <= 1'b0;
            one_sec_counter <= 24'b0;
            refresh_counter <= 16'b0;
            blink_counter <= 22'b0;
            anim_counter <= 5'b0;
            anim_frame <= 3'b0;
        end else begin
            
            refresh_counter <= refresh_counter + 1'b1;
            blink_counter <= blink_counter + 1'b1;

            // Generator klatek animacji (działa asynchronicznie lub w trybie end_mode)
            if (is_running || end_mode) begin
                if (anim_counter >= 5'd10) begin // Przyspieszona zmiana klatek do symulacji
                    anim_counter <= 5'b0;
                    anim_frame <= anim_frame + 1'b1;
                end else begin
                    anim_counter <= anim_counter + 1'b1;
                end
            end else begin
                anim_counter <= 5'b0;
                anim_frame <= 3'b0;
            end

            // Start urządzenia (tylko gdy nie ma stanu end_mode)
            if (btn_edge[0] && !end_mode) begin
                is_running <= ~is_running;
            end

            // Menu konfiguracyjne (działa na pauzie i przed końcem pracy)
            if (!is_running && !end_mode) begin
                // Ruch w Lewo: 8 -> 7 -> 6 -> 5 -> 4 -> 8
                if (btn_edge[4]) begin 
                    cursor <= (cursor == 3'd4) ? 3'd0 : cursor + 1'b1;
                end
                // Ruch w Prawo: 8 -> 4 -> 5 -> 6 -> 7 -> 8
                if (btn_edge[3]) begin 
                    cursor <= (cursor == 3'd0) ? 3'd4 : cursor - 1'b1;
                end

                // Zmiana Wartości w Górę (btn_U)
                if (btn_edge[2]) begin 
                    if (cursor == 3'd4) begin
                        wash_mode <= wash_mode + 1'b1;
                    end else if (cursor == 3'd1) begin // Slot 7: Blokada do 5
                        timer[1] <= (timer[1] == 4'd5) ? 4'd0 : timer[1] + 1'b1;
                    end else begin                      // Sloty 8, 6, 5: Blokada do 9
                        timer[cursor] <= (timer[cursor] == 4'd9) ? 4'd0 : timer[cursor] + 1'b1;
                    end
                end
                
                // Zmiana Wartości w Dół (btn_D)
                if (btn_edge[1]) begin 
                    if (cursor == 3'd4) begin
                        wash_mode <= wash_mode - 1'b1;
                    end else if (cursor == 3'd1) begin // Slot 7: Blokada do 5
                        timer[1] <= (timer[1] == 4'd0) ? 4'd5 : timer[1] - 1'b1;
                    end else begin                      // Sloty 8, 6, 5: Blokada do 9
                        timer[cursor] <= (timer[cursor] == 4'd0) ? 4'd9 : timer[cursor] - 1'b1;
                    end
                end
            end
            
            // Odliczanie czasu prania
            if (is_running && !end_mode) begin
                if (one_sec_counter >= ONE_SEC_LIMIT) begin 
                  
                    one_sec_counter <= 24'b0;
                    
                    if (timer[3] > 0) timer[3] <= timer[3] - 1'b1;
                    else if (timer[2] > 0) begin timer[3] <= 4'd9; timer[2] <= timer[2] - 1'b1; end
                    else if (timer[1] > 0) begin timer[3] <= 4'd9; timer[2] <= 4'd9; timer[1] <= timer[1] - 1'b1; end
                    else if (timer[0] > 0) begin timer[3] <= 4'd9; timer[2] <= 4'd9; timer[1] <= 4'd5; timer[0] <= timer[0] - 1'b1; end
                    else begin
                        is_running <= 1'b0;
                        end_mode <= 1'b1; // Aktywacja zabójcy procesów - weżyk!
                    end
                end else begin
                    one_sec_counter <= one_sec_counter + 1'b1;
                end
            end
        end
    end

    // ----------------------------------------------------------------
    // 4. Multipleksowanie wyświetlacza
    // ----------------------------------------------------------------

    wire [2:0] digit_select = refresh_counter[15:13]; 
    reg [3:0] raw_digit;
    reg is_drawing;
    reg should_blink;

    always @(*) begin
        is_drawing = 1'b0;
        should_blink = 1'b0;
        raw_digit = 4'd0;
        an = 8'b1111_1111; 
        
        case(digit_select)
            3'd0: begin an = 8'b1111_1110; raw_digit = timer[3]; should_blink = (cursor == 3'd3); end // Slot 5
            3'd1: begin an = 8'b1111_1101; raw_digit = timer[2]; should_blink = (cursor == 3'd2); end // Slot 6
            3'd2: begin an = 8'b1111_1011; raw_digit = timer[1]; should_blink = (cursor == 3'd1); end // Slot 7
            3'd3: begin an = 8'b1111_0111; raw_digit = timer[0]; should_blink = (cursor == 3'd0); end // Slot 8
            
            // Grafiki trybów
            3'd4: begin an = 8'b1110_1111; is_drawing = 1'b1; end
            3'd5: begin an = 8'b1101_1111; is_drawing = 1'b1; end
            3'd6: begin an = 8'b1011_1111; is_drawing = 1'b1; end
            3'd7: begin an = 8'b0111_1111; is_drawing = 1'b1; end
        endcase
    end

    // ----------------------------------------------------------------
    // 5. Dekoder 7-segmentowy z asynchroniczną animacją zakończenia
    // ----------------------------------------------------------------

    always @(*) begin
        if (end_mode) begin
            // WĘŻYK ANULUJĄCY WSZYSTKO (Biega po wszystkich 8 pozycjach)
            if (digit_select == anim_frame) begin
                seg = 7'b0111111; // Świeci tylko środkowa kreska (G) przekazywana z anody do anody
            end else begin
                seg = 7'b1111111; // Reszta wygaszona
            end
        end 
        else if (should_blink && blink_counter[21] && !is_running) begin
            seg = 7'b1111111; // Miganie wybranego slotu cyfry czasu
        end 
        else if (!is_drawing) begin
            case(raw_digit)
                4'h0: seg = 7'b0000001; 4'h1: seg = 7'b1001111;
                4'h2: seg = 7'b0010010; 4'h3: seg = 7'b0000110;
                4'h4: seg = 7'b1001100; 4'h5: seg = 7'b0100100;
                4'h6: seg = 7'b0100000; 4'h7: seg = 7'b0001111;
                4'h8: seg = 7'b0000000; 4'h9: seg = 7'b0000100;
                default: seg = 7'b1111111;
            endcase
        end 
        else begin
            // Animacja trybu pralki (asynchroniczna)
            case(wash_mode)
                2'b00: begin // Pranie
                    case(anim_frame)
                        3'd0: seg = 7'b1111110; 3'd1: seg = 7'b1111101; 
                        3'd2: seg = 7'b0111111; 3'd3: seg = 7'b1101111;
                        3'd4: seg = 7'b1110111; 3'd5: seg = 7'b1111011; 
                        3'd6: seg = 7'b0111111; 3'd7: seg = 7'b1011111;
                    endcase
                end
                2'b01: begin // Płukanie
                    case(anim_frame[1:0])
                        2'd0: seg = 7'b1001100; 2'd1: seg = 7'b0111111;
                        2'd2: seg = 7'b1110011; 2'd3: seg = 7'b1000001;
                    endcase
                end
                2'b10: begin // Wirowanie
                    case(anim_frame)
                        3'd0: seg = 7'b1111110; 3'd1: seg = 7'b1111101;
                        3'd2: seg = 7'b1111011; 3'd3: seg = 7'b1110111;
                        3'd4: seg = 7'b1101111; 3'd5: seg = 7'b1011111;
                        default: seg = 7'b1111110;
                    endcase
                end
                2'b11: begin // Suszenie
                    case(anim_frame[1:0])
                        2'd0: seg = 7'b1110111; 2'd1: seg = 7'b1000111;
                        2'd2: seg = 7'b1110111; 2'd3: seg = 7'b1110001;
                    endcase
                end
            endcase
        end
    end
endmodule
