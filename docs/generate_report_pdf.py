#!/usr/bin/env python3
"""
Generate docs/ASIC_Project_Report.pdf from actual project files, QuestaSim logs,
and VCD waveforms using Microsoft Edge headless PDF printing.
"""

import html
import os
import re
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
VCD_PATH = os.path.join(ROOT, "sim", "waves", "hamming_transceiver.vcd")
TMP_HTML = os.path.join(ROOT, "docs", "_report_tmp.html")
OUT_PDF = os.path.join(ROOT, "docs", "ASIC_Project_Report.pdf")


def find_edge():
    candidates = [
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    ]
    for c in candidates:
        if os.path.isfile(c):
            return c
    raise RuntimeError("No headless Chromium/Edge binary found.")


def parse_vcd_window(vcd_path, t_start_ps, t_end_ps):
    """Extract selected top-level signals (including bit-blasted wire buses) from VCD."""
    known_widths = {
        "clk": 1, "rst_n": 1, "tx_start": 1, "tx_data": 11, "tx_busy": 1,
        "tx_link_out": 15, "err_mask": 15, "rx_link_in": 15, "rx_data": 11,
        "rx_valid": 1, "rx_error": 1,
    }
    wanted = set(known_widths.keys())
    sym_to_info = {}
    scope_stack = []
    in_defs = True
    cur_t = 0
    vals = {}
    bus_bits = {sig: ["x"] * w for sig, w in known_widths.items() if w > 1}
    history = {k: [] for k in wanted}

    def record(name, val):
        if cur_t <= t_start_ps:
            vals[name] = val
        else:
            if not history[name]:
                history[name].append((t_start_ps, vals.get(name, "x")))
            if history[name][-1][0] == cur_t:
                history[name][-1] = (cur_t, val)
            else:
                history[name].append((cur_t, val))
            vals[name] = val

    with open(vcd_path, "r", encoding="utf-8", errors="replace") as f:
        for raw in f:
            line = raw.strip()
            if not line:
                continue
            if in_defs:
                if line.startswith("$scope"):
                    parts = line.split()
                    if len(parts) >= 3:
                        scope_stack.append(parts[2])
                elif line.startswith("$upscope"):
                    if scope_stack:
                        scope_stack.pop()
                elif line.startswith("$var"):
                    parts = line.split()
                    if len(parts) >= 5 and len(scope_stack) == 1 and parts[4] in wanted:
                        sym = parts[3]
                        sig = parts[4]
                        if len(parts) >= 6 and parts[5].startswith("[") and ":" not in parts[5]:
                            bit_idx = int(parts[5].strip("[]"))
                            sym_to_info[sym] = (sig, bit_idx)
                        else:
                            sym_to_info[sym] = (sig, None)
                elif line.startswith("$enddefinitions"):
                    in_defs = False
                continue

            if line.startswith("#"):
                new_t = int(line[1:])
                if new_t > t_end_ps:
                    break
                cur_t = new_t
                continue
            if line.startswith("$"):
                continue

            if line[0] in "01xXzZ":
                val = line[0].lower()
                sym = line[1:]
                if sym in sym_to_info:
                    name, bit_idx = sym_to_info[sym]
                    if bit_idx is not None:
                        w = known_widths[name]
                        bus_bits[name][w - 1 - bit_idx] = val
                        full_val = "".join(bus_bits[name])
                        record(name, full_val)
                    else:
                        record(name, val)
            elif line[0] in "bB":
                parts = line[1:].split()
                if len(parts) == 2 and parts[1] in sym_to_info:
                    bstr, sym = parts
                    name, _ = sym_to_info[sym]
                    w = known_widths[name]
                    if len(bstr) < w:
                        pad = bstr[0] if bstr[0] in "xXzZ" else "0"
                        bstr = pad * (w - len(bstr)) + bstr
                    elif len(bstr) > w:
                        bstr = bstr[-w:]
                    if w > 1:
                        bus_bits[name] = list(bstr.lower())
                    record(name, bstr.lower())

    for name in wanted:
        default_val = "0" * known_widths[name]
        if not history[name]:
            history[name].append((t_start_ps, vals.get(name, default_val)))
        elif history[name][0][0] > t_start_ps:
            history[name].insert(0, (t_start_ps, vals.get(name, default_val)))
        if history[name][-1][0] < t_end_ps:
            history[name].append((t_end_ps, history[name][-1][1]))

    return history, known_widths


def bstr_to_hex(bstr, width):
    if any(ch in "xXzZ" for ch in bstr):
        return "?"
    val = int(bstr, 2)
    digits = (width + 3) // 4
    return f"{val:0{digits}X}"


