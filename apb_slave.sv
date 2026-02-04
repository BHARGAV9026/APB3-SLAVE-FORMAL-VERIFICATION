`include "define.sv"
module apb_slave (
                  input bit PCLK,PRESETn,
                  input bit PENABLE,PWRITE,
                  input bit PSELx,
                  input bit[`ADDR_WIDTH-1:0]PADDR,
                  input bit[`DATA_WIDTH-1:0]PWDATA,
                  output bit PREADY,PSLVERR,
                  output bit[`DATA_WIDTH-1:0]PRDATA);
 
bit [`DATA_WIDTH-1:0]memory[`MEM_DEPTH-1:0];
bit [$clog2(`MAX_WAIT+1)-1:0] CNT;

wire invalid_addr;
assign invalid_addr = (PADDR > `MEM_DEPTH-1);

always@(posedge PCLK or negedge PRESETn) begin
   if(!PRESETn) begin
     PSLVERR<=0;
     PREADY <=0;
     PRDATA <=0;
     CNT <=0;
   end
 
  else
    begin
       
      if(PSELx && PENABLE) begin
       if(CNT == (`MAX_WAIT))
        begin
           // if(!PWRITE && PENABLE) 
            if(!PWRITE)
             begin
               if(!invalid_addr)
                  begin
                    PREADY <=1;
                    PSLVERR <=0;
                    PRDATA <=memory[PADDR];
                    CNT <=0;
                   end
               else  
                   begin
                     PREADY<=1;
                     PSLVERR<=1;
                     CNT <= 0;
                   end
             end
          // if(PWRITE && PENABLE)
          else
            begin
                PREADY <=1;
                PSLVERR <= 0;
                memory[PADDR]<=PWDATA;
                CNT <=0;
             end
       end

    else
     begin
       PREADY <=0;
       CNT <= CNT+1;
     end

   end
 end
end
endmodule

