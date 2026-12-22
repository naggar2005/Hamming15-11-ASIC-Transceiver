%% hamming15_11_golden.m
% Golden Reference Model for Systematic Hamming (15,11) Packet Transceiver
% Ain Shams University - ASIC Design and Automation (Fall 2026)
%
% Implements:
%   1. Bit-ordering verification of MATLAB encode(msg, 15, 11, 'hamming/binary')
%      and hammgen(4) against the PDF systematic format:
%         Codeword[14:0] = {DATA[10:0], P(3), P(2), P(1), P(0)}
%   2. Exhaustive 2048-word check of the 4 PDF parity equations.
%   3. Fixed 2-word packet framing (Idle = 15'h0000, HDR = 11'h7EB).
%   4. Syndrome-based error detection (S = P_calc XOR P_rx, err = (S ~= 0)).
%   5. Generation of 300 golden packet test vectors exported to:
%         vectors/golden_vectors.txt  (for Verilog $readmemh)
%         vectors/matlab_reference_log.txt (human-readable log)
%
% NOTE: Requires Communications Toolbox for hammgen()/encode().

clear; clc;

script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir)
    script_dir = pwd;
end
vec_dir = fullfile(script_dir, 'vectors');
if ~exist(vec_dir, 'dir')
    mkdir(vec_dir);
end

%% 1. Parameters
N = 15;
K = 11;
M = 4;
HEADER_DATA = hex2dec('7EB');   % 11'b11111101011
IDLE_WORD   = 0;                % 15'h0000

%% 2. MATLAB Built-in Hamming Matrices & Bit-Ordering Check
[H_mat, G_mat] = hammgen(M);    % Default primitive poly: x^4 + x + 1

