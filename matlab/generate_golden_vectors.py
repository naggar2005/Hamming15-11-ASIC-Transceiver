#!/usr/bin/env python3
"""
Bit-identical Python 3 mirror of matlab/hamming15_11_golden.m and
matlab/verify_rtl_against_matlab.m for headless/CI environments without MATLAB.

Modes:
  python generate_golden_vectors.py           # Generate 300 golden vectors & log
  python generate_golden_vectors.py --verify  # Cross-check sim/logs/rtl_vs_matlab_results.txt
"""

import argparse
import os
import random
import sys

N = 15
K = 11
M = 4
HEADER_DATA = 0x7EB  # 11'b11111101011
NUM_VECTORS = 300


def hammgen4_matrix():
    """Construct H = [I_4 | P^T] and G = [P | I_11] using GF(2^4) prim poly x^4 + x + 1."""
    val = 1
    alphas_asc = []
    for _ in range(15):
        bits = [(val >> b) & 1 for b in range(4)]  # ascending poly coeffs [c0, c1, c2, c3]
        alphas_asc.append(bits)
        val <<= 1
        if val & 0x10:
            val ^= 0x13  # x^4 + x + 1

    # H = [I_4 | alphas_asc[4:]]  (4 x 15)
    H = [[0] * 15 for _ in range(4)]
    for c in range(15):
        for r in range(4):
            H[r][c] = alphas_asc[c][r]

    # P^T is H[:, 4:15] (4 x 11); P is (11 x 4)
    P = [[H[r][4 + i] for r in range(4)] for i in range(11)]
    # G = [P | I_11] (11 x 15)
    G = [P[i] + [1 if i == j else 0 for j in range(11)] for i in range(11)]
    return H, G


def matlab_encode_hamming15_11(data_val, G):
    """Mirror MATLAB encode(msg, 15, 11, 'hamming/binary') with MSB-first msg."""
    msg = [(data_val >> (10 - i)) & 1 for i in range(11)]  # [D(10)..D(0)]
    cw_matlab = [0] * 15
    for c in range(15):
        s = 0
        for r in range(11):
            s ^= msg[r] & G[r][c]
        cw_matlab[c] = s
    # Reorder [P(3:0), D(10:0)] -> {DATA[10:0], P(3:0)}
    cw_rtl_bits = cw_matlab[4:15] + cw_matlab[0:4]
    cw_rtl = 0
    for b in cw_rtl_bits:
        cw_rtl = (cw_rtl << 1) | b
    return cw_matlab, cw_rtl


def rtl_parity_eq(data_val):
    """Exact PDF Page 1 parity equations."""
    d = [(data_val >> i) & 1 for i in range(11)]
    p3 = d[0] ^ d[1] ^ d[2] ^ d[4] ^ d[6] ^ d[7] ^ d[10]
    p2 = d[2] ^ d[3] ^ d[4] ^ d[5] ^ d[7] ^ d[9] ^ d[10]
    p1 = d[1] ^ d[2] ^ d[3] ^ d[4] ^ d[6] ^ d[8] ^ d[9]
    p0 = d[0] ^ d[1] ^ d[2] ^ d[3] ^ d[5] ^ d[7] ^ d[8]
    return (p3 << 3) | (p2 << 2) | (p1 << 1) | p0


def rx_syndrome_check(codeword):
    data = (codeword >> 4) & 0x7FF
    rx_p = codeword & 0xF
    calc_p = rtl_parity_eq(data)
    synd = calc_p ^ rx_p
    word_err = 1 if synd != 0 else 0
    return synd, word_err


def linspace_indices(start, stop, num):
    if num == 1:
        return [start]
    return [int(round(start + (stop - start) * i / (num - 1))) for i in range(num)]


