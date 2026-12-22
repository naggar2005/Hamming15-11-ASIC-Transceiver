%% verify_rtl_against_matlab.m
% Automated post-simulation cross-check comparing RTL/GLS simulation results
% logged in ../sim/logs/rtl_vs_matlab_results.txt against vectors/golden_vectors.txt.

clear; clc;

script_dir = fileparts(mfilename('fullpath'));
if isempty(script_dir)
    script_dir = pwd;
end

golden_path = fullfile(script_dir, 'vectors', 'golden_vectors.txt');
rtl_path    = fullfile(script_dir, '..', 'sim', 'logs', 'rtl_vs_matlab_results.txt');

assert(exist(golden_path, 'file') == 2, 'Missing golden vector file: %s', golden_path);
assert(exist(rtl_path, 'file') == 2,    'Missing RTL results file: %s', rtl_path);

gf = fopen(golden_path, 'r');
rf = fopen(rtl_path, 'r');

golden_lines = {};
while ~feof(gf)
    ln = strtrim(fgetl(gf));
    if ischar(ln) && ~isempty(ln)
        golden_lines{end+1} = upper(ln); %#ok<AGROW>
    end
end
fclose(gf);

rtl_lines = {};
while ~feof(rf)
    ln = strtrim(fgetl(rf));
    if ischar(ln) && ~isempty(ln) && ln(1) ~= '#'
        rtl_lines{end+1} = upper(ln); %#ok<AGROW>
    end
end
fclose(rf);

fprintf('=== Automated RTL vs MATLAB Verification ===\n');
fprintf('  Golden vectors : %d\n', numel(golden_lines));
fprintf('  RTL log rows   : %d\n', numel(rtl_lines));

num_errors = 0;
num_checked = min(numel(golden_lines), numel(rtl_lines));

for i = 1:num_checked
    g = golden_lines{i};
    % Parse golden packed 24-hex line
    g_hdr_cw  = hex2dec(g(12:15));
    g_pay_cw  = hex2dec(g(16:19));
    g_flags   = hex2dec(g(20));
    g_rx_data = hex2dec(g(21:24));

    % Parse RTL result line: TX_HDR TX_PAY FLAGS RX_DATA (hex, space-separated)
    vals = sscanf(rtl_lines{i}, '%x %x %x %x');
    if numel(vals) ~= 4
        fprintf('  [FAIL] Vector %3d: malformed RTL row "%s"\n', i, rtl_lines{i});
        num_errors = num_errors + 1;
        continue;
    end
    r_hdr_cw  = vals(1);
    r_pay_cw  = vals(2);
    r_flags   = vals(3);
    r_rx_data = vals(4);

    pay_valid_exp = bitand(bitshift(g_flags, -1), 1);
    data_ok = (pay_valid_exp == 0) || (r_rx_data == g_rx_data);

    if (r_hdr_cw ~= g_hdr_cw) || (r_pay_cw ~= g_pay_cw) || (r_flags ~= g_flags) || ~data_ok
        fprintf('  [FAIL] Vector %3d: EXP=(%04X %04X %1X %03X) GOT=(%04X %04X %1X %03X)\n', ...
            i, g_hdr_cw, g_pay_cw, g_flags, g_rx_data, r_hdr_cw, r_pay_cw, r_flags, r_rx_data);
        num_errors = num_errors + 1;
    end
end

if numel(golden_lines) ~= numel(rtl_lines)
    fprintf('  [FAIL] Vector count mismatch!\n');
    num_errors = num_errors + abs(numel(golden_lines) - numel(rtl_lines));
end

if num_errors == 0
    fprintf('  [PASS] %d / %d vectors matched MATLAB golden model with 0 errors.\n', num_checked, numel(golden_lines));
else
    error('RTL vs MATLAB verification FAILED with %d errors.', num_errors);
end
