// Keccak-512 as submitted to the SHA-3 competition (padding byte 0x01), which is what the
// passwords API indexes by. FIPS 202 SHA3-512 pads with 0x06 and gives different digests.

keccak512 :: (data: string) -> [64] u8 {
    RATE :: 72; // bytes: 1600 - 2 * 512 bits

    state: [25] u64;
    offset := 0;

    for 0..data.count - 1 {
        state[offset / 8] ^= (cast(u64) data[it]) << cast(u64) (8 * (offset % 8));
        offset += 1;

        if offset == RATE {
            keccak_f1600(*state);
            offset = 0;
        }
    }

    state[offset / 8] ^= (cast(u64) 0x01) << cast(u64) (8 * (offset % 8));
    state[(RATE - 1) / 8] ^= cast(u64) 0x8000_0000_0000_0000;
    keccak_f1600(*state);

    digest: [64] u8;
    for 0..63 digest[it] = cast(u8) ((state[it / 8] >> cast(u64) (8 * (it % 8))) & 0xff);

    return digest;
}

// Lowercase hex of the digest (128 characters), in temporary storage.
keccak512_hex :: (data: string) -> string {
    HEX :: "0123456789abcdef";

    digest := keccak512(data);
    builder: String_Builder;
    builder.allocator = temp;

    for digest {
        append(*builder, HEX[it >> 4]);
        append(*builder, HEX[it & 15]);
    }

    return builder_to_string(*builder,, temp);
}

#scope_file

ROUND_CONSTANTS :: u64.[
    0x0000000000000001, 0x0000000000008082, 0x800000000000808a, 0x8000000080008000,
    0x000000000000808b, 0x0000000080000001, 0x8000000080008081, 0x8000000000008009,
    0x000000000000008a, 0x0000000000000088, 0x0000000080008009, 0x000000008000000a,
    0x000000008000808b, 0x800000000000008b, 0x8000000000008089, 0x8000000000008003,
    0x8000000000008002, 0x8000000000000080, 0x000000000000800a, 0x800000008000000a,
    0x8000000080008081, 0x8000000000008080, 0x0000000080000001, 0x8000000080008008,
];

// The rho rotation and pi destination of each step of the walk that starts at lane 1.
ROTATIONS :: int.[1, 3, 6, 10, 15, 21, 28, 36, 45, 55, 2, 14, 27, 41, 56, 8, 25, 43, 62, 18, 39, 61, 20, 44];
LANES :: int.[10, 7, 11, 17, 18, 3, 5, 16, 8, 21, 24, 4, 15, 23, 19, 13, 12, 2, 20, 14, 22, 9, 6, 1];

rotate :: (x: u64, n: int) -> u64 {
    return (x << cast(u64) n) | (x >> cast(u64) (64 - n));
}

keccak_f1600 :: (state: *[25] u64) {
    column: [5] u64;

    for round: ROUND_CONSTANTS {
        // theta
        for x: 0..4 {
            column[x] = state.*[x] ^ state.*[x + 5] ^ state.*[x + 10] ^ state.*[x + 15] ^ state.*[x + 20];
        }

        for x: 0..4 {
            d := column[(x + 4) % 5] ^ rotate(column[(x + 1) % 5], 1);
            for y: 0..4 state.*[y * 5 + x] ^= d;
        }

        // rho and pi
        carried := state.*[1];

        for i: 0..23 {
            lane := LANES[i];
            next := state.*[lane];
            state.*[lane] = rotate(carried, ROTATIONS[i]);
            carried = next;
        }

        // chi
        for y: 0..4 {
            for x: 0..4 column[x] = state.*[y * 5 + x];
            for x: 0..4 state.*[y * 5 + x] = column[x] ^ (~column[(x + 1) % 5] & column[(x + 2) % 5]);
        }

        // iota
        state.*[0] ^= round;
    }
}