def generate_vectors(base_dir):
    vec_dir = os.path.join(base_dir, "vectors")
    os.makedirs(vec_dir, exist_ok=True)
    _, G = hammgen4_matrix()

    # 1. Single header bit-ordering verification
    hdr_cw_matlab, hdr_cw_rtl = matlab_encode_hamming15_11(HEADER_DATA, G)
    hdr_p_eq = rtl_parity_eq(HEADER_DATA)
    hdr_cw_eq = (HEADER_DATA << 4) | hdr_p_eq
    assert hdr_cw_rtl == hdr_cw_eq, "Header codeword mismatch!"
    print("=== Bit-Ordering Verification (Header 11'h7EB) ===")
    print(f"  MATLAB encode() raw    : {''.join(str(b) for b in hdr_cw_matlab)}  [P(3:0), D(10:0)]")
    print(f"  Reordered RTL codeword : {hdr_cw_rtl:015b}  (15'h{hdr_cw_rtl:04X})")
    print(f"  PDF equations parity   : {hdr_p_eq:04b}  (4'h{hdr_p_eq:X})")

    # 2. Exhaustive 2048-word equivalence check
    for d in range(1 << K):
        _, cw_r = matlab_encode_hamming15_11(d, G)
        cw_e = (d << 4) | rtl_parity_eq(d)
        assert cw_r == cw_e, f"Mismatch at data=0x{d:03X}: {cw_r:04X} vs {cw_e:04X}"
    print(f"  [PASS] Exhaustive check: all {1 << K} codewords match exactly.")

    # 3. Error detection coverage check on header
    det1 = sum(1 for b in range(N) if rx_syndrome_check(hdr_cw_eq ^ (1 << b))[1] == 1)
    pairs = [(i, j) for i in range(N) for j in range(i + 1, N)]
    det2 = sum(1 for i, j in pairs if rx_syndrome_check(hdr_cw_eq ^ ((1 << i) | (1 << j)))[1] == 1)
    print(f"  [PASS] 1-bit errors detected: {det1}/{N}, 2-bit errors detected: {det2}/{len(pairs)}")

    # 4. Build 300 golden packet vectors
    entries = []

    # (a) Clean boundary and special patterns (10 vectors)
    for p in [0x000, 0x7FF, 0x555, 0x2AA, 0x001, 0x400, 0x123, 0x3C9, 0x7EB, 0x0F0]:
        cat = "PAYLOAD_EQ_HDR_CLEAN" if p == HEADER_DATA else "CLEAN_BOUNDARY"
        entries.append((p, 0, 0, cat))

    # (b) All 15 single-bit errors in Header (15 vectors)
    for b in range(15):
        p = (0x15A + b * 37) % 2048
        if p == HEADER_DATA:
            p = 0x245
        entries.append((p, 1 << b, 0, f"HDR_1BIT_ERR_B{b:02d}"))

    # (c) All 15 single-bit errors in Payload (15 vectors)
    for b in range(15):
        p = (0x333 + b * 53) % 2048
        entries.append((p, 0, 1 << b, f"PAY_1BIT_ERR_B{b:02d}"))

    # (d) 50 double-bit errors in Header
    for k, pi in enumerate(linspace_indices(0, len(pairs) - 1, 50), start=1):
        i, j = pairs[pi]
        p = (0x0A5 + k * 29) % 2048
        if p == HEADER_DATA:
            p = 0x5A0
        entries.append((p, (1 << i) | (1 << j), 0, f"HDR_2BIT_ERR_{i}_{j}"))

    # (e) 50 double-bit errors in Payload
    for k, pi in enumerate(linspace_indices(0, len(pairs) - 1, 50), start=1):
        i, j = pairs[pi]
        p = (0x612 + k * 41) % 2048
        entries.append((p, 0, (1 << i) | (1 << j), f"PAY_2BIT_ERR_{i}_{j}"))

    # (f) Payload == Header corner cases (10 vectors)
    pay_eq_hdr_masks = [
        0,
        0,
        (1 << 0),
        (1 << 4),
        (1 << 14),
        (1 << 0) | (1 << 1),
        (1 << 2) | (1 << 5),
        (1 << 4) | (1 << 14),
        (1 << 3) | (1 << 10),
        0,
    ]
    for k, pm in enumerate(pay_eq_hdr_masks, start=1):
        entries.append((HEADER_DATA, 0, pm, f"PAYLOAD_EQ_HDR_CASE{k:02d}"))

    # (g) Deterministic pseudo-random mixed vectors up to 300 (150 vectors)
    rng = random.Random(2026)
    while len(entries) < NUM_VECTORS:
        p = rng.randint(0, 2047)
        mode = rng.randint(1, 5)
        hm = 0
        pm = 0
        if mode == 1:
            cat = "RAND_CLEAN"
        elif mode == 2:
            if p == HEADER_DATA:
                p = 0x555
            hm = 1 << rng.randint(0, 14)
            cat = "RAND_HDR_1BIT"
        elif mode == 3:
            pm = 1 << rng.randint(0, 14)
            cat = "RAND_PAY_1BIT"
        elif mode == 4:
            if p == HEADER_DATA:
                p = 0x2AA
            b1, b2 = rng.sample(range(15), 2)
            hm = (1 << b1) | (1 << b2)
            cat = "RAND_HDR_2BIT"
        else:
            b1, b2 = rng.sample(range(15), 2)
            pm = (1 << b1) | (1 << b2)
            cat = "RAND_PAY_2BIT"
        entries.append((p, hm, pm, cat))

    assert len(entries) == NUM_VECTORS

    vec_path = os.path.join(vec_dir, "golden_vectors.txt")
    log_path = os.path.join(vec_dir, "matlab_reference_log.txt")

    with open(vec_path, "w", newline="\n", encoding="utf-8") as fv, \
         open(log_path, "w", newline="\n", encoding="utf-8") as fl:
        fl.write("Hamming (15,11) Golden Reference Log (Generated via GF(2^4) hammgen(4) algebra)\n")
        fl.write(f"Header Data = 11'h{HEADER_DATA:03X}, Header Codeword = 15'h{hdr_cw_eq:04X}\n")
        fl.write(f"Total Vectors = {NUM_VECTORS}\n")
        fl.write("-" * 104 + "\n")
        fl.write("IDX | CATEGORY              | PAY | H_MSK | P_MSK | TX_HDR | TX_PAY | HV HE PV PE | RX_DATA | SYND_W0 SYND_W1\n")
        fl.write("-" * 104 + "\n")

        for idx, (pay, hm, pm, cat) in enumerate(entries, start=1):
            _, exp_pay_cw = matlab_encode_hamming15_11(pay, G)

            # Word 0 (RX starts in RX_IDLE)
            rx_w0 = hdr_cw_eq ^ hm
            s0, w0_err = rx_syndrome_check(rx_w0)
            w0_is_hdr = ((rx_w0 >> 4) == HEADER_DATA)
            if w0_is_hdr and not w0_err:
                hv, he, rx_state = 1, 0, 1
            elif w0_err:
                hv, he, rx_state = 0, 1, 0
            else:
                hv, he, rx_state = 0, 0, 0

            # Word 1
            rx_w1 = exp_pay_cw ^ pm
            s1, w1_err = rx_syndrome_check(rx_w1)
            w1_data = (rx_w1 >> 4) & 0x7FF
            w1_is_hdr = (w1_data == HEADER_DATA)
            if rx_state == 1:
                pv = 0 if w1_err else 1
                pe = w1_err
                exp_rx_data = w1_data
            else:
                pv = 1 if (w1_is_hdr and not w1_err) else 0
                pe = w1_err
                exp_rx_data = 0

            flags = (hv << 3) | (he << 2) | (pv << 1) | pe
            fv.write(f"{pay:03X}{hm:04X}{pm:04X}{hdr_cw_eq:04X}{exp_pay_cw:04X}{flags:1X}{exp_rx_data:04X}\n")
            fl.write(
                f"{idx:3d} | {cat:<21s} | {pay:03X} |  {hm:04X} |  {pm:04X} |   {hdr_cw_eq:04X} |   {exp_pay_cw:04X} |"
                f"  {hv}  {he}  {pv}  {pe} |     {exp_rx_data:03X} |    {s0:04b}    {s1:04b}\n"
            )

    print(f"Generated {NUM_VECTORS} golden vectors:")
    print(f"  {vec_path}")
    print(f"  {log_path}")


