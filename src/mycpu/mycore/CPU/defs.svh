`include "./defs/inst_def.svh"
`include "./defs/decode_def.svh"
`include "./defs/excp_def.svh"
`include "./defs/csr.svh"

`define     START_PC            32'h1c00_0000
`define     IMEM_MIN            32'h0000_0000
`define     IMEM_MAX            32'hFFFF_FFFF
`define     DMEM_MIN            32'h0000_0000
`define     DMEM_MAX            32'hFFFF_FFFF

`define     X                   4
`define     Y                   31