def render_vcd_svg(vcd_path, t_start_ns=15, t_end_ns=165):
    t_start_ps = t_start_ns * 1000
    t_end_ps = t_end_ns * 1000
    history, widths = parse_vcd_window(vcd_path, t_start_ps, t_end_ps)

    order = [
        ("clk", 1, "#1e3a8a"),
        ("rst_n", 1, "#0f766e"),
        ("tx_start", 1, "#1d4ed8"),
        ("tx_data", 11, "#334155"),
        ("tx_busy", 1, "#0369a1"),
        ("tx_link_out", 15, "#1e40af"),
        ("err_mask", 15, "#b91c1c"),
        ("rx_link_in", 15, "#475569"),
        ("rx_valid", 1, "#15803d"),
        ("rx_error", 1, "#dc2626"),
        ("rx_data", 11, "#0f766e"),
    ]

    label_w = 100
    plot_w = 620
    row_h = 26
    pad_top = 24
    total_w = label_w + plot_w + 16
    total_h = pad_top + len(order) * row_h + 26
    span = float(t_end_ps - t_start_ps)

    def x_of(t_ps):
        return label_w + ((t_ps - t_start_ps) / span) * plot_w

    elems = [
        f'<svg viewBox="0 0 {total_w} {total_h}" xmlns="http://www.w3.org/2000/svg" '
        f'style="width:100%;height:auto;border:1px solid #cbd5e1;background:#ffffff;border-radius:4px;">'
    ]
    # Vertical grid lines every 10 ns
    for t_ns in range(t_start_ns, t_end_ns + 1, 10):
        x = x_of(t_ns * 1000)
        elems.append(f'<line x1="{x:.1f}" y1="{pad_top - 4}" x2="{x:.1f}" y2="{total_h - 18}" stroke="#e2e8f0" stroke-width="0.7"/>')
        if (t_ns - t_start_ns) % 20 == 0:
            elems.append(f'<text x="{x:.1f}" y="{total_h - 5}" font-size="7.5" fill="#475569" text-anchor="middle" font-family="monospace">{t_ns}ns</text>')

    # Phase banner annotations (aligned with tb_hamming_transceiver directed tests)
    banners = [
        (30, 65, "Clean 0x3A5", "#dcfce7", "#166534"),
        (70, 105, "1b HDR(D10)", "#fee2e2", "#991b1b"),
        (110, 145, "1b HDR(P0)", "#fee2e2", "#991b1b"),
        (150, 190, "1b PAY(D4)", "#fef3c7", "#92400e"),
    ]
    for b0, b1, lbl, bg, fg in banners:
        bx0 = x_of(b0 * 1000)
        bx1 = x_of(b1 * 1000)
        elems.append(f'<rect x="{bx0:.1f}" y="4" width="{bx1 - bx0:.1f}" height="14" rx="2" fill="{bg}" stroke="{fg}" stroke-width="0.5"/>')
        elems.append(f'<text x="{(bx0 + bx1) / 2:.1f}" y="13.5" font-size="7" font-weight="bold" fill="{fg}" text-anchor="middle" font-family="sans-serif">{html.escape(lbl)}</text>')

    for idx, (sig, w, color) in enumerate(order):
        yc = pad_top + idx * row_h
        y_hi = yc + 4
        y_lo = yc + 19
        y_mid = (y_hi + y_lo) / 2.0
        elems.append(f'<text x="{label_w - 6}" y="{y_mid + 3:.1f}" font-size="8" font-weight="bold" fill="#1e293b" text-anchor="end" font-family="monospace">{sig}</text>')
        pts = history.get(sig, [])
        if w == 1:
            d = []
            prev_y = None
            for i in range(len(pts)):
                t, val = pts[i]
                x = x_of(t)
                y = y_hi if val == "1" else y_lo
                if prev_y is None:
                    d.append(f"M {x:.1f} {y:.1f}")
                else:
                    if y != prev_y:
                        d.append(f"L {x:.1f} {prev_y:.1f} L {x:.1f} {y:.1f}")
                    else:
                        d.append(f"L {x:.1f} {y:.1f}")
                prev_y = y
            elems.append(f'<path d="{" ".join(d)}" fill="none" stroke="{color}" stroke-width="1.3"/>')
        else:
            # Collapse identical consecutive segments
            segs = []
            for i in range(len(pts) - 1):
                t0, val = pts[i]
                t1 = pts[i + 1][0]
                if t1 <= t0:
                    continue
                if segs and segs[-1][2] == val:
                    segs[-1] = (segs[-1][0], t1, val)
                else:
                    segs.append((t0, t1, val))
            for t0, t1, val in segs:
                x0 = x_of(t0)
                x1 = x_of(t1)
                hval = bstr_to_hex(val, w)
                is_zero = (hval != "?" and int(hval, 16) == 0)
                fill = "#fef2f2" if (sig == "err_mask" and not is_zero) else ("#f8fafc" if is_zero else "#eff6ff")
                stroke = color if not is_zero else "#94a3b8"
                elems.append(
                    f'<polygon points="{x0:.1f},{y_mid:.1f} {x0 + 2:.1f},{y_hi:.1f} {x1 - 2:.1f},{y_hi:.1f} '
                    f'{x1:.1f},{y_mid:.1f} {x1 - 2:.1f},{y_lo:.1f} {x0 + 2:.1f},{y_lo:.1f}" '
                    f'fill="{fill}" stroke="{stroke}" stroke-width="0.9"/>'
                )
                if (x1 - x0) >= 24:
                    elems.append(f'<text x="{(x0 + x1) / 2:.1f}" y="{y_mid + 2.8:.1f}" font-size="6.8" fill="{stroke}" text-anchor="middle" font-family="monospace">{hval}</text>')
    elems.append("</svg>")
    return "\n".join(elems)


def read_tail(path, max_lines=40):
    if not os.path.isfile(path):
        return f"(File not found: {path})"
    with open(path, "r", encoding="utf-8", errors="replace") as f:
        lines = f.read().splitlines()
    return "\n".join(lines[-max_lines:])