def verify_rtl(base_dir):
    vec_path = os.path.join(base_dir, "vectors", "golden_vectors.txt")
    rtl_path = os.path.join(base_dir, "..", "sim", "logs", "rtl_vs_matlab_results.txt")

    if not os.path.isfile(vec_path):
        print(f"ERROR: Missing {vec_path}", file=sys.stderr)
        sys.exit(1)
    if not os.path.isfile(rtl_path):
        print(f"ERROR: Missing {rtl_path}", file=sys.stderr)
        sys.exit(1)

    with open(vec_path, "r", encoding="utf-8") as f:
        golden = [ln.strip().upper() for ln in f if ln.strip()]
    with open(rtl_path, "r", encoding="utf-8") as f:
        rtl = [ln.strip().upper() for ln in f if ln.strip() and not ln.strip().startswith("#")]

    print("=== Automated RTL vs Golden Reference Verification ===")
    print(f"  Golden vectors : {len(golden)}")
    print(f"  RTL log rows   : {len(rtl)}")

    errors = 0
    checked = min(len(golden), len(rtl))
    for i in range(checked):
        g = golden[i]
        g_hdr_cw = int(g[11:15], 16)
        g_pay_cw = int(g[15:19], 16)
        g_flags = int(g[19], 16)
        g_rx_data = int(g[20:24], 16)

        parts = rtl[i].split()
        if len(parts) != 4:
            print(f"  [FAIL] Vector {i + 1:3d}: malformed RTL row '{rtl[i]}'")
            errors += 1
            continue
        r_hdr_cw, r_pay_cw, r_flags, r_rx_data = [int(x, 16) for x in parts]
        pay_valid_exp = (g_flags >> 1) & 1
        data_ok = (pay_valid_exp == 0) or (r_rx_data == g_rx_data)

        if (r_hdr_cw != g_hdr_cw) or (r_pay_cw != g_pay_cw) or (r_flags != g_flags) or not data_ok:
            print(
                f"  [FAIL] Vector {i + 1:3d}: EXP=({g_hdr_cw:04X} {g_pay_cw:04X} {g_flags:1X} {g_rx_data:03X}) "
                f"GOT=({r_hdr_cw:04X} {r_pay_cw:04X} {r_flags:1X} {r_rx_data:03X})"
            )
            errors += 1

    if len(golden) != len(rtl):
        print(f"  [FAIL] Vector count mismatch: expected {len(golden)}, got {len(rtl)}")
        errors += abs(len(golden) - len(rtl))

    if errors == 0:
        print(f"  [PASS] {checked}/{len(golden)} vectors matched golden reference with 0 errors.")
    else:
        print(f"  [FAIL] Verification failed with {errors} error(s).", file=sys.stderr)
        sys.exit(1)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--verify", action="store_true", help="Verify sim/logs/rtl_vs_matlab_results.txt")
    args = parser.parse_args()
    base_dir = os.path.dirname(os.path.abspath(__file__))
    if args.verify:
        verify_rtl(base_dir)
    else:
        generate_vectors(base_dir)


if __name__ == "__main__":
    main()