% Inspect known codeword (HEADER_DATA = 11'h7EB) before automated comparisons
hdr_msg = dec2bin(HEADER_DATA, K) - '0';          % MSB-first: [D(10)..D(0)]
hdr_cw_matlab = encode(hdr_msg, N, K, 'hamming/binary');
% MATLAB encode() with default hammgen(4) outputs [P(3:0), D(10:0)].
% Reorder to match RTL systematic format {DATA[10:0], P(3:0)}:
hdr_cw_rtl = [hdr_cw_matlab(5:15), hdr_cw_matlab(1:4)];
hdr_p_eq   = rtl_parity_eq(hdr_msg);
hdr_cw_eq  = [hdr_msg, hdr_p_eq];

fprintf('=== Bit-Ordering Verification (Header 11''h7EB) ===\n');
fprintf('  msg [D(10)..D(0)]      : %s\n', char(hdr_msg + '0'));
fprintf('  MATLAB encode() raw    : %s  [P(3:0), D(10:0)]\n', char(hdr_cw_matlab + '0'));
fprintf('  MATLAB reordered       : %s  [D(10:0), P(3:0)]\n', char(hdr_cw_rtl + '0'));
fprintf('  PDF equations codeword : %s  (0x%04X)\n', char(hdr_cw_eq + '0'), binvec2dec(hdr_cw_eq));
fprintf('  Parity P[3:0]          : %s  (4''h%X)\n', char(hdr_p_eq + '0'), binvec2dec(hdr_p_eq));

assert(isequal(hdr_cw_rtl, hdr_cw_eq), ...
    'Mismatch between reordered MATLAB encode() and PDF parity equations!');
fprintf('  [PASS] Header codeword matches PDF equations exactly.\n\n');

%% 3. Exhaustive 2048-Word Equivalence Check
mismatch_count = 0;
for d = 0:(2^K - 1)
    msg = dec2bin(d, K) - '0';
    cw_m = encode(msg, N, K, 'hamming/binary');
    cw_m_reordered = [cw_m(5:15), cw_m(1:4)];
    p_eq = rtl_parity_eq(msg);
    cw_eq = [msg, p_eq];
    if ~isequal(cw_m_reordered, cw_eq)
        mismatch_count = mismatch_count + 1;
    end
end
assert(mismatch_count == 0, 'Exhaustive check failed with %d mismatches!', mismatch_count);
fprintf('=== Exhaustive 2048-Word Check ===\n');
fprintf('  [PASS] All %d codewords match between MATLAB encode() and PDF equations.\n\n', 2^K);

%% 4. Single-Bit and Double-Bit Error Detection Verification
err1_detected = 0;
for b = 0:(N - 1)
    e = bitshift(1, b);
    rx = bitxor(binvec2dec(hdr_cw_eq), e);
    [synd, werr] = rx_syndrome_check(rx);
    if werr && synd ~= 0
        err1_detected = err1_detected + 1;
    end
end
err2_detected = 0;
err2_total = 0;
for i = 0:(N - 1)
    for j = (i + 1):(N - 1)
        err2_total = err2_total + 1;
        e = bitor(bitshift(1, i), bitshift(1, j));
        rx = bitxor(binvec2dec(hdr_cw_eq), e);
        [synd, werr] = rx_syndrome_check(rx);
        if werr && synd ~= 0
            err2_detected = err2_detected + 1;
        end
    end
end
fprintf('=== Error Detection Capability Check (Header Word) ===\n');
fprintf('  1-bit errors detected : %d / %d\n', err1_detected, N);
fprintf('  2-bit errors detected : %d / %d\n\n', err2_detected, err2_total);

%% 5. Build 300 Golden Packet Vectors (Deterministic Suite)
% Vector format (96-bit / 24 hex digits):
%   [95:84] (3 hex): {1'b0, tx_payload[10:0]}
%   [83:68] (4 hex): {1'b0, hdr_err_mask[14:0]}
%   [67:52] (4 hex): {1'b0, pay_err_mask[14:0]}
%   [51:36] (4 hex): {1'b0, exp_tx_hdr_cw[14:0]}
%   [35:20] (4 hex): {1'b0, exp_tx_pay_cw[14:0]}
%   [19:16] (1 hex): {exp_hdr_rx_valid, exp_hdr_rx_error, exp_pay_rx_valid, exp_pay_rx_error}
%   [15:0]  (4 hex): {5'b0, exp_pay_rx_data[10:0]}

NUM_VECTORS = 300;
payloads  = zeros(NUM_VECTORS, 1);
hdr_masks = zeros(NUM_VECTORS, 1);
pay_masks = zeros(NUM_VECTORS, 1);
cats      = cell(NUM_VECTORS, 1);
idx = 0;

% (a) Clean boundary and special patterns (10 vectors)
clean_list = [hex2dec('000'), hex2dec('7FF'), hex2dec('555'), hex2dec('2AA'), ...
              hex2dec('001'), hex2dec('400'), hex2dec('123'), hex2dec('3C9'), ...
              hex2dec('7EB'), hex2dec('0F0')];
for p = clean_list
    idx = idx + 1;
    payloads(idx) = p; hdr_masks(idx) = 0; pay_masks(idx) = 0;
    if p == HEADER_DATA
        cats{idx} = 'PAYLOAD_EQ_HDR_CLEAN';
    else
        cats{idx} = 'CLEAN_BOUNDARY';
    end
end

% (b) All 15 single-bit errors in Header (15 vectors)
for b = 0:14
    idx = idx + 1;
    payloads(idx)  = mod(hex2dec('15A') + b * 37, 2048);
    if payloads(idx) == HEADER_DATA, payloads(idx) = hex2dec('245'); end
    hdr_masks(idx) = bitshift(1, b);
    pay_masks(idx) = 0;
    cats{idx}      = sprintf('HDR_1BIT_ERR_B%02d', b);
end

% (c) All 15 single-bit errors in Payload (15 vectors)
for b = 0:14
    idx = idx + 1;
    payloads(idx)  = mod(hex2dec('333') + b * 53, 2048);
    hdr_masks(idx) = 0;
    pay_masks(idx) = bitshift(1, b);
    cats{idx}      = sprintf('PAY_1BIT_ERR_B%02d', b);
end

% (d) 50 double-bit errors in Header (data-data, parity-parity, data-parity)
pairs = [];
for i = 0:14
    for j = (i+1):14
        pairs = [pairs; i, j]; %#ok<AGROW>
    end
end
hdr_pair_indices = round(linspace(1, size(pairs, 1), 50));
for k = 1:50
    p_ij = pairs(hdr_pair_indices(k), :);
    idx = idx + 1;
    payloads(idx) = mod(hex2dec('0A5') + k * 29, 2048);
    if payloads(idx) == HEADER_DATA, payloads(idx) = hex2dec('5A0'); end
    hdr_masks(idx) = bitor(bitshift(1, p_ij(1)), bitshift(1, p_ij(2)));
    pay_masks(idx) = 0;
    cats{idx}      = sprintf('HDR_2BIT_ERR_%d_%d', p_ij(1), p_ij(2));
end

% (e) 50 double-bit errors in Payload (data-data, parity-parity, data-parity)
pay_pair_indices = round(linspace(1, size(pairs, 1), 50));
for k = 1:50
    p_ij = pairs(pay_pair_indices(k), :);
    idx = idx + 1;
    payloads(idx) = mod(hex2dec('612') + k * 41, 2048);
    hdr_masks(idx) = 0;
    pay_masks(idx) = bitor(bitshift(1, p_ij(1)), bitshift(1, p_ij(2)));
    cats{idx}      = sprintf('PAY_2BIT_ERR_%d_%d', p_ij(1), p_ij(2));
end

% (f) Payload == Header corner cases (10 vectors: clean + 1-bit + 2-bit payload errs)
pay_eq_hdr_masks = [0, 0, bitshift(1,0), bitshift(1,4), bitshift(1,14), ...
                    bitor(bitshift(1,0), bitshift(1,1)), ...
                    bitor(bitshift(1,2), bitshift(1,5)), ...
                    bitor(bitshift(1,4), bitshift(1,14)), ...
                    bitor(bitshift(1,3), bitshift(1,10)), ...
                    0];
for k = 1:numel(pay_eq_hdr_masks)
    idx = idx + 1;
    payloads(idx)  = HEADER_DATA;
    hdr_masks(idx) = 0;
    pay_masks(idx) = pay_eq_hdr_masks(k);
    cats{idx}      = sprintf('PAYLOAD_EQ_HDR_CASE%02d', k);
end

% (g) Deterministic pseudo-random mixed vectors up to 300 (150 vectors)
rng(2026);
while idx < NUM_VECTORS
    idx = idx + 1;
    p = randi([0, 2047]);
    mode = randi([1, 5]);
    hm = 0; pm = 0;
    switch mode
        case 1  % Clean
            cat = 'RAND_CLEAN';
        case 2  % 1-bit header error
            if p == HEADER_DATA, p = hex2dec('555'); end
            b1 = randi([0, 14]);
            hm = bitshift(1, b1);
            cat = 'RAND_HDR_1BIT';
        case 3  % 1-bit payload error
            b1 = randi([0, 14]);
            pm = bitshift(1, b1);
            cat = 'RAND_PAY_1BIT';
        case 4  % 2-bit header error
            if p == HEADER_DATA, p = hex2dec('2AA'); end
            bs = randperm(15, 2) - 1;
            hm = bitor(bitshift(1, bs(1)), bitshift(1, bs(2)));
            cat = 'RAND_HDR_2BIT';
        case 5  % 2-bit payload error
            bs = randperm(15, 2) - 1;
            pm = bitor(bitshift(1, bs(1)), bitshift(1, bs(2)));
            cat = 'RAND_PAY_2BIT';
    end
    payloads(idx)  = p;
    hdr_masks(idx) = hm;
    pay_masks(idx) = pm;
    cats{idx}      = cat;
end

%% 6. Simulate TX & RX Model and Write Golden Vector Files
vec_file = fullfile(vec_dir, 'golden_vectors.txt');
log_file = fullfile(vec_dir, 'matlab_reference_log.txt');
fv = fopen(vec_file, 'w');
fl = fopen(log_file, 'w');

fprintf(fl, 'Hamming (15,11) Golden Reference Log (MATLAB)\n');
fprintf(fl, 'Header Data = 11''h%03X, Header Codeword = 15''h%04X\n', HEADER_DATA, binvec2dec(hdr_cw_eq));
fprintf(fl, 'Total Vectors = %d\n', NUM_VECTORS);
fprintf(fl, '--------------------------------------------------------------------------------------------------------\n');
fprintf(fl, 'IDX | CATEGORY              | PAY | H_MSK | P_MSK | TX_HDR | TX_PAY | HV HE PV PE | RX_DATA | SYND_W0 SYND_W1\n');
fprintf(fl, '--------------------------------------------------------------------------------------------------------\n');

exp_hdr_cw = binvec2dec(hdr_cw_eq);

for i = 1:NUM_VECTORS
    pay = payloads(i);
    hm  = hdr_masks(i);
    pm  = pay_masks(i);

    % TX encode via MATLAB encode() reordered to {DATA[10:0], P(3:0)}
    msg_p = dec2bin(pay, K) - '0';
    cw_p_m = encode(msg_p, N, K, 'hamming/binary');
    cw_p_r = [cw_p_m(5:15), cw_p_m(1:4)];
    exp_pay_cw = binvec2dec(cw_p_r);

    % Word 0 on RX link (RX starts in RX_IDLE)
    rx_w0 = bitxor(exp_hdr_cw, hm);
    [s0, w0_err] = rx_syndrome_check(rx_w0);
    w0_data = bitshift(rx_w0, -4);
    w0_is_hdr = (w0_data == HEADER_DATA);

    if w0_is_hdr && ~w0_err
        hv = 1; he = 0; rx_state = 1;  % RX_PAYLOAD
    elseif w0_err
        hv = 0; he = 1; rx_state = 0;  % RX_IDLE
    else
        hv = 0; he = 0; rx_state = 0;  % RX_IDLE
    end

    % Word 1 on RX link
    rx_w1 = bitxor(exp_pay_cw, pm);
    [s1, w1_err] = rx_syndrome_check(rx_w1);
    w1_data = bitshift(rx_w1, -4);
    w1_is_hdr = (w1_data == HEADER_DATA);

    if rx_state == 1  % RX_PAYLOAD
        pv = ~w1_err;
        pe = w1_err;
        exp_rx_data = w1_data;
    else              % RX_IDLE (header rejected)
        pv = (w1_is_hdr && ~w1_err);
        pe = w1_err;
        exp_rx_data = 0;
    end

    flags = hv * 8 + he * 4 + pv * 2 + pe;
    fprintf(fv, '%03X%04X%04X%04X%04X%1X%04X\n', ...
            pay, hm, pm, exp_hdr_cw, exp_pay_cw, flags, exp_rx_data);
    fprintf(fl, '%3d | %-21s | %03X |  %04X |  %04X |   %04X |   %04X |  %d  %d  %d  %d |     %03X |    %04b    %04b\n', ...
            i, cats{i}, pay, hm, pm, exp_hdr_cw, exp_pay_cw, hv, he, pv, pe, exp_rx_data, s0, s1);
end

fclose(fv);
fclose(fl);
fprintf('Generated %d golden vectors:\n', NUM_VECTORS);
fprintf('  %s\n', vec_file);
fprintf('  %s\n', log_file);

%% Local Helper Functions
function p = rtl_parity_eq(msg_msb_first)
    % msg_msb_first = [D(10), D(9), ..., D(0)]
    D = fliplr(msg_msb_first);  % D(1) = D0, D(2) = D1, ..., D(11) = D10
    p3 = mod(D(1)+D(2)+D(3)+D(5)+D(7)+D(8)+D(11), 2);
    p2 = mod(D(3)+D(4)+D(5)+D(6)+D(8)+D(10)+D(11), 2);
    p1 = mod(D(2)+D(3)+D(4)+D(5)+D(7)+D(9)+D(10), 2);
    p0 = mod(D(1)+D(2)+D(3)+D(4)+D(6)+D(8)+D(9), 2);
    p  = [p3, p2, p1, p0];
end

function [synd, word_err] = rx_syndrome_check(codeword_dec)
    cw_bits = dec2bin(codeword_dec, 15) - '0';
    data_bits = cw_bits(1:11);
    rx_p      = cw_bits(12:15);
    calc_p    = rtl_parity_eq(data_bits);
    synd_bits = mod(calc_p + rx_p, 2);
    synd      = binvec2dec(synd_bits);
    word_err  = double(synd ~= 0);
end

function d = binvec2dec(bv)
    d = 0;
    for k = 1:numel(bv)
        d = d * 2 + bv(k);
    end
end