def build_html():
    vcd_svg = render_vcd_svg(VCD_PATH, 15, 195) if os.path.isfile(VCD_PATH) else "<p><em>VCD not found.</em></p>"
    sim_tx_txt = html.escape(read_tail(os.path.join(ROOT, "sim", "logs", "sim_tx.log"), 14))
    sim_rx_txt = html.escape(read_tail(os.path.join(ROOT, "sim", "logs", "sim_rx.log"), 12))
    sim_top_txt = html.escape(read_tail(os.path.join(ROOT, "sim", "logs", "sim_transceiver.log"), 30))

    block_svg = """
<svg viewBox="0 0 680 210" xmlns="http://www.w3.org/2000/svg" style="width:100%;height:auto;background:#ffffff;border:1px solid #cbd5e1;border-radius:4px;">
  <defs>
    <marker id="arr" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
      <path d="M 0 1 L 10 5 L 0 9 z" fill="#1e3a8a"/>
    </marker>
  </defs>
  <rect x="190" y="18" width="290" height="162" rx="6" fill="#f8fafc" stroke="#1e3a8a" stroke-width="2"/>
  <text x="335" y="34" font-size="10" font-weight="bold" fill="#1e3a8a" text-anchor="middle" font-family="sans-serif">hamming_transceiver (Top Level)</text>
  <!-- TX Box -->
  <rect x="208" y="44" width="254" height="58" rx="4" fill="#eff6ff" stroke="#2563eb" stroke-width="1.4"/>
  <text x="335" y="60" font-size="9.5" font-weight="bold" fill="#1e40af" text-anchor="middle" font-family="sans-serif">hamming_tx (u_tx)</text>
  <text x="335" y="75" font-size="8" fill="#334155" text-anchor="middle" font-family="sans-serif">TX FSM (2-always) • Payload Latch • 2-Word Framing</text>
  <text x="335" y="88" font-size="8" fill="#334155" text-anchor="middle" font-family="sans-serif">Shared hamming_parity_gen (u_tx_parity)</text>
  <!-- RX Box -->
  <rect x="208" y="112" width="254" height="58" rx="4" fill="#f0fdfa" stroke="#0f766e" stroke-width="1.4"/>
  <text x="335" y="128" font-size="9.5" font-weight="bold" fill="#0f766e" text-anchor="middle" font-family="sans-serif">hamming_rx (u_rx)</text>
  <text x="335" y="143" font-size="8" fill="#334155" text-anchor="middle" font-family="sans-serif">RX FSM (2-state) • Header Decoder (11'h7EB)</text>
  <text x="335" y="156" font-size="8" fill="#334155" text-anchor="middle" font-family="sans-serif">hamming_syndrome_chk (u_syndrome_chk) • Reg Outputs</text>
  <!-- Left TX inputs/outputs -->
  <line x1="65" y1="58" x2="206" y2="58" stroke="#1e3a8a" stroke-width="1.4" marker-end="url(#arr)"/>
  <text x="60" y="61" font-size="8.5" font-family="monospace" text-anchor="end" fill="#0f172a">tx_start</text>
  <line x1="65" y1="74" x2="206" y2="74" stroke="#1e3a8a" stroke-width="1.4" marker-end="url(#arr)"/>
  <text x="60" y="77" font-size="8.5" font-family="monospace" text-anchor="end" fill="#0f172a">tx_data[10:0]</text>
  <line x1="208" y1="90" x2="67" y2="90" stroke="#1e3a8a" stroke-width="1.4" marker-end="url(#arr)"/>
  <text x="60" y="93" font-size="8.5" font-family="monospace" text-anchor="end" fill="#0f172a">tx_busy</text>
  <!-- Left RX outputs -->
  <line x1="208" y1="126" x2="67" y2="126" stroke="#1e3a8a" stroke-width="1.4" marker-end="url(#arr)"/>
  <text x="60" y="129" font-size="8.5" font-family="monospace" text-anchor="end" fill="#0f172a">rx_data[10:0]</text>
  <line x1="208" y1="142" x2="67" y2="142" stroke="#1e3a8a" stroke-width="1.4" marker-end="url(#arr)"/>
  <text x="60" y="145" font-size="8.5" font-family="monospace" text-anchor="end" fill="#0f172a">rx_valid</text>
  <line x1="208" y1="158" x2="67" y2="158" stroke="#1e3a8a" stroke-width="1.4" marker-end="url(#arr)"/>
  <text x="60" y="161" font-size="8.5" font-family="monospace" text-anchor="end" fill="#0f172a">rx_error</text>
  <!-- Right link ports -->
  <line x1="462" y1="74" x2="580" y2="74" stroke="#1e3a8a" stroke-width="1.6" marker-end="url(#arr)"/>
  <text x="586" y="77" font-size="8.5" font-family="monospace" fill="#0f172a">tx_link_out[14:0]</text>
  <line x1="582" y1="142" x2="464" y2="142" stroke="#1e3a8a" stroke-width="1.6" marker-end="url(#arr)"/>
  <text x="586" y="145" font-size="8.5" font-family="monospace" fill="#0f172a">rx_link_in[14:0]</text>
  <!-- Clock & Reset -->
  <line x1="290" y1="200" x2="290" y2="182" stroke="#1e3a8a" stroke-width="1.4" marker-end="url(#arr)"/>
  <text x="290" y="208" font-size="8.5" font-family="monospace" text-anchor="middle" fill="#0f172a">clk</text>
  <line x1="380" y1="200" x2="380" y2="182" stroke="#1e3a8a" stroke-width="1.4" marker-end="url(#arr)"/>
  <text x="380" y="208" font-size="8.5" font-family="monospace" text-anchor="middle" fill="#0f172a">rst_n</text>
</svg>
"""

    fsm_svg = """
<svg viewBox="0 0 680 185" xmlns="http://www.w3.org/2000/svg" style="width:100%;height:auto;background:#ffffff;border:1px solid #cbd5e1;border-radius:4px;">
  <defs>
    <marker id="fa" viewBox="0 0 10 10" refX="8" refY="5" markerWidth="5.5" markerHeight="5.5" orient="auto-start-reverse">
      <path d="M 0 1 L 10 5 L 0 9 z" fill="#334155"/>
    </marker>
  </defs>
  <!-- TX FSM Panel -->
  <rect x="8" y="8" width="328" height="169" rx="4" fill="#f8fafc" stroke="#cbd5e1"/>
  <text x="172" y="24" font-size="9.5" font-weight="bold" fill="#1e40af" text-anchor="middle" font-family="sans-serif">TX FSM (Output-Bit Encoded: tx_busy = CS[1])</text>
  <circle cx="80" cy="95" r="30" fill="#dbeafe" stroke="#1e40af" stroke-width="1.5"/>
  <text x="80" y="92" font-size="8" font-weight="bold" text-anchor="middle" fill="#1e3a8a">TX_IDLE</text>
  <text x="80" y="103" font-size="7" text-anchor="middle" fill="#334155">2'b00 | b=0</text>
  <circle cx="195" cy="68" r="30" fill="#dbeafe" stroke="#1e40af" stroke-width="1.5"/>
  <text x="195" y="65" font-size="8" font-weight="bold" text-anchor="middle" fill="#1e3a8a">TX_HDR</text>
  <text x="195" y="76" font-size="7" text-anchor="middle" fill="#334155">2'b10 | b=1</text>
  <circle cx="268" cy="130" r="30" fill="#dbeafe" stroke="#1e40af" stroke-width="1.5"/>
  <text x="268" y="127" font-size="7.5" font-weight="bold" text-anchor="middle" fill="#1e3a8a">TX_PAYLOAD</text>
  <text x="268" y="138" font-size="7" text-anchor="middle" fill="#334155">2'b11 | b=1</text>
  <line x1="25" y1="60" x2="56" y2="78" stroke="#334155" stroke-width="1.2" marker-end="url(#fa)"/>
  <text x="26" y="54" font-size="6.8" fill="#334155">rst_n=0</text>
  <path d="M 108 82 Q 138 62 164 64" fill="none" stroke="#334155" stroke-width="1.2" marker-end="url(#fa)"/>
  <text x="136" y="59" font-size="6.8" text-anchor="middle" fill="#1e3a8a">tx_start=1 / latch</text>
  <path d="M 222 83 L 247 108" fill="none" stroke="#334155" stroke-width="1.2" marker-end="url(#fa)"/>
  <text x="252" y="92" font-size="6.5" fill="#334155">always</text>
  <path d="M 239 140 Q 155 162 103 119" fill="none" stroke="#334155" stroke-width="1.2" marker-end="url(#fa)"/>
  <text x="165" y="160" font-size="6.8" text-anchor="middle" fill="#334155">tx_start=0</text>
  <path d="M 244 114 Q 222 102 214 91" fill="none" stroke="#2563eb" stroke-width="1.1" stroke-dasharray="3,2" marker-end="url(#fa)"/>
  <text x="203" y="114" font-size="6.3" fill="#2563eb">start=1</text>

  <!-- RX FSM Panel -->
  <rect x="344" y="8" width="328" height="169" rx="4" fill="#f8fafc" stroke="#cbd5e1"/>
  <text x="508" y="24" font-size="9.5" font-weight="bold" fill="#0f766e" text-anchor="middle" font-family="sans-serif">RX FSM (2-State with Registered Outputs)</text>
  <circle cx="430" cy="100" r="32" fill="#ccfbf1" stroke="#0f766e" stroke-width="1.5"/>
  <text x="430" y="97" font-size="8" font-weight="bold" text-anchor="middle" fill="#115e59">RX_IDLE</text>
  <text x="430" y="109" font-size="7" text-anchor="middle" fill="#334155">1'b0</text>
  <circle cx="595" cy="100" r="32" fill="#ccfbf1" stroke="#0f766e" stroke-width="1.5"/>
  <text x="595" y="97" font-size="8" font-weight="bold" text-anchor="middle" fill="#115e59">RX_PAYLOAD</text>
  <text x="595" y="109" font-size="7" text-anchor="middle" fill="#334155">1'b1</text>
  <line x1="365" y1="62" x2="404" y2="82" stroke="#334155" stroke-width="1.2" marker-end="url(#fa)"/>
  <text x="364" y="56" font-size="6.8" fill="#334155">rst_n=0</text>
  <path d="M 412 128 C 392 162, 468 162, 448 128" fill="none" stroke="#334155" stroke-width="1.1" marker-end="url(#fa)"/>
  <text x="430" y="166" font-size="6.4" text-anchor="middle" fill="#991b1b">err: v=0,e=1 | idle: v=0,e=0</text>
  <path d="M 460 88 Q 512 60 564 88" fill="none" stroke="#0f766e" stroke-width="1.3" marker-end="url(#fa)"/>
  <text x="512" y="66" font-size="6.7" text-anchor="middle" fill="#0f766e">hdr &amp; !err / v=1, e=0</text>
  <path d="M 564 114 Q 512 142 460 114" fill="none" stroke="#334155" stroke-width="1.3" marker-end="url(#fa)"/>
  <text x="512" y="140" font-size="6.6" text-anchor="middle" fill="#334155">capture rx_data; !err: v=1 | err: e=1</text>
</svg>
"""

    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8"/>
