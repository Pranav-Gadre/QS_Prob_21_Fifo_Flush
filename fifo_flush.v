module fifo_flush (
  input   wire         clk,
  input   wire         reset,

  input   wire         fifo_wr_valid_i,
  input   wire [3:0]   fifo_wr_data_i,

  output  wire         fifo_data_avail_o,
  input   wire         fifo_rd_valid_i,
  output  wire [31:0]  fifo_rd_data_o,

  input   wire         fifo_flush_i,
  output  wire         fifo_flush_done_o,

  output  wire         fifo_empty_o,
  output  wire         fifo_full_o
);

  // Write your logic here
  parameter C   = 4'b1100;
  
  integer i;
  reg  [31:0] mem [0:3];
  reg  [31:0] rd_data;
  reg  [31:0] rd_data_store;
  reg  [31:0] flush_data;
  reg  [4:0]  col_count;
  reg  [4:0]  flush_cnt;
  
  reg  [1:0]  rd_count;
  reg  [4:0]  usedw;
  reg  [4:0]  usedw_snapshot;
  reg         full;
  reg         empty;
  reg         flush_d;
  reg         singular_flush_r;
  wire        singular_flush;
  wire        fifo_flush_i_fedge;
  wire        fifo_flush_i_redge;
  wire        row_align_detect;
  wire [4:0]  usedw_at_flush;
  wire [1:0]  row_count;
  
  assign fifo_full_o       = full;
  assign fifo_empty_o      = empty;
  assign fifo_data_avail_o = (usedw >= 7) ? 1 : (fifo_flush_i) ? flush_d : 0;
