// UART Command Protocol
// Host sends 1 command byte, then payload
//
// CMD_SET_FILTER  0x01  + 1 byte filter_sel (0-5)
// CMD_SET_THRESH  0x02  + 1 byte threshold
// CMD_SET_BRIGHT  0x03  + 1 byte contrast (Q4.4) + 1 byte brightness (signed)
// CMD_FRAME_START 0x10  + 2 bytes width_hi, width_lo + 2 bytes height_hi, height_lo
//                        then width*height pixel bytes follow
// CMD_GET_HIST    0x20  -> FPGA streams 256*3 bytes (20-bit per bin, big-endian)
// CMD_GET_PERF    0x21  -> FPGA streams 12 bytes: cycles(4) + px_in(4) + px_out(4)
// CMD_SET_MORPH   0x04  + 1 byte: 0=off 1=erode 2=dilate 3=open 4=close
// CMD_SET_HEQ     0x05  + 256 bytes LUT
// CMD_DIFF_MODE   0x06  + 1 byte: 0=off 1=on + 1 byte diff_thresh
//
// FPGA response for a frame:
//   0xAA (frame start marker)
//   width*height processed bytes
//   0x55 (frame end marker)
//   4 bytes motion_flag(1) + reserved(3)