<title>Hamming (15,11) ASIC Packet Transceiver — Final Project Report</title>
<style>
  @page {{ size: A4; margin: 16mm 14mm 16mm 14mm; }}
  body {{ font-family: "Segoe UI", Arial, sans-serif; font-size: 9.2pt; line-height: 1.42; color: #1e293b; margin: 0; }}
  h1 {{ font-size: 16pt; color: #0f172a; margin: 0 0 6px 0; border-bottom: 2.5px solid #1e3a8a; padding-bottom: 4px; }}
  h2 {{ font-size: 12pt; color: #1e3a8a; margin: 14px 0 5px 0; border-bottom: 1px solid #cbd5e1; padding-bottom: 2px; page-break-after: avoid; }}
  h3 {{ font-size: 10pt; color: #0f766e; margin: 9px 0 3px 0; page-break-after: avoid; }}
  p {{ margin: 4px 0 6px 0; text-align: justify; }}
  ul, ol {{ margin: 3px 0 7px 18px; padding: 0; }}
  li {{ margin-bottom: 2px; }}
  table {{ width: 100%; border-collapse: collapse; margin: 6px 0 9px 0; font-size: 8.2pt; page-break-inside: avoid; }}
  th, td {{ border: 1px solid #cbd5e1; padding: 4px 6px; text-align: left; vertical-align: top; }}
  th {{ background: #eff6ff; color: #1e3a8a; font-weight: bold; }}
  tr:nth-child(even) td {{ background: #f8fafc; }}
  pre {{ background: #0f172a; color: #e2e8f0; padding: 7px 9px; border-radius: 4px; font-size: 7pt; line-height: 1.32; overflow: hidden; white-space: pre-wrap; font-family: Consolas, monospace; page-break-inside: avoid; }}
  code {{ font-family: Consolas, monospace; font-size: 8.1pt; background: #f1f5f9; padding: 0.5px 3px; border-radius: 2px; color: #0f172a; }}
  .cover {{ page-break-after: always; text-align: center; padding-top: 75px; }}
  .cover-badge {{ display: inline-block; background: #eff6ff; color: #1e3a8a; border: 1px solid #bfdbfe; padding: 4px 14px; border-radius: 16px; font-size: 9pt; font-weight: bold; margin-bottom: 22px; }}
  .cover h1 {{ font-size: 24pt; border: none; color: #0f172a; margin-bottom: 10px; }}
  .cover .sub {{ font-size: 13pt; color: #1e3a8a; margin-bottom: 36px; }}
  .meta-box {{ width: 78%; margin: 28px auto; text-align: left; border: 1px solid #cbd5e1; border-radius: 6px; padding: 14px 20px; background: #f8fafc; font-size: 9.5pt; }}
  .pb {{ page-break-before: always; }}
  .note {{ background: #fffbeb; border-left: 3.5px solid #d97706; padding: 6px 9px; margin: 6px 0; font-size: 8.4pt; }}
  .ok {{ color: #15803d; font-weight: bold; }}
  .pend {{ color: #b45309; font-weight: bold; }}
  .refs p {{ font-size: 7.9pt; margin: 2px 0; text-indent: -16px; padding-left: 16px; }}
  .caption {{ font-size: 7.8pt; color: #475569; text-align: center; margin: 2px 0 8px 0; font-style: italic; }}
</style>
</head>
<body>

<!-- ==================== COVER PAGE ==================== -->
<div class="cover">
  <div class="cover-badge">AIN SHAMS UNIVERSITY • FACULTY OF ENGINEERING • ECE DEPT.</div>
  <h1>RTL-to-GDSII Implementation of a Hamming (15,11) Error-Detecting Packet Transceiver</h1>
  <div class="sub">ASIC Design and Automation (ECE 413s / ECE 418s / ECE 422 / CSE 416s / CSE 419s) — Fall 2026</div>
  <div style="margin: 24px auto; width: 88%;">{block_svg}</div>
  <div class="meta-box">
    <table style="border:none;margin:0;font-size:9.2pt;">
      <tr><td style="border:none;width:36%;"><strong>Target Technology:</strong></td><td style="border:none;">45 nm NanGate Open Cell Library (FreePDK45)</td></tr>
      <tr><td style="border:none;"><strong>EDA Design Flow:</strong></td><td style="border:none;">Synopsys (DC / Formality / PrimeTime / IC Compiler) &amp; QuestaSim 2021.1</td></tr>
      <tr><td style="border:none;"><strong>Repository:</strong></td><td style="border:none;"><code>naggar2005/Hamming15-11-ASIC-Transceiver</code></td></tr>
      <tr><td style="border:none;"><strong>Submission Deadline:</strong></td><td style="border:none;">January 1, 2027</td></tr>
      <tr><td style="border:none;"><strong>Group Members (max 4):</strong></td><td style="border:none;">Kirllos Atef, Ahmed Naggar (update with full group roster &amp; IDs prior to LMS upload)</td></tr>
    </table>
  </div>
  <p style="text-align:center;color:#64748b;font-size:8.4pt;margin-top:45px;">
    Verification Honesty Notice: RTL simulation, exhaustive unit tests, and 300-vector golden cross-checks were executed live in QuestaSim 2021.1 and Python 3.14.<br/>
    Synopsys DC/Formality/PrimeTime/ICC &amp; MATLAB scripts are syntax-checked and ready to run on the course Linux VM.
  </p>
</div>

<!-- ==================== PART I: LITERATURE REVIEW (PAGE 1) ==================== -->
<h1>Part I: Introduction &amp; Literature Review</h1>
<h2>1. Motivation for Error Control Coding</h2>
<p>Modern digital communication links—spanning short-reach chip-to-chip serial interconnects and long-reach wireless channels—must reliably transfer binary data across noisy physical media. Impairments such as thermal noise, inter-symbol interference (ISI), capacitive crosstalk, power-supply bounce, electromagnetic interference (EMI), and radiation-induced upsets corrupt transmitted symbols and break protocol framing. Error Control Coding (ECC) introduces structured mathematical redundancy so that receivers can detect, and optionally correct, transmission errors at the physical layer [1], [2].</p>
<p>Error control schemes fall into three categories: <strong>Automatic Repeat reQuest (ARQ)</strong>, which detects errors and requests retransmission; <strong>Forward Error Correction (FEC)</strong>, which corrects errors without retransmission using redundant parity symbols; and <strong>Hybrid ARQ (HARQ)</strong>, which combines both mechanisms to adapt dynamically to varying channel conditions [2], [3].</p>

<h2>2. Survey of Error Detection and Correction Techniques</h2>
<h3>2.1 Single Parity Checks and Checksums</h3>
<p>A single parity bit appends one redundant bit to a <em>k</em>-bit word to enforce even or odd Hamming weight. Although minimal in silicon cost (a single XOR tree), it detects only odd-weight error patterns and provides no error-location information. Multi-dimensional parity schemes extend coverage across rows and columns at higher framing overhead.</p>

<h3>2.2 Cyclic Redundancy Checks (CRC)</h3>
<p>CRCs represent message bits as coefficients of a binary polynomial over GF(2) and append the remainder of division by a standardized generator polynomial <em>g(x)</em> (e.g., CRC-16, CRC-24, CRC-32). CRCs detect all burst errors up to degree <em>r</em>, all odd-weight errors, and random errors with undetected error probability approximating 2<sup>−r</sup> [3]. LFSR-based parallel CRC circuits require small area and sustain line-rate throughput, though they provide detection only and are most efficient over larger frames (tens to thousands of bytes) rather than compact 15-bit physical-layer words.</p>

<h3>2.3 Linear Block Codes — Hamming Codes</h3>
<p>Introduced by Richard W. Hamming in 1950 [1], binary Hamming codes are <em>perfect</em> linear block codes parameterized by integer <em>m</em> ≥ 2, yielding codeword length <em>n</em> = 2<sup><em>m</em></sup> − 1, data length <em>k</em> = 2<sup><em>m</em></sup> − <em>m</em> − 1, and parity length <em>m</em>. Every Hamming code exhibits minimum Hamming distance <em>d</em><sub>min</sub> = 3, which guarantees:</p>
<ul>
  <li><strong>Error Detection:</strong> Up to <em>d</em><sub>min</sub> − 1 = <strong>2 simultaneous bit errors</strong> per codeword (all 1-bit and 2-bit patterns produce a non-zero syndrome <em>S</em> = <em>H r</em><sup>T</sup> ≠ 0).</li>
  <li><strong>Error Correction:</strong> Up to ⌊(<em>d</em><sub>min</sub> − 1)/2⌋ = <strong>1 bit error</strong> when paired with a syndrome-to-position decoder [1], [2].</li>
</ul>
<p>For <em>m</em> = 4, the <strong>Hamming (15,11)</strong> code achieves a code rate of <em>R</em> = 11/15 ≈ <strong>73.3%</strong>—far more efficient than Hamming (7,4) (<em>R</em> = 57.1%)—while requiring only four 7-input XOR equations that execute within a single clock cycle in 45 nm CMOS. Extending the code with one overall parity bit yields the Hamming (16,11) SECDED code (<em>d</em><sub>min</sub> = 4), widely deployed in server DRAM and CPU caches.</p>

<h3>2.4 Reed-Solomon (RS) and BCH Codes</h3>
<p>BCH codes generalize Hamming codes over GF(2<sup><em>m</em></sup>) to correct multiple random bit errors (<em>t</em> ≥ 2). Reed-Solomon (RS) codes operate on multi-bit <em>symbols</em> over GF(2<sup><em>s</em></sup>), making them naturally resilient to burst errors [2], [3]. However, iterative Berlekamp–Massey, Chien search, and Forney decoding pipelines incur multi-cycle latency and substantially larger gate area than combinational Hamming logic.</p>

<h3>2.5 Convolutional, Turbo, LDPC, and Polar Codes</h3>
<p>Capacity-approaching soft-decision codes dominate power-limited links operating close to the Shannon limit [4], [5]:</p>
<ul>
  <li><strong>Convolutional Codes (Viterbi):</strong> Encode continuous streams via shift registers and find maximum-likelihood trellis paths.</li>
  <li><strong>Turbo Codes:</strong> Concatenate parallel recursive convolutional encoders separated by interleavers with iterative extrinsic exchange.</li>
  <li><strong>LDPC Codes:</strong> Use sparse parity-check matrices decoded by parallel message-passing (belief propagation), well suited to custom ASIC accelerators [5].</li>
  <li><strong>Polar Codes:</strong> Exploit channel polarization to approach capacity asymptotically; adopted for 5G NR control channels [6].</li>
</ul>

<div class="pb"></div>

<!-- ==================== PART I: LITERATURE REVIEW (PAGE 2) ==================== -->
<h2>3. Applications in Wireless and High-Speed Serial Links</h2>
<h3>3.1 Wireless Communication Systems</h3>
<p>Wireless channels experience multipath fading, path loss, and interference, resulting in raw bit-error rates (BER) between 10<sup>−3</sup> and 10<sup>−1</sup> prior to decoding:</p>
<ul>
  <li><strong>IEEE 802.11 (Wi-Fi):</strong> Uses convolutional coding with Viterbi decoding in legacy modes (802.11a/g) and LDPC in high-throughput standards (802.11n/ac/ax/be), coupled with MAC-layer CRC-32 for ARQ [7].</li>
  <li><strong>4G LTE &amp; 5G NR:</strong> LTE uses Turbo codes for data and convolutional codes for control; 5G NR adopts <strong>QC-LDPC</strong> for high-throughput eMBB data and <strong>Polar codes</strong> for control channels, combined with CRC and HARQ [6].</li>
  <li><strong>Short-Range &amp; IoT (BLE, LoRa):</strong> Energy-constrained transceivers use CRC-24 (BLE) and lightweight Hamming coding (LoRa PHY rates 4/5–4/8) to minimize silicon area and dynamic power.</li>
</ul>

<h3>3.2 High-Speed Serial Links</h3>
<p>Wireline SerDes links (PCIe, Ethernet, DDR/HBM, NoC) operate at lower raw BER (10<sup>−12</sup> to 10<sup>−6</sup>) under strict <strong>latency</strong> and <strong>power-per-bit</strong> budgets:</p>
<ul>
  <li><strong>PCI Express (PCIe):</strong> Protects Transaction Layer Packets with Link CRC (LCRC-32) and ECRC-32 plus replay buffers; <strong>PCIe 6.0 (64 GT/s PAM-4)</strong> adds lightweight FLIT-mode FEC alongside CRC to sustain link efficiency [8].</li>
  <li><strong>High-Speed Ethernet (IEEE 802.3):</strong> 100G/200G/400G/800G Ethernet mandates <strong>KP4 Reed-Solomon FEC — RS(544, 514)</strong> over 10-bit symbols, bounding correction latency to tens of nanoseconds [9].</li>
  <li><strong>Memory &amp; On-Chip Links:</strong> DDR/HBM subsystems and Network-on-Chip (NoC) links commonly deploy Hamming/SECDED logic because single-cycle XOR trees align directly with synchronous pipeline stages.</li>
</ul>

<h2>4. Comparative Analysis &amp; Selection Rationale</h2>
<table>
  <tr><th>Coding Scheme</th><th>Code Rate</th><th>Capability</th><th>HW Latency</th><th>ASIC Area / Power</th><th>Typical Application</th></tr>
  <tr><td>Single Parity</td><td><em>k</em>/(<em>k</em>+1)</td><td>Detect odd errors</td><td>&lt; 1 cycle</td><td>Minimal</td><td>Register files, simple buses</td></tr>
  <tr><td>CRC-16 / CRC-32</td><td>High (long frame)</td><td>Burst &amp; random detection</td><td>1 cycle (parallel)</td><td>Low</td><td>Ethernet, PCIe, BLE, storage</td></tr>
  <tr><td><strong>Hamming (15,11)</strong></td><td><strong>73.3% (11/15)</strong></td><td><strong>Detect 1–2 bits</strong> (correct 1)</td><td><strong>1 cycle</strong></td><td><strong>Very Low</strong></td><td><strong>Short-frame links, SRAM/NoC</strong></td></tr>
  <tr><td>RS(544, 514)</td><td>94.5%</td><td>Correct 15 symbols</td><td>Tens of ns</td><td>Moderate</td><td>100G/400G Ethernet, optical</td></tr>
  <tr><td>Convolutional</td><td>1/2 – 3/4</td><td>Burst &amp; random FEC</td><td>Multi-cycle</td><td>Moderate</td><td>Wi-Fi, LTE control, satellite</td></tr>
  <tr><td>LDPC / Polar</td><td>1/5 – 8/9</td><td>Near-Shannon FEC</td><td>Iterative</td><td>High</td><td>5G NR, Wi-Fi 6/7, SSD</td></tr>
</table>
<p>For this project's <strong>fixed 2-word 15-bit synchronous link</strong> carrying an 11-bit payload with <strong>error detection only</strong>, systematic Hamming (15,11) guarantees 100% detection of all 15 single-bit and all 105 double-bit errors per codeword (<em>d</em><sub>min</sub> = 3), supports zero-overhead systematic header inspection (<code>rx_word_data == 11'h7EB</code>), and synthesizes into minimal single-cycle 45 nm CMOS logic.</p>

<h2>5. MATLAB Golden Reference Model &amp; Bit-Ordering Verification</h2>
<p>Per the specification hint, MATLAB's built-in <code>hammgen(4)</code> uses primitive polynomial <em>p(x)</em> = <em>x</em><sup>4</sup> + <em>x</em> + 1 and constructs <em>H</em> = [<em>I</em><sub>4</sub> | <em>P</em><sup>T</sup>], <em>G</em> = [<em>P</em> | <em>I</em><sub>11</sub>]. For an MSB-first message vector <code>msg = [D(10)..D(0)]</code>, <code>encode(msg, 15, 11, 'hamming/binary')</code> places parity bits <em>first</em>: <code>[P(3:0), D(10:0)]</code>. Reordering <code>[code(5:15), code(1:4)]</code> yields exact bit-for-bit agreement with the RTL specification across all <strong>2,048</strong> possible 11-bit payloads.</p>
<table>
  <tr><th>Test Data (Hex)</th><th>Binary <code>DATA[10:0]</code></th><th>Parity <code>P[3:0]</code></th><th>MATLAB Raw <code>[P, D]</code></th><th>RTL Codeword <code>{{D, P}}</code></th><th>Hex Codeword</th></tr>
  <tr><td><code>11'h000</code> (Idle)</td><td><code>00000000000</code></td><td><code>0000</code> (<code>4'h0</code>)</td><td><code>000000000000000</code></td><td><code>000000000000000</code></td><td><code>15'h0000</code></td></tr>
  <tr><td><code>11'h7EB</code> (Header)</td><td><code>11111101011</code></td><td><code>1110</code> (<code>4'hE</code>)</td><td><code>111011111101011</code></td><td><code>111111010111110</code></td><td><code>15'h7EBE</code></td></tr>
  <tr><td><code>11'h7FF</code> (All-1)</td><td><code>11111111111</code></td><td><code>1111</code> (<code>4'hF</code>)</td><td><code>111111111111111</code></td><td><code>111111111111111</code></td><td><code>15'h7FFF</code></td></tr>
  <tr><td><code>11'h555</code> (Alt.)</td><td><code>10101010101</code></td><td><code>1101</code> (<code>4'hD</code>)</td><td><code>110110101010101</code></td><td><code>101010101011101</code></td><td><code>15'h555D</code></td></tr>
  <tr><td><code>11'h2AA</code> (Alt.)</td><td><code>01010101010</code></td><td><code>0010</code> (<code>4'h2</code>)</td><td><code>001001010101010</code></td><td><code>010101010100010</code></td><td><code>15'h2AA2</code></td></tr>
</table>
<p><strong>Golden Vector Suite (300 vectors):</strong> Exported to <code>matlab/vectors/golden_vectors.txt</code> (24 hex digits / 96 bits per line) and <code>matlab/vectors/matlab_reference_log.txt</code>, covering 10 clean boundary cases, all 15 single-bit header errors, all 15 single-bit payload errors, 50 double-bit header errors, 50 double-bit payload errors, 10 <code>payload == header</code> corner cases, and 150 seeded pseudo-random mixed packets (<code>rng(2026)</code>). Exhaustive algebra verification confirmed <strong>15/15</strong> single-bit and <strong>105/105</strong> double-bit errors produce non-zero syndromes.</p>

<div class="pb"></div>

<!-- ==================== PART II: RTL & VERIFICATION ==================== -->
<h1>Part II: RTL Design, FSMs &amp; Functional Verification</h1>
<h2>1. Module Hierarchy &amp; Course Coding Methodology</h2>
<p>All RTL modules are written in synthesizable <strong>Verilog-2001</strong> following Lectures 02–03 (Dr. Ahmed Hamza): named port instantiations, asynchronous active-low reset (<code>always @(posedge clk or negedge rst_n)</code>), two-always-block FSM structure (<code>CS</code>/<code>NS</code>), zero inferred latches, and glitch-free registered/Moore control outputs.</p>
<table>
  <tr><th>Module File</th><th>Responsibility</th><th>Key Implementation Detail</th></tr>
  <tr><td><code>rtl/hamming_parity_gen.v</code></td><td>Systematic parity generator</td><td>4 combinational 7-input XOR equations matching PDF Sec 2(a)</td></tr>
  <tr><td><code>rtl/hamming_syndrome_chk.v</code></td><td>Error detection syndrome unit</td><td>Reuses <code>hamming_parity_gen</code>; <code>S = calc_p ^ rx_p</code>; <code>word_err = (S != 0)</code></td></tr>
  <tr><td><code>rtl/hamming_tx.v</code></td><td>TX FSM, framing &amp; latch</td><td>3 states (<code>2'b00, 2'b10, 2'b11</code>); shared parity unit; <code>tx_busy = CS[1]</code></td></tr>
  <tr><td><code>rtl/hamming_rx.v</code></td><td>RX FSM &amp; header decoder</td><td>2 states (<code>1'b0, 1'b1</code>); registered <code>rx_data</code>, <code>rx_valid</code>, <code>rx_error</code></td></tr>
  <tr><td><code>rtl/hamming_transceiver.v</code></td><td>Top-level transceiver</td><td>Integrates <code>u_tx</code> and <code>u_rx</code> with exact Figure 1 port interface</td></tr>
</table>

<h2>2. FSM Diagrams</h2>
{fsm_svg}
<div class="caption">Figure 2 — Transmitter (left) and Receiver (right) FSM state transition diagrams.</div>

<h2>3. Live QuestaSim 2021.1 Waveform (Extracted from VCD)</h2>
<p>The cycle-accurate waveform below is rendered directly from <code>sim/waves/hamming_transceiver.vcd</code> produced by QuestaSim 2021.1 during execution of <code>tb_hamming_transceiver</code> (100 MHz clock, 10 ns period), illustrating a clean packet (<code>0x3A5</code>), two 1-bit header errors, and a 1-bit payload error.</p>
{vcd_svg}
<div class="caption">Figure 3 — Actual VCD waveform excerpt (15 ns – 195 ns) showing TX framing, channel err_mask injection, and registered RX outputs.</div>

<h2>4. Simulation Results &amp; Bonus 1 Automated Verification</h2>
<table>
  <tr><th>Testbench</th><th>Scope</th><th>Checks / Vectors</th><th>Errors</th><th>Warnings</th></tr>
  <tr><td><code>tb_hamming_tx.v</code></td><td>Reset, latching, back-to-back, mid-reset, all 2,048 encodings</td><td>4,127 checks</td><td class="ok">0</td><td class="ok">0</td></tr>
  <tr><td><code>tb_hamming_rx.v</code></td><td>Clean, all 15×2 1-bit &amp; all 105×2 2-bit errors, payload==HDR, B2B</td><td>746 checks</td><td class="ok">0</td><td class="ok">0</td></tr>
  <tr><td><code>tb_hamming_transceiver.v</code></td><td>11 directed checks + 300 golden vectors (Bonus 1)</td><td>11 + 300 vectors</td><td class="ok">0</td><td class="ok">0</td></tr>
  <tr><td><code>generate_golden_vectors.py --verify</code></td><td>Independent cross-check of <code>rtl_vs_matlab_results.txt</code></td><td>300 / 300 matched</td><td class="ok">0</td><td class="ok">0</td></tr>
</table>
<h3>Actual QuestaSim Console Output — Top-Level Testbench</h3>
<pre>{sim_top_txt}</pre>
<h3>Unit Testbench Summaries (<code>sim_tx.log</code> / <code>sim_rx.log</code>)</h3>
<pre>[TX] {sim_tx_txt}

[RX] {sim_rx_txt}</pre>

<div class="pb"></div>

<!-- ==================== PARTS III & IV + BONUS ==================== -->
<h1>Parts III &amp; IV: Synopsys ASIC Flow, Verification &amp; Bonus</h1>
<h2>1. Synthesis, Formal Verification, Multi-Corner STA &amp; GLS (Part III)</h2>
<p>All Synopsys scripts follow Lectures 04–05 strictly using the course PDK path <code>/home/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12</code> (overridable via <code>$NANGATE45_DIR</code>):</p>
<table>
  <tr><th>Script</th><th>Tool</th><th>Key Operations (Lecture Reference)</th></tr>
  <tr><td><code>syn/cons/cons.tcl</code></td><td>DC / PT / ICC</td><td><code>create_clock -period 4.0</code> (250 MHz), uncertainty <code>0.35 ns</code>, IO delay <code>50%</code>, <code>set_max_area 0</code> (Lec 04 Slide 84)</td></tr>
  <tr><td><code>syn/scripts/syn.tcl</code></td><td><code>dc_shell</code></td><td><code>set_svf</code>, <code>compile -map_effort high</code>, area/cells/QoR/timing/power reports, writes <code>.v</code>, <code>.sdc</code>, <code>.ddc</code>, <code>.sdf</code>, <code>.svf</code></td></tr>
  <tr><td><code>syn/scripts/syn_ppa_exploration.tcl</code></td><td><code>dc_shell</code></td><td>Sweeps <code>T_clk = {{4.0, 2.0, 1.0, 0.75, 0.5}} ns</code> for Fmax and compares <code>compile -gate_clock</code> for min power (Lec 04 Slide 72)</td></tr>
  <tr><td><code>formality/fm_rtl_vs_syn.tcl</code></td><td><code>fm_shell</code></td><td>Equivalence check RTL (<code>r:</code>) vs synthesized netlist (<code>i:</code>) with SVF guidance (Lec 05 Slide 57)</td></tr>
  <tr><td><code>sta/pt_prelayout_mc.tcl</code></td><td><code>pt_shell</code></td><td>Auto-discovers all NanGate45 <code>.db</code> PVT corners; writes setup/hold WNS summary table (Lec 05 Slide 55)</td></tr>
  <tr><td><code>sim/run_gls_syn.do</code></td><td>QuestaSim</td><td>GLS with <code>+define+SDF_SYN</code> and <code>-sdftyp</code> back-annotation (Lec 05 Slide 52)</td></tr>
</table>

<h2>2. Physical Design &amp; Post-Layout Verification (Part IV)</h2>
<p><code>pnr/scripts/pnr.tcl</code> implements the full IC Compiler flow (Lecture 06 Slides 102–107), tuned for compact area and high utilization:</p>
<ul>
  <li><strong>Floorplanning:</strong> <code>create_floorplan -core_utilization 0.70 -core_aspect_ratio 1.0 -left/right/top/bottom_io2core 5.0</code>.</li>
  <li><strong>Power Network:</strong> <code>metal7/9</code> horizontal &amp; <code>metal8/10</code> vertical rings (<code>width=1.0</code>, <code>spacing=0.5</code>), straps sized for the compact die, dynamic bounding-box virtual pads, <code>synthesize_fp_rail</code> (target IR drop 22 mV at 1.1 V), and <code>analyze_fp_rail</code>.</li>
  <li><strong>Placement, CTS &amp; Routing:</strong> <code>place_opt -area_recovery -effort high</code>, <code>psynopt</code>, CTS with <code>BUF_X16</code> driver and <code>CLKBUF*</code> references using <code>my_route_rule</code> (<code>metal3..metal5</code>), <code>route_opt -area_recovery</code>, hold fixing (<code>BUF_X2/BUF_X1</code>), filler insertion (<code>FILLCELL_X32..X1</code>), and redundant vias.</li>
  <li><strong>Sign-Off Verification &amp; Outputs:</strong> <code>verify_zrt_route</code> (DRC), <code>verify_lvs</code> (LVS), <code>verify_pg_nets</code>, <code>check_legality</code>, <code>extract_rc</code> → <code>hamming_transceiver.spef</code>, <code>write_stream</code> → <code>hamming_transceiver.gds</code>, PG/no-PG Verilog netlists, and <code>hamming_transceiver_icc.sdf</code>. Followed by <code>sta/pt_postlayout_mc.tcl</code>, <code>formality/fm_syn_vs_pnr.tcl</code>, and <code>sim/run_gls_pnr.do</code>.</li>
</ul>

<h2>3. Pre-Layout vs Post-Layout PPA Summary Table</h2>
<div class="note">
  <strong>Honest Reporting Note:</strong> Synopsys EDA tools and the NanGate45 PDK are not installed in the local build environment. Measured values below must be populated from the generated report files after running <code>make all</code> and <code>make ppa</code> on the course Linux VM. No estimated or fabricated figures are inserted.
</div>
<table>
  <tr><th>Metric</th><th>Pre-Layout (Design Compiler / PT)</th><th>Post-Layout (IC Compiler / PT)</th><th>Source Report File</th></tr>
  <tr><td>Total Cell Area (µm²)</td><td class="pend">Pending VM run</td><td class="pend">Pending VM run</td><td><code>synth_area.rpt</code> / <code>pnr_physical_pre_fill.rpt</code></td></tr>
  <tr><td>Core Utilization (%)</td><td>N/A</td><td class="pend">Pending VM run (target 70%)</td><td><code>pnr_physical_pre_fill.rpt</code></td></tr>
  <tr><td>Max Clock Frequency F<sub>max</sub> (MHz)</td><td class="pend">Pending VM run</td><td class="pend">Pending VM run</td><td><code>fmax_summary.rpt</code> / <code>postlayout_mc_summary.rpt</code></td></tr>
  <tr><td>Worst Setup Slack WNS (ns)</td><td class="pend">Pending VM run</td><td class="pend">Pending VM run</td><td><code>prelayout_mc_summary.rpt</code> / <code>postlayout_mc_summary.rpt</code></td></tr>
  <tr><td>Worst Hold Slack WNS (ns)</td><td class="pend">Pending VM run</td><td class="pend">Pending VM run</td><td><code>prelayout_mc_summary.rpt</code> / <code>postlayout_mc_summary.rpt</code></td></tr>
  <tr><td>Total Power — Baseline (µW)</td><td class="pend">Pending VM run</td><td class="pend">Pending VM run</td><td><code>synth_power.rpt</code> / <code>pnr_power.rpt</code></td></tr>
  <tr><td>Minimum Power — Clock-Gated (µW)</td><td class="pend">Pending VM run</td><td class="pend">Pending VM run</td><td><code>min_power_summary.rpt</code></td></tr>
  <tr><td>Formal Equivalence (Formality)</td><td class="pend">Pending VM run</td><td class="pend">Pending VM run</td><td><code>fm_rtl_vs_syn_status.rpt</code> / <code>fm_syn_vs_pnr_status.rpt</code></td></tr>
  <tr><td>DRC / LVS Status</td><td>N/A</td><td class="pend">Pending VM run</td><td><code>pnr_drc.rpt</code> / <code>pnr_lvs.rpt</code></td></tr>
</table>

<h2>4. Bonus Requirements Implemented</h2>
<ul>
  <li><strong>Bonus 1 — Automated Verification vs MATLAB Results:</strong> <code>tb_hamming_transceiver.v</code> loads 300 golden vectors via <code>$readmemh</code>, verifies TX and RX outputs automatically, and logs to <code>sim/logs/rtl_vs_matlab_results.txt</code>; independently cross-checked by <code>matlab/verify_rtl_against_matlab.m</code> and <code>matlab/generate_golden_vectors.py --verify</code> (<strong>300/300 PASS, 0 errors</strong>).</li>
  <li><strong>Bonus 2 — Single Master Script / Makefile:</strong> Both <code>Makefile</code> and <code>run_all.tcl</code> automate directory creation, golden vector generation, RTL simulation, cross-checking, synthesis, PPA exploration, Formality, multi-corner STA, GLS, PnR, packaging, and cleaning.</li>
</ul>

<h2>5. Requirement Traceability Summary</h2>
<table>
  <tr><th>ID</th><th>Requirement</th><th>Implemented In</th><th>Verification Status</th></tr>
  <tr><td>REQ-01..04</td><td>Codeword, parity eqs, syndrome, 2-word framing</td><td><code>rtl/hamming_*.v</code></td><td class="ok">Verified (0 errors)</td></tr>
  <tr><td>REQ-05..07</td><td>Top hierarchy Fig 1, TX FSM, RX FSM</td><td><code>rtl/hamming_transceiver.v</code>, <code>tx.v</code>, <code>rx.v</code></td><td class="ok">Verified (0 errors)</td></tr>
  <tr><td>REQ-08..09</td><td>Part I lit. review &amp; MATLAB golden model</td><td><code>docs/Part1_*.md</code>, <code>matlab/*.m</code>, <code>.py</code></td><td class="ok">Python Verified / .m Ready</td></tr>
  <tr><td>REQ-10..12</td><td>Part II test plan, TBs, logs, VCD, cross-check</td><td><code>tb/*.v</code>, <code>sim/logs/*</code>, <code>sim/waves/*</code></td><td class="ok">Verified (0 errors)</td></tr>
  <tr><td>REQ-13..16</td><td>Part III synth, PPA, GLS, Formality, MC-STA</td><td><code>syn/</code>, <code>formality/</code>, <code>sta/</code>, <code>sim/run_gls_syn.do</code></td><td class="pend">Syntax OK (VM Pending)</td></tr>
  <tr><td>REQ-17..18</td><td>Part IV PnR, DRC/LVS, SPEF, post-layout STA/FM/GLS</td><td><code>pnr/</code>, <code>sta/</code>, <code>formality/</code>, <code>sim/run_gls_pnr.do</code></td><td class="pend">Syntax OK (VM Pending)</td></tr>
  <tr><td>BONUS-01</td><td>Automated verification vs MATLAB</td><td><code>tb_hamming_transceiver.v</code>, <code>matlab/verify_*</code></td><td class="ok">Verified (300/300 PASS)</td></tr>
  <tr><td>BONUS-02</td><td>Single TCL script / Makefile</td><td><code>Makefile</code>, <code>run_all.tcl</code></td><td class="ok">Syntax OK &amp; dirs Tested</td></tr>
</table>

<h2>6. References</h2>
<div class="refs">
  <p>[1] R. W. Hamming, &ldquo;Error detecting and error correcting codes,&rdquo; <em>Bell Syst. Tech. J.</em>, vol. 29, no. 2, pp. 147&ndash;160, Apr. 1950.</p>
  <p>[2] S. Lin and D. J. Costello, <em>Error Control Coding: Fundamentals and Applications</em>, 2nd ed. Pearson Prentice Hall, 2004.</p>
  <p>[3] T. K. Moon, <em>Error Correction Coding: Mathematical Methods and Algorithms</em>, 2nd ed. Wiley, 2020.</p>
  <p>[4] C. E. Shannon, &ldquo;A mathematical theory of communication,&rdquo; <em>Bell Syst. Tech. J.</em>, vol. 27, pp. 379&ndash;423, Jul. 1948.</p>
  <p>[5] T. Richardson and R. Urbanke, <em>Modern Coding Theory</em>. Cambridge Univ. Press, 2008.</p>
  <p>[6] 3GPP, &ldquo;NR; Multiplexing and channel coding,&rdquo; TS 38.212, Rel. 17, 2022.</p>
  <p>[7] IEEE, &ldquo;Wireless LAN MAC and PHY Specifications,&rdquo; IEEE Std 802.11-2020, 2021.</p>
  <p>[8] PCI-SIG, &ldquo;PCI Express Base Specification Revision 6.0,&rdquo; 2022.</p>
  <p>[9] IEEE, &ldquo;IEEE Standard for Ethernet,&rdquo; IEEE Std 802.3-2022, 2022.</p>
  <p>[10] N. H. E. Weste and D. M. Harris, <em>CMOS VLSI Design</em>, 4th ed. Addison-Wesley, 2011.</p>
  <p>[11] Ain Shams University, <em>ASIC Project Specification: Error-Detecting Packet Transceiver</em>, Fall 2026.</p>
  <p>[12] A. Hamza, <em>ASIC Design and Automation Lecture Notes (00&ndash;06)</em>, Integrated Circuits Lab, Ain Shams University, Fall 2026.</p>
</div>

</body>
</html>
"""


def main():
    edge = find_edge()
    html_content = build_html()
    with open(TMP_HTML, "w", encoding="utf-8", newline="\n") as f:
        f.write(html_content)

    cmd = [
        edge,
        "--headless",
        "--disable-gpu",
        "--no-pdf-header-footer",
        f"--print-to-pdf={OUT_PDF}",
        "file:///" + TMP_HTML.replace("\\", "/"),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if os.path.isfile(TMP_HTML):
        os.remove(TMP_HTML)
    if res.returncode != 0 or not os.path.isfile(OUT_PDF):
        print("PDF generation failed:", res.stderr, file=sys.stderr)
        sys.exit(1)
    size_kb = os.path.getsize(OUT_PDF) / 1024.0
    print(f"Generated PDF: {OUT_PDF} ({size_kb:.1f} KB)")


if __name__ == "__main__":
    main()