//assign fifo_flush_done_o = fifo_wr_valid_i ? fifo_data_avail_o & fifo_rd_valid_i & fifo_flush_i : fifo_data_avail_o & fifo_rd_valid_i & fifo_flush_i & (usedw <= 8);
  assign fifo_flush_done_o = fifo_data_avail_o & fifo_rd_valid_i & fifo_flush_i & (usedw <= 8);
  assign fifo_rd_data_o    = rd_data;
  
  assign fifo_flush_i_fedge =  flush_d & (~fifo_flush_i);
  assign fifo_flush_i_redge = ~flush_d & fifo_flush_i;
  assign usedw_at_flush     = (fifo_flush_i_redge) ? usedw : usedw_snapshot;
  assign row_align_detect   = (usedw_at_flush == 7 | usedw_at_flush == 8 | usedw_at_flush == 15 | usedw_at_flush == 16 | usedw_at_flush == 23 | usedw_at_flush == 24 | usedw_at_flush == 31);
  assign row_count          =  col_count[4:3];
  // rd_count == col_count[4:3] means that rd_count has incremented upto the last write count, so should stop.
  //                           Set condition                                   Reset condition                                       Retention of previous.
  assign singular_flush     = (fifo_flush_i_redge & (~fifo_wr_valid_i)) ? 1 : (fifo_wr_valid_i | (rd_count == col_count[4:3])) ? 0 : singular_flush_r;
  
  always @ (posedge clk or posedge reset) begin 
    if (reset) begin 
      flush_data <= 32'd0;
      for (i = 0; i <= 3; i = i+1) begin 
        mem[i] <= 32'd0;
      end 
    end else begin 
      if (fifo_flush_i_fedge) begin 
      // theoretically flush_cnt should be less than 7.
      // Now that col_count is 5 bits (earlier 3 bits) will this line below work?
	  // Multiply the flush count by 2 (shift left), and divide the flush data by that amount (shift right).
        flush_data <= (flush_data >> ((flush_cnt + 1) << 2));
      end else if (fifo_wr_valid_i) begin 
        case(col_count[2:0])
        3'b000 : flush_data <= {flush_data[31:4], fifo_wr_data_i}; 
        3'b001 : flush_data <= {flush_data[31:8], fifo_wr_data_i, flush_data[3:0]}; 
        3'b010 : flush_data <= {flush_data[31:12], fifo_wr_data_i, flush_data[7:0]};
        3'b011 : flush_data <= {flush_data[31:16], fifo_wr_data_i, flush_data[11:0]};
        3'b100 : flush_data <= {flush_data[31:20], fifo_wr_data_i, flush_data[15:0]};
        3'b101 : flush_data <= {flush_data[31:24], fifo_wr_data_i, flush_data[19:0]};
        3'b110 : flush_data <= {flush_data[31:28], fifo_wr_data_i, flush_data[23:0]};
        3'b111 : flush_data <= {fifo_wr_data_i, flush_data[27:0]};
        endcase
      end 
      // separate IF
      if (fifo_wr_valid_i) begin 
        // FIFO Write Block    
        case(row_count)
        2'b00: begin 
          case(col_count[2:0])
          3'b000 : mem[row_count] <= {mem[row_count][31:4], fifo_wr_data_i}; 
          3'b001 : mem[row_count] <= {mem[row_count][31:8], fifo_wr_data_i, mem[row_count][3:0]}; 
          3'b010 : mem[row_count] <= {mem[row_count][31:12], fifo_wr_data_i, mem[row_count][7:0]};
          3'b011 : mem[row_count] <= {mem[row_count][31:16], fifo_wr_data_i, mem[row_count][11:0]};
          3'b100 : mem[row_count] <= {mem[row_count][31:20], fifo_wr_data_i, mem[row_count][15:0]};
          3'b101 : mem[row_count] <= {mem[row_count][31:24], fifo_wr_data_i, mem[row_count][19:0]};
          3'b110 : mem[row_count] <= {mem[row_count][31:28], fifo_wr_data_i, mem[row_count][23:0]};
          3'b111 : mem[row_count] <= {fifo_wr_data_i, mem[row_count][27:0]};
          endcase
        end 
        2'b01: begin 
          case(col_count[2:0])
          3'b000 : mem[row_count] <= {mem[row_count][31:4], fifo_wr_data_i}; 
          3'b001 : mem[row_count] <= {mem[row_count][31:8], fifo_wr_data_i, mem[row_count][3:0]}; 
          3'b010 : mem[row_count] <= {mem[row_count][31:12], fifo_wr_data_i, mem[row_count][7:0]};
          3'b011 : mem[row_count] <= {mem[row_count][31:16], fifo_wr_data_i, mem[row_count][11:0]};
          3'b100 : mem[row_count] <= {mem[row_count][31:20], fifo_wr_data_i, mem[row_count][15:0]};
          3'b101 : mem[row_count] <= {mem[row_count][31:24], fifo_wr_data_i, mem[row_count][19:0]};
          3'b110 : mem[row_count] <= {mem[row_count][31:28], fifo_wr_data_i, mem[row_count][23:0]};
          3'b111 : mem[row_count] <= {fifo_wr_data_i, mem[row_count][27:0]};
          endcase
        end 
        2'b10: begin 
          case(col_count[2:0])
          3'b000 : mem[row_count] <= {mem[row_count][31:4], fifo_wr_data_i}; 
          3'b001 : mem[row_count] <= {mem[row_count][31:8], fifo_wr_data_i, mem[row_count][3:0]}; 
          3'b010 : mem[row_count] <= {mem[row_count][31:12], fifo_wr_data_i, mem[row_count][7:0]};
          3'b011 : mem[row_count] <= {mem[row_count][31:16], fifo_wr_data_i, mem[row_count][11:0]};
          3'b100 : mem[row_count] <= {mem[row_count][31:20], fifo_wr_data_i, mem[row_count][15:0]};
          3'b101 : mem[row_count] <= {mem[row_count][31:24], fifo_wr_data_i, mem[row_count][19:0]};
          3'b110 : mem[row_count] <= {mem[row_count][31:28], fifo_wr_data_i, mem[row_count][23:0]};
          3'b111 : mem[row_count] <= {fifo_wr_data_i, mem[row_count][27:0]};
          endcase
        end 
        2'b11: begin 
          case(col_count[2:0])
          3'b000 : mem[row_count] <= {mem[row_count][31:4], fifo_wr_data_i}; 
          3'b001 : mem[row_count] <= {mem[row_count][31:8], fifo_wr_data_i, mem[row_count][3:0]}; 
          3'b010 : mem[row_count] <= {mem[row_count][31:12], fifo_wr_data_i, mem[row_count][7:0]};
          3'b011 : mem[row_count] <= {mem[row_count][31:16], fifo_wr_data_i, mem[row_count][11:0]};
          3'b100 : mem[row_count] <= {mem[row_count][31:20], fifo_wr_data_i, mem[row_count][15:0]};
          3'b101 : mem[row_count] <= {mem[row_count][31:24], fifo_wr_data_i, mem[row_count][19:0]};
          3'b110 : mem[row_count] <= {mem[row_count][31:28], fifo_wr_data_i, mem[row_count][23:0]};
          3'b111 : mem[row_count] <= {fifo_wr_data_i, mem[row_count][27:0]};
          endcase
        end 
        endcase
      end else begin 
        mem[row_count] <= mem[row_count];
      end 
    // END of FIFO Write Block 
    end 
  end 
  
  always @ * begin 
    if (reset) begin 
      rd_data  = 32'd0;
    end else begin 
      // separate IF 
      // This works if flush is HIGH only for 1 cycle.
      if (fifo_flush_i & (~row_align_detect))  
        case(flush_cnt[2:0]) 
    //  3'b000 : rd_data = {C, C, C, C, C, C, C, flush_data[3:0]};
    //  3'b001 : rd_data = {C, C, C, C, C, C, flush_data[7:0]};
    //  3'b010 : rd_data = {C, C, C, C, C, flush_data[11:0]};
    //  3'b011 : rd_data = {C, C, C, C, flush_data[15:0]};
    //  3'b100 : rd_data = {C, C, C, flush_data[19:0]};
    //  3'b101 : rd_data = {C, C, flush_data[23:0]};
    //  3'b110 : rd_data = {C, flush_data[27:0]}; 
    //  3'b111 : rd_data =  flush_data[31:0];
        3'b001 : rd_data = {C, C, C, C, C, C, C, flush_data[3:0]};
        3'b010 : rd_data = {C, C, C, C, C, C, flush_data[7:0]};
        3'b011 : rd_data = {C, C, C, C, C, flush_data[11:0]};
        3'b100 : rd_data = {C, C, C, C, flush_data[15:0]};
        3'b101 : rd_data = {C, C, C, flush_data[19:0]};
        3'b110 : rd_data = {C, C, flush_data[23:0]};
        3'b111 : rd_data = {C, flush_data[27:0]}; 
        3'b000 : rd_data =  flush_data[31:0];
        endcase
	  else if (fifo_rd_valid_i | singular_flush)
        rd_data = mem[rd_count];
      else 
        rd_data = rd_data_store;
    end 
  end 
  
  always @ * begin 
    if (reset) begin 
      full             = 0;
      empty            = 1;
    end else begin 
      // separate IF  
    //if (usedw == 2'b11 & col_count > 3'b110)
      if (usedw == 31)
        full = 1;
      else
        full = 0;
      // separate IF   
    //if (usedw == 2'b00 & ((~|col_count) | fifo_rd_valid_i))
      if (usedw == 0)
        empty = 1;
      else 
        empty = 0;
      
    end 
  end 
  
  always @ (posedge clk or posedge reset) begin 
    if (reset) begin 
      col_count      <= 5'd0;
      flush_cnt      <= 5'd0; 
      flush_d        <= 1'd0;
      rd_count       <= 2'd0;
      usedw          <= 5'd0;
      usedw_snapshot <= 5'd0;
	  rd_data_store  <= 32'd0;
	  singular_flush_r <= 1'd0;
    end else begin 
	  singular_flush_r <= singular_flush;	
      rd_data_store  <= rd_data;
	  flush_d     <= fifo_flush_i;
      usedw_snapshot <= (fifo_flush_i_redge) ? usedw : usedw_snapshot;
      // This may not work as the col_count goes to next row.
      if (fifo_flush_i_redge) 
	    if (col_count == 7)
		  flush_cnt <= col_count - 1 - flush_cnt;
		else if (col_count == 8)
		  flush_cnt <= col_count - 2 - flush_cnt;
		else 
          flush_cnt <= col_count - flush_cnt;
      else
        flush_cnt <= flush_cnt;
      // separate IF   
      // usedw <= (usedw[2:0] != 7) ? usedw - 8 : usedw - 7;
	  
	  if (fifo_wr_valid_i & ~full & fifo_flush_i_redge & (usedw < 7))
	    usedw <= 1;
      else if (fifo_wr_valid_i & ~full)
        usedw <= usedw + 1;
	  else if (fifo_rd_valid_i & ~empty & ~fifo_flush_i & ~fifo_wr_valid_i)
        usedw <= (usedw != 7) ? usedw - 8 : usedw - 7;
      else if (fifo_rd_valid_i & fifo_flush_i & (row_align_detect))
		usedw <= (usedw != 7) ? usedw - 8 : usedw - 7;
      else if (fifo_rd_valid_i & fifo_flush_i & usedw > 7 & (~row_align_detect) & (~empty))
        usedw <= usedw - {2'b0, usedw[2:0]};
      else if (fifo_rd_valid_i & fifo_flush_i & usedw < 7 & (~empty))
    //  usedw <= usedw - usedw[2:0];
        usedw <= 0;
	//else if (fifo_rd_valid_i & fifo_flush_i & (~row_align_detect))
	//	usedw <= usedw - usedw_at_flush;
      else 
        usedw <= usedw;
      // separate IF   
      if ((fifo_rd_valid_i | (singular_flush & fifo_rd_valid_i))  & (~empty))
        rd_count   <= (&rd_count) ? 0: rd_count + 1;
      else 
        rd_count   <= rd_count;
      // separate IF   
	  if (fifo_wr_valid_i & (~full)) 
      // if count is 7, reset it.
      // I think I need block assignment here. 
        col_count  <= col_count + 1; 
      else 
        col_count  <= col_count;
      //separate IF 
    end 
  end 


endmodule
