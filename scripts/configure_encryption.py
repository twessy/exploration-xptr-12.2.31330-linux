#!/usr/bin/env python3
"""Apply the build-specific local encryption trust setting during EEM."""

import os
import struct
import sys

TC_PUBLIC_KEY = bytes.fromhex("02596f0d0c061a8b30745988fd72c59e29ec367fb0f341f28e0f08d037bafc69")


def main():
    if len(sys.argv) != 3:
        raise SystemExit("usage: configure_encryption.py CLIENT_PID ENCRYPT_KEY_HEX")
    pid = int(sys.argv[1])
    encryption_key = bytes.fromhex(sys.argv[2])
    if len(encryption_key) != 32:
        raise SystemExit("The session encryption key must contain 32 bytes")
    target = int(os.environ.get("EEM_TARGET", "1"))
    mem = os.open(f"/proc/{pid}/mem", os.O_RDWR)

    def read(address, size):
        try:
            return os.pread(mem, size, address)
        except OSError:
            return b""

    def pointer(address):
        data = read(address, 8)
        return struct.unpack("<Q", data)[0] if len(data) == 8 else 0

    addresses = []
    try:
        with open(f"/proc/{pid}/maps") as mappings:
            for line in mappings:
                fields = line.split()
                if len(fields) < 2 or "r" not in fields[1]:
                    continue
                low, high = (int(value, 16) for value in fields[0].split("-"))
                position = low
                carry = b""
                while position < high:
                    block = read(position, min(8 << 20, high - position))
                    if not block:
                        break
                    data = carry + block
                    offset = 0
                    while True:
                        found = data.find(encryption_key, offset)
                        if found < 0:
                            break
                        addresses.append(position - len(carry) + found)
                        offset = found + 1
                    carry = data[-32:]
                    position += len(block)

        patched = 0
        for address in addresses:
            for index in range(5):
                connection = address - (index * 0x148 + 0x271)
                singleton = pointer(connection + 0x748)
                if not 0x10000 < singleton < 0x7FFFFFFFFFFF:
                    continue
                begin = pointer(singleton + 0x28)
                count = pointer(singleton + 0x30)
                if not (0 < count <= 32 and 0x10000 < begin < 0x7FFFFFFFFFFF):
                    continue
                if len(read(begin, 0x28)) != 0x28:
                    continue
                for entry_index in range(count):
                    entry = begin + entry_index * 0x28
                    data = read(entry, 0x28)
                    if len(data) == 0x28 and struct.unpack_from("<I", data)[0] == target:
                        os.pwrite(mem, TC_PUBLIC_KEY, entry + 4)
                        if read(entry + 4, 32) != TC_PUBLIC_KEY:
                            raise RuntimeError("Could not verify the local encryption trust update")
                        patched += 1
        print(f"Updated {patched} local encryption certificate entrie(s) for group {target}", flush=True)
        if not patched:
            raise SystemExit(1)
    finally:
        os.close(mem)


if __name__ == "__main__":
    main()
