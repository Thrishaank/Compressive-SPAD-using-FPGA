#!/usr/bin/env python3
"""
Extract UART bytes from ModelSim simulation transcript.
Converts simulation log into binary file for easy comparison.
"""

import re
import sys

def extract_uart_bytes_from_transcript(transcript_file):
    """
    Parse ModelSim transcript.log or simulation output.
    Looks for UART byte patterns like:
      [UART_RX] Byte 0: 0xXX
      or
      Received byte 0: 0xXX
    """
    uart_bytes = []
    
    patterns = [
        r'\[UART_RX\] Byte \d+: (0x[0-9A-Fa-f]{2})',
        r'Received byte \d+: (0x[0-9A-Fa-f]{2})',
        r'rx_bytes\[\s*(\d+)\]\s*=\s*(0x[0-9A-Fa-f]{2})',
    ]
    
    try:
        with open(transcript_file, 'r', encoding='utf-8', errors='ignore') as f:
            for line in f:
                for pattern in patterns:
                    match = re.search(pattern, line)
                    if match:
                        if len(match.groups()) == 2:
                            # Pattern with index
                            idx = int(match.group(1))
                            hex_val = match.group(2)
                        else:
                            # Pattern without index
                            hex_val = match.group(1)
                        
                        byte_val = int(hex_val, 16)
                        uart_bytes.append(byte_val)
                        break
    except FileNotFoundError:
        print(f"❌ Error: File '{transcript_file}' not found")
        return None
    
    return uart_bytes

def save_uart_bytes(uart_bytes, output_file):
    """Save extracted bytes to binary file."""
    with open(output_file, 'wb') as f:
        f.write(bytes(uart_bytes))
    print(f"✅ Saved {len(uart_bytes)} bytes to '{output_file}'")

def main():
    print("="*60)
    print("UART BYTE EXTRACTOR - ModelSim Simulation")
    print("="*60)
    
    if len(sys.argv) >= 2:
        transcript = sys.argv[1]
        output = sys.argv[2] if len(sys.argv) >= 3 else "uart_captured.bin"
    else:
        print("\nUsage: python extract_uart_from_sim.py <transcript.log> [output.bin]")
        print("\nOr run interactively:")
        transcript = input("Enter simulation transcript/log file: ").strip()
        output = input("Output binary file [uart_captured.bin]: ").strip()
        if not output:
            output = "uart_captured.bin"
    
    print(f"\n📂 Input:  {transcript}")
    print(f"📂 Output: {output}")
    
    # Extract bytes
    print("\nExtracting UART bytes from simulation log...")
    uart_bytes = extract_uart_bytes_from_transcript(transcript)
    
    if uart_bytes is None or len(uart_bytes) == 0:
        print("❌ No UART bytes found in transcript.")
        print("\nMake sure your testbench prints UART bytes in format:")
        print('   $display("[UART_RX] Byte %0d: 0x%02h", idx, byte_val);')
        return
    
    print(f"✅ Extracted {len(uart_bytes)} bytes")
    
    # Show first few bytes
    print("\nFirst 16 bytes:")
    for i in range(min(16, len(uart_bytes))):
        print(f"  Byte {i:3d}: 0x{uart_bytes[i]:02X}")
    
    # Save to file
    save_uart_bytes(uart_bytes, output)
    
    print("\n" + "="*60)
    print("NEXT STEP:")
    print(f"  python compare_sim_output.py {output} histogram.bin")
    print("="*60)

if __name__ == "__main__":
    main()
