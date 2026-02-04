`default_nettype none
`include "define.sv"
module fv_apb_slave
(
    // DUV interface
    input logic                   PCLK,           // Input
    input logic                   PRESETn,        // Input

    input logic                   PSLVERR,        // Output
    input logic[`DATA_WIDTH-1:0]  PRDATA,         // Output
    input logic                   PREADY,         // Output

    input logic                   PENABLE,        //Input      
    input logic                   PWRITE,         //Input   
    input logic                   PSELx,          //Input   
    input logic[`ADDR_WIDTH-1:0]  PADDR,          //Input   
    input logic[`DATA_WIDTH-1:0]  PWDATA          //Input   
    );



    // Define default clock for every property
    default clocking default_clk @(posedge PCLK); endclocking

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

////////////////////////////////////// ASSUMPTIONS (to assume APB Master behavior that used by APB SLAVE)/////////////////////////////////////////////////////////
  
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

     logic penable_flag;

      always @(posedge PCLK or negedge PRESETn)
	if(!PRESETn)
		penable_flag<=0;
        else begin
         	if(PSELx && !PENABLE) 
			penable_flag<=1;

		if(PSELx && PENABLE && PREADY)
		        penable_flag<=0;
             end 



    logic pselx_flag;

      always @(posedge PCLK or negedge PRESETn)
	if(!PRESETn)
		pselx_flag<=0;
        else begin
         	if(!PSELx && !PENABLE) 
			pselx_flag<=1;

		if(PSELx && !PENABLE && PREADY)
		        pselx_flag<=0;
             end 


      //peanble_without_pselx: assume property(PSELx |-> ##1 PENABLE);

      //setup_to_acess: assume property(p1);

      penable_stable: assume property( PENABLE |-> penable_flag);
      pselx_stable : assume property(PSELx |-> pselx_flag);


       property p2;
           disable iff(!PRESETn)
                PENABLE && PSELx && !PREADY
            |->
             ##1 $stable(PADDR) 
              && $stable(PWRITE) 
              && $stable(PWDATA)
      ;endproperty
      stable_in_access: assume property(p2);


      property p21;
          disable iff(!PRESETn)
             PSELx && !PENABLE
           |->
              ##1 $stable(PADDR) 
               && $stable(PWRITE)
               && $stable(PWDATA)
      ;endproperty
       stable_from_setup_to_aaccess: assume property(p21);


         property p3;
            disable iff(!PRESETn)
               PENABLE && PSELx && !PREADY
             |->
               ##1 $stable(PSELx)
               ##0 $stable(PENABLE) 
         ;endproperty

        selx_enable_stable: assume property(p3);


         property p4;
           disable iff(!PRESETn)
             PREADY && PSELx && PENABLE
            |->
              ##1 !PENABLE
         ;endproperty

         PENABLE_zero: assume property(p4);

          property p5;
            disable iff(!PRESETn)
              PREADY && PSLVERR
               |->
              ##1 !PSELx
          ;endproperty

          PSLVERR_1: assume property(p5);


////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

////////////////////////////////// ASSERTIONS/CHECKERS ( to check/verify the behavior of the APB SLAVE) ////////////////////////////////////////////////////////

////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

sequence idle;
    !PSELx && !PENABLE;
 endsequence

sequence setup;
    PSELx && !PENABLE;
 endsequence

sequence access;
    PSELx && PENABLE;
 endsequence


//=============================== verify reset ================================================//
property reset_check;
    !PRESETn |-> ##0 PREADY==1'b0
                 ##0 PSLVERR==1'b0
                 ##0 PRDATA ==32'h0
;endproperty

AST_RESET_CHECK:assert property(reset_check);



//================================ verify PSLVERR ================================================//

property verify_pslverr_high;
    disable iff(!PRESETn)
        PSELx ##0 PENABLE ##0 !PWRITE ##0 (PADDR > `MEM_DEPTH-1) ##0 PREADY |-> ##0 PSLVERR
;endproperty

AST_PSLVERR_CHECK_HIGH:assert property(verify_pslverr_high);


property verify_pslverr_low;
    disable iff(!PRESETn)
        PSELx ##0 PENABLE ##0 !PWRITE ##0 (PADDR < `MEM_DEPTH ) ##0 PREADY |-> ##0 !PSLVERR
;endproperty

AST_PSLVERR_CHECK_LOW:assert property(verify_pslverr_low);

//=============================== verify PREADY ==================================================//


property VERIFY_PREADY;
  disable iff(!PRESETn)
       (access ##0 (!PREADY)) |-> ##[0:`MAX_WAIT+1] (PREADY === 1'b1);
//	 (access ##0 (!PREADY)) |-> ##(`MAX_WAIT+1)(PREADY === 1'b1);

endproperty
AST_PREADY_CHECK: assert property(VERIFY_PREADY);


//============================= verify PRDATA ===================================================//

property VERIFY_PRDATA;
  disable iff(!PRESETn)
        (access ##0 (PREADY && !PWRITE) |-> ##0 !$isunknown(PRDATA));
endproperty
AST_VERIFY_PRDATA : assert property(VERIFY_PRDATA);


//============================ Whitebox checkers to verify memory on WRITE and READ operation =============================//
logic[`ADDR_WIDTH-1:0]fv_addr;
ASM_FV_ADDR: assume property( disable iff(!PRESETn) fv_addr inside{[0:`MEM_DEPTH-1]});
ASM_FV_ADDR_STABLE: assume property( access |-> $stable(fv_addr));


/////////////////////////////[ READ OPERATION ]///////////////////////////////////////////

property SLV_PRDATA_EQUALS_MEMORY;

  disable iff(!PRESETn)

      ##0 (PSELx && !PENABLE)
      ##0 (fv_addr == PADDR)
      ##0 (!PWRITE)

      ##1 (PSELx && PENABLE && !PWRITE)
     
     |->
      ##[0:`MAX_WAIT+1] (PREADY && (PRDATA == apb_slave.memory[fv_addr]));
                        
endproperty
AST_PRDATA_CHECK: assert property(SLV_PRDATA_EQUALS_MEMORY);


////////////////////////////[ WRITE OPERATION ]//////////////////////////////////////////////

property SLV_PWDATA_INTO_MEMORY;

  disable iff(!PRESETn)

      ##0 (PSELx && !PENABLE)
      ##0 (fv_addr == PADDR)
      ##0 (PWRITE)

      ##1 (PSELx && PENABLE && PWRITE)

     |->
      ##[0:`MAX_WAIT+1] (PREADY && (PWDATA == apb_slave.memory[fv_addr]));
                        
endproperty
AST_PWDATA_CHECK: assert property(SLV_PWDATA_INTO_MEMORY);



////////////////////////////[ DATA INTEGRITY CHECK using SCOREBOARD ]////////////////////////////////////////////////

logic[`ADDR_WIDTH-1:0]ref_addr;
logic[`DATA_WIDTH-1:0]ref_data;
logic write_done,read_done;
logic write,read;

assign write = (PSELx && PENABLE && PREADY && PWRITE);
assign read = (PSELx && PENABLE && PREADY && !PWRITE && !read_done);
assign read_done= (read && write_done &&(ref_addr==PADDR));

always@(posedge PCLK or negedge PRESETn)
 begin
   if(!PRESETn)
    begin
      write_done <= 0;
    end
  else begin
       if( write && (PADDR <`MEM_DEPTH))begin
          write_done <= 1;
          ref_addr <= PADDR;
          ref_data <= PWDATA;
        end
    end
 end

property data_integrity;
  disable iff(!PRESETn)
      read_done    
     |->
      ##0 (PRDATA == ref_data);

endproperty

AST_DATA_INTEGRITY1:assert property(data_integrity);


endmodule

// Bind assertion module to DUV
bind apb_slave fv_apb_slave fv_apbs_i(.PCLK(PCLK),
	                                .PRESETn(PRESETn),
                                        .PADDR(PADDR),
	                                .PSELx(PSELx),
	                                .PENABLE(PENABLE),
	                        	.PWRITE(PWRITE),
	                        	.PWDATA(PWDATA),
	                        	.PRDATA(PRDATA),
		                        .PREADY(PREADY),
	                        	.PSLVERR(PSLVERR));
	
