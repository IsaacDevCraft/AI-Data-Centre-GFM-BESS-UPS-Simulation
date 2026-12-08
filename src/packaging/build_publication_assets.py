"""Build local portfolio PDFs and a poster from checked project evidence.

This utility only assembles documentation and existing project figures. It does
not run or alter the MATLAB, Simulink, or PLECS models.
Requires Pillow and ReportLab.
"""

from __future__ import annotations

import html
import os
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_LEFT
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (
    Image as RLImage,
    KeepTogether,
    PageBreak,
    Paragraph,
    Preformatted,
    SimpleDocTemplate,
    Spacer,
    Table,
    TableStyle,
)


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "portfolio"
FIG = ROOT / "figures"
FONT_DIR = Path(os.environ.get("WINDIR", r"C:\Windows")) / "Fonts"

NAVY = colors.HexColor("#10233D")
INK = colors.HexColor("#18263A")
BLUE = colors.HexColor("#1D78B7")
CYAN = colors.HexColor("#43B4C7")
ORANGE = colors.HexColor("#F06435")
PALE = colors.HexColor("#F1F5F8")
MUTED = colors.HexColor("#526277")
WHITE = colors.white


def register_fonts():
    regular = FONT_DIR / "arial.ttf"
    bold = FONT_DIR / "arialbd.ttf"
    if regular.exists() and bold.exists():
        pdfmetrics.registerFont(TTFont("PortfolioSans", str(regular)))
        pdfmetrics.registerFont(TTFont("PortfolioSans-Bold", str(bold)))
        return "PortfolioSans", "PortfolioSans-Bold"
    return "Helvetica", "Helvetica-Bold"


FONT, FONT_BOLD = register_fonts()

styles = getSampleStyleSheet()
styles.add(ParagraphStyle(
    name="PortTitle", parent=styles["Title"], fontName=FONT_BOLD,
    fontSize=23, leading=28, textColor=NAVY, spaceAfter=8,
))
styles.add(ParagraphStyle(
    name="PortH1", parent=styles["Heading1"], fontName=FONT_BOLD,
    fontSize=16, leading=20, textColor=NAVY, spaceBefore=12, spaceAfter=6,
))
styles.add(ParagraphStyle(
    name="PortH2", parent=styles["Heading2"], fontName=FONT_BOLD,
    fontSize=12, leading=15, textColor=BLUE, spaceBefore=9, spaceAfter=4,
))
styles.add(ParagraphStyle(
    name="PortH3", parent=styles["Heading3"], fontName=FONT_BOLD,
    fontSize=10.4, leading=13, textColor=INK, spaceBefore=7, spaceAfter=3,
))
styles.add(ParagraphStyle(
    name="PortBody", parent=styles["BodyText"], fontName=FONT,
    fontSize=8.7, leading=12.1, textColor=INK, spaceAfter=5,
))
styles.add(ParagraphStyle(
    name="PortSmall", parent=styles["BodyText"], fontName=FONT,
    fontSize=7.1, leading=9.1, textColor=INK,
))
styles.add(ParagraphStyle(
    name="PortTableHead", parent=styles["BodyText"], fontName=FONT_BOLD,
    fontSize=7.1, leading=8.5, textColor=WHITE,
))
styles.add(ParagraphStyle(
    name="PortTable", parent=styles["BodyText"], fontName=FONT,
    fontSize=6.6, leading=8.1, textColor=INK,
))
styles.add(ParagraphStyle(
    name="PortEquation", parent=styles["BodyText"], fontName=FONT_BOLD,
    fontSize=9.4, leading=13.2, textColor=NAVY, leftIndent=9,
    rightIndent=9, borderColor=colors.HexColor("#CCD7E2"), borderWidth=0.5,
    borderPadding=7, backColor=PALE, spaceBefore=4, spaceAfter=7,
))
styles.add(ParagraphStyle(
    name="SlideTitle", fontName=FONT_BOLD, fontSize=27, leading=31,
    textColor=WHITE, spaceAfter=9,
))
styles.add(ParagraphStyle(
    name="SlideSub", fontName=FONT, fontSize=12, leading=17,
    textColor=colors.HexColor("#DCE7F4"), spaceAfter=7,
))
styles.add(ParagraphStyle(
    name="SlideBody", fontName=FONT, fontSize=11, leading=16,
    textColor=INK, spaceAfter=6,
))
styles.add(ParagraphStyle(
    name="SlideSmall", fontName=FONT, fontSize=8.5, leading=11,
    textColor=INK, spaceAfter=3,
))
styles.add(ParagraphStyle(
    name="SlideSmallLight", fontName=FONT, fontSize=8.5, leading=11,
    textColor=colors.HexColor("#E3ECF6"), spaceAfter=3,
))


def math_text(text: str) -> str:
    """Convert common LaTeX tokens to readable, plain Unicode text."""
    s = text.replace("\\[", "").replace("\\]", "").replace("\\(", "").replace("\\)", "")
    replacements = {
        r"\omega": "ω", r"\delta": "δ", r"\pi": "π", r"\sqrt{3}": "√3",
        r"\sum": "Σ", r"\cdot": "·", r"\times": "×", r"\approx": "≈",
        r"\dot{SOC}": "dSOC/dt", r"\dot{V}_{dc}": "dVdc/dt",
        r"\mathrm{": "", r"\text{": "", r"\begin{aligned}": "",
        r"\end{aligned}": "", r"\left": "", r"\right": "",
        r"\,": " ", r"\;": " ", r"\!": "", r"\quad": "   ",
        r"\frac{1}{2}": "0.5", r"\tfrac{1}{2}": "0.5",
    }
    for old, new in replacements.items():
        s = s.replace(old, new)
    s = re.sub(r"\\frac\{([^{}]+)\}\{([^{}]+)\}", r"(\1)/(\2)", s)
    s = re.sub(r"\\(?:mathrm|text)\{([^{}]*)\}", r"\1", s)
    s = re.sub(r"\\[A-Za-z]+", "", s)
    s = s.replace("{", "").replace("}", "")
    return s.strip()


def inline_markup(text: str) -> str:
    text = math_text(text)
    links = []

    def protect_link(match):
        label = html.escape(match.group(1), quote=False)
        url = html.escape(match.group(2), quote=True)
        if match.group(2).startswith(("https://", "http://", "mailto:")):
            value = f'<link href="{url}" color="#1D78B7">{label}</link>'
        else:
            value = label
        links.append(value)
        return f"ZZLINK{len(links)-1}ZZ"

    text = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", protect_link, text)
    text = html.escape(text, quote=False)
    text = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", text)
    text = re.sub(r"`([^`]+)`", r'<font name="Courier">\1</font>', text)
    for index, value in enumerate(links):
        text = text.replace(f"ZZLINK{index}ZZ", value)
    return text


def _is_table_row(line: str) -> bool:
    return line.strip().startswith("|") and line.strip().endswith("|")


def _table_cells(line: str):
    return [cell.strip() for cell in line.strip().strip("|").split("|")]


def markdown_story(markdown: str, available_width: float):
    lines = markdown.splitlines()
    story = []
    paragraph = []
    code = []
    in_code = False
    index = 0

    def flush_paragraph():
        nonlocal paragraph
        if paragraph:
            txt = " ".join(part.strip() for part in paragraph if part.strip())
            if txt:
                story.append(Paragraph(inline_markup(txt), styles["PortBody"]))
            paragraph = []

    while index < len(lines):
        line = lines[index]
        stripped = line.strip()
        if stripped.startswith("```"):
            flush_paragraph()
            if in_code:
                story.append(Preformatted("\n".join(code), ParagraphStyle(
                    "Code", fontName="Courier", fontSize=7.0, leading=9,
                    textColor=INK, backColor=PALE, borderColor=colors.HexColor("#CCD7E2"),
                    borderWidth=0.5, borderPadding=5, spaceBefore=3, spaceAfter=6,
                )))
                code = []
                in_code = False
            else:
                in_code = True
            index += 1
            continue
        if in_code:
            code.append(line)
            index += 1
            continue
        if not stripped:
            flush_paragraph()
            index += 1
            continue
        if stripped.startswith("<!--"):
            flush_paragraph()
            index += 1
            continue
        if stripped.startswith("\\["):
            flush_paragraph()
            equation = [stripped]
            index += 1
            while index < len(lines) and "\\]" not in lines[index]:
                equation.append(lines[index].strip())
                index += 1
            if index < len(lines):
                equation.append(lines[index].strip())
            formula = inline_markup(" ".join(equation))
            story.append(Paragraph(formula, styles["PortEquation"]))
            index += 1
            continue
        if _is_table_row(line):
            flush_paragraph()
            table_rows = []
            while index < len(lines) and _is_table_row(lines[index]):
                cells = _table_cells(lines[index])
                if not all(re.fullmatch(r":?-{2,}:?", cell) for cell in cells):
                    table_rows.append(cells)
                index += 1
            if table_rows:
                ncols = max(len(row) for row in table_rows)
                widths = [available_width / ncols] * ncols
                data = []
                for row_index, row in enumerate(table_rows):
                    row += [""] * (ncols - len(row))
                    style = "PortTableHead" if row_index == 0 else "PortTable"
                    data.append([Paragraph(inline_markup(cell), styles[style]) for cell in row])
                tbl = Table(data, colWidths=widths, repeatRows=1, hAlign="LEFT", splitByRow=1)
                tbl.setStyle(TableStyle([
                    ("BACKGROUND", (0, 0), (-1, 0), NAVY),
                    ("ROWBACKGROUNDS", (0, 1), (-1, -1), [WHITE, PALE]),
                    ("GRID", (0, 0), (-1, -1), 0.3, colors.HexColor("#CAD3DD")),
                    ("VALIGN", (0, 0), (-1, -1), "TOP"),
                    ("LEFTPADDING", (0, 0), (-1, -1), 4),
                    ("RIGHTPADDING", (0, 0), (-1, -1), 4),
                    ("TOPPADDING", (0, 0), (-1, -1), 4),
                    ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
                ]))
                story.extend([Spacer(1, 2), tbl, Spacer(1, 6)])
            continue
        if stripped.startswith("!"):
            flush_paragraph()
            index += 1
            continue
        heading = re.match(r"^(#{1,3})\s+(.+)$", stripped)
        if heading:
            flush_paragraph()
            level = len(heading.group(1))
            style = {1: "PortH1", 2: "PortH2", 3: "PortH3"}[level]
            story.append(Paragraph(inline_markup(heading.group(2)), styles[style]))
            index += 1
            continue
        if stripped.startswith("---"):
            flush_paragraph()
            story.append(Spacer(1, 5))
            index += 1
            continue
        bullet = re.match(r"^\s*[-*+]\s+(.+)$", line)
        numbered = re.match(r"^\s*\d+[.)]\s+(.+)$", line)
        if bullet or numbered:
            flush_paragraph()
            item = (bullet or numbered).group(1)
            story.append(Paragraph("•&nbsp;&nbsp;" + inline_markup(item), styles["PortBody"]))
            index += 1
            continue
        paragraph.append(line)
        index += 1
    flush_paragraph()
    return story


def page_chrome(canvas, doc, label):
    canvas.saveState()
    width, height = doc.pagesize
    if doc.page > 1:
        canvas.setStrokeColor(colors.HexColor("#D6DEE7"))
        canvas.line(doc.leftMargin, height - 12 * mm, width - doc.rightMargin, height - 12 * mm)
        canvas.setFont(FONT, 7)
        canvas.setFillColor(MUTED)
        canvas.drawString(doc.leftMargin, height - 9 * mm, "ISAAC OGUNS  |  ELECTRICAL AND CONTROL ENGINEER")
        canvas.drawRightString(width - doc.rightMargin, 7 * mm, f"{label}  ·  {doc.page}")
    canvas.restoreState()


def build_markdown_pdf(out_path: Path, title: str, markdown_sections, page_size=A4):
    doc = SimpleDocTemplate(
        str(out_path), pagesize=page_size,
        rightMargin=16 * mm, leftMargin=16 * mm,
        topMargin=18 * mm, bottomMargin=14 * mm,
        title=title, author="Isaac Oguns",
    )
    story = []
    first = True
    width = page_size[0] - doc.leftMargin - doc.rightMargin
    for section_title, section_path, content in markdown_sections:
        if not first:
            story.append(PageBreak())
        first = False
        story.append(Paragraph(inline_markup(section_title), styles["PortTitle"]))
        story.append(Paragraph("Isaac Oguns  ·  MATLAB/Simulink R2024b  ·  PLECS Blockset", styles["PortH3"]))
        story.append(Spacer(1, 3 * mm))
        story.extend(markdown_story(content, width))
    doc.build(
        story,
        onFirstPage=lambda c, d: page_chrome(c, d, title),
        onLaterPages=lambda c, d: page_chrome(c, d, title),
    )


def para(c, text, x, top, width, style="SlideBody", max_height=300):
    p = Paragraph(inline_markup(text), styles[style])
    w, h = p.wrap(width, max_height)
    p.drawOn(c, x, top - h)
    return h


def panel(c, x, y, w, h, fill=WHITE, stroke=None, radius=12):
    c.setFillColor(fill)
    c.setStrokeColor(stroke or fill)
    c.roundRect(x, y, w, h, radius, fill=1, stroke=bool(stroke))


def add_img(c, path: Path, x, y, w, h, pad=8, border=True):
    panel(c, x, y, w, h, fill=WHITE, stroke=colors.HexColor("#CAD3DD") if border else None, radius=9)
    image = Image.open(path)
    iw, ih = image.size
    scale = min((w - 2 * pad) / iw, (h - 2 * pad) / ih)
    draw_w, draw_h = iw * scale, ih * scale
    c.drawImage(str(path), x + (w - draw_w) / 2, y + (h - draw_h) / 2,
                width=draw_w, height=draw_h, preserveAspectRatio=True, mask="auto")


def slide_base(c, number, kicker, title):
    w, h = 720, 900
    c.setFillColor(NAVY)
    c.rect(0, 0, w, h, fill=1, stroke=0)
    c.setFillColor(ORANGE)
    c.rect(36, h - 43, 48, 4, fill=1, stroke=0)
    c.setFont(FONT_BOLD, 8)
    c.setFillColor(CYAN)
    c.drawString(36, h - 61, kicker.upper())
    para(c, title, 36, h - 80, 650, "SlideTitle")
    c.setStrokeColor(colors.HexColor("#324964"))
    c.line(36, 36, 684, 36)
    c.setFont(FONT, 8)
    c.setFillColor(colors.HexColor("#AFBED0"))
    c.drawString(36, 20, "ISAAC OGUNS  |  SIMULATION-BASED ENGINEERING STUDY")
    c.drawRightString(684, 20, f"{number} / 6")


def draw_architecture(c, x, y, width, height, dark=False):
    bg = colors.HexColor("#F2F6F9") if not dark else colors.HexColor("#1B304B")
    ink = INK if not dark else WHITE
    sub = MUTED if not dark else colors.HexColor("#C9D5E4")
    panel(c, x, y, width, height, fill=bg, radius=9)
    gap = 14
    outer_pad = 12
    half = (width - 2 * outer_pad - gap) / 2
    box_h = height - 42
    y0 = y + 11
    boxes = [(x + outer_pad, "CAMPUS STUDY · MATLAB / SIMULINK", [
        "Utility / transformer / PCC / 0.4 kV LV bus",
        "50 MW / 60 MVA modeled GFM BESS; GFL, droop, VSM cases",
        "Synthetic campus and critical-load schedules; island/reclose logic",
        "Averaged network and supervisory controls",
    ]), (x + outer_pad + half + gap, "UPS MODULE BENCH · PLECS", [
        "250 kVA standalone online UPS module",
        "Averaged rectifier + battery/DC-DC + DC link",
        "Averaged or 16 kHz switching inverter, LC filter, synthetic load",
        "Module output measured; no campus LV coupling in PLECS",
    ])]
    for bx, heading, body in boxes:
        c.setFillColor(WHITE if not dark else colors.HexColor("#243D5B"))
        c.setStrokeColor(CYAN)
        c.roundRect(bx, y0, half, box_h, 7, fill=1, stroke=1)
        c.setFont(FONT_BOLD, 8)
        c.setFillColor(ink)
        c.drawString(bx + 9, y0 + box_h - 18, heading)
        cy = y0 + box_h - 37
        for line in body:
            h_used = para(c, "• " + line, bx + 9, cy, half - 18,
                          "SlideSmallLight" if dark else "SlideSmall", 40)
            cy -= h_used + 4
    c.setFont(FONT_BOLD, 7.5)
    c.setFillColor(ORANGE)
    c.drawCentredString(x + width / 2, y + height - 17, "TWO SEPARATE MODEL BOUNDARIES — NOT A COUPLED PLECS CAMPUS MODEL")


def draw_metric(c, x, y, w, h, number, label, dark=True):
    panel(c, x, y, w, h, fill=colors.HexColor("#1B3552") if dark else WHITE,
          stroke=colors.HexColor("#385572") if dark else colors.HexColor("#D5DEE7"), radius=9)
    c.setFont(FONT_BOLD, 19)
    c.setFillColor(CYAN if dark else BLUE)
    c.drawString(x + 13, y + h - 28, number)
    para(c, label, x + 13, y + h - 38, w - 24,
         "SlideSmallLight" if dark else "SlideSmall")


def build_carousel(path: Path):
    out = ROOT / "figures" / "phase3_1"
    c = __import__("reportlab.pdfgen.canvas", fromlist=["Canvas"]).Canvas(str(path), pagesize=(720, 900))
    c.setTitle("Grid-Forming BESS Portfolio Carousel")
    c.setAuthor("Isaac Oguns")
    f_sag = out / "Phase31_Extended_Disturbance_Sensitivity.png"
    f_conv = out / "Phase31_Convergence_Metrics.png"
    f_fft = out / "Phase31_FFT_PowerQuality.png"
    f_cont = ROOT / "figures" / "phase3" / "Phase3_UPS_Island_Continuity.png"
    f_ctrl = ROOT / "figures" / "phase3" / "Phase3_Architecture_Comparison.png"
    f_reclose = ROOT / "figures" / "phase2_3_audit" / "Phase23_Island_Reclose_BeforeAfter.png"

    # 1 — cover
    slide_base(c, 1, "Power systems · controls · critical infrastructure", "Grid-forming BESS for resilient data-centre power")
    para(c, "A MATLAB/Simulink campus study and a separate PLECS online-UPS module bench.", 38, 744, 622, "SlideSub")
    draw_architecture(c, 36, 400, 648, 285, dark=False)
    draw_metric(c, 36, 235, 152, 125, "53/53", "refinement screens passed at 10 / 5 / 2.5 µs", dark=False)
    draw_metric(c, 202, 235, 152, 125, "360/360", "configured UPS-module sag checks passed", dark=False)
    draw_metric(c, 368, 235, 152, 125, "2.87–2.94%", "one-case phase-voltage FFT THD; project target 5%", dark=False)
    draw_metric(c, 534, 235, 150, 125, "24 + 79", "retained failures in two distinct Phase 2 records", dark=False)
    para(c, "Portfolio evidence release · MATLAB/Simulink R2024b · PLECS Blockset · Isaac Oguns", 38, 212, 640, "SlideSmallLight")
    para(c, "Simulation only. No campus-coupled PLECS validation, hardware test or grid-code qualification.", 38, 175, 640, "SlideSmallLight")
    c.showPage()

    # 2 — challenge and architecture
    slide_base(c, 2, "01 · Engineering challenge", "Keep two questions separate")
    panel(c, 36, 610, 648, 142, fill=WHITE)
    para(c, "Campus resilience", 54, 728, 600, "PortH2")
    para(c, "Can a BESS-controlled campus remain stable through voltage disturbances and island transitions while respecting current, power, battery and synchronization constraints?", 54, 695, 600, "SlideBody")
    para(c, "Critical-load continuity", 54, 641, 600, "PortH2")
    para(c, "Can a standalone online UPS module regulate its output during a utility input sag within modeled battery and DC-link bounds?", 54, 608, 600, "SlideBody")
    draw_architecture(c, 36, 278, 648, 300)
    panel(c, 36, 82, 648, 168, fill=WHITE)
    para(c, "Model equations", 54, 226, 600, "PortH2")
    para(c, "GFM droop:  ω* = ω0 − mp(P − P*)     |     V* = V0 − nq(Q − Q*)", 54, 194, 600, "SlideBody")
    para(c, "UPS DC link:  Cdc·Vdc·dVdc/dt = Vdc(Irect + Ibat − Iinv) − Ploss", 54, 160, 600, "SlideBody")
    para(c, "Campus LV voltage is not the UPS output voltage. The PLECS module has no electrically coupled campus LV bus.", 54, 120, 600, "SlideSmall")
    c.showPage()

    # 3 — controls and campus comparisons
    slide_base(c, 3, "02 · Supervisory control", "Compare behaviors under limits")
    panel(c, 36, 626, 648, 118, fill=WHITE)
    para(c, "GFL tracks a grid reference. Droop shares active/reactive power through frequency and voltage slopes. VSM adds a virtual dynamic frequency state. Enhanced GFM includes a modeled current-support/protection response.", 54, 720, 610, "SlideBody")
    para(c, "No controller is allowed to exceed the modeled converter or battery envelope.", 54, 658, 610, "SlideBody")
    add_img(c, f_ctrl, 36, 270, 648, 330, pad=10)
    panel(c, 36, 82, 648, 160, fill=WHITE)
    para(c, "How to read this figure", 54, 218, 610, "PortH2")
    para(c, "The plotted campus comparison reports critical energy not served, interruption and current/frequency metrics for the selected recomputed-load island case. “Online UPS” is an averaged MATLAB supervisory scenario; it is not the standalone PLECS converter bench.", 54, 186, 610, "SlideSmall")
    para(c, "A good controller comparison reports both service metrics and the constraints that bind.", 54, 126, 610, "SlideSmall")
    c.showPage()

    # 4 — UPS disturbance results
    slide_base(c, 4, "03 · UPS module validation", "Ride-through is bounded by energy and current")
    add_img(c, f_sag, 36, 390, 648, 340, pad=10)
    draw_metric(c, 36, 238, 198, 104, "0.9983 pu", "minimum module output rolling one-cycle voltage across cases")
    draw_metric(c, 261, 238, 198, 104, "373.76 A", "maximum modeled battery discharge current; 450 A assumption")
    draw_metric(c, 486, 238, 198, 104, "258.61 kW", "maximum discharge power; 300 kW assumption")
    panel(c, 36, 82, 648, 126, fill=WHITE)
    para(c, "15 cases: 15/20/24/50/100 ms sag × 0.20/0.50/0.70 pu residual voltage. UPS module output remains within its modeled range.", 54, 189, 610, "SlideSmall")
    para(c, "Campus LV screen: NOT EVALUATED in these PLECS module runs. Continuous AC inverter-current saturation observability: NOT EVALUATED.", 54, 145, 610, "SlideSmall")
    c.showPage()

    # 5 — numerical quality
    slide_base(c, 5, "04 · Numerical and power-quality checks", "Refinement, energy ledger and FFT")
    add_img(c, f_conv, 36, 474, 648, 260, pad=10)
    add_img(c, f_fft, 36, 209, 648, 238, pad=10)
    panel(c, 36, 82, 648, 100, fill=WHITE)
    para(c, "The 53 checks support numerical stability for the specific 120 ms module scenario; they do not prove model accuracy. FFT THD is computed over one coherent 20 ms window, harmonics 2–50. The 5% threshold is an internal project target only.", 54, 160, 610, "SlideSmall")
    c.showPage()

    # 6 — transparent close
    slide_base(c, 6, "05 · Evidence and limits", "Engineering credibility includes the open items")
    add_img(c, f_reclose, 36, 445, 648, 290, pad=10)
    panel(c, 36, 220, 648, 200, fill=WHITE)
    para(c, "Open findings", 54, 400, 610, "PortH2")
    para(c, "• 24 Phase 2.1 failures remain; the separate Phase 2.2/2.3 campaign records 79 failed check rows (76 campus LV undervoltage + 3 island reclosure).", 54, 370, 610, "SlideSmall")
    para(c, "• Phase 2.3 weak-grid MATLAB–Simulink waveform agreement gate remains failed; broad regression was not run after that gate.", 54, 330, 610, "SlideSmall")
    para(c, "• UPS bench: 20 mF at 750 V. Separate Phase 2 BESS: 60 mF at 1,250 V. Neither capacitor is vendor-validated.", 54, 290, 610, "SlideSmall")
    para(c, "• No campus-coupled PLECS model, measured site load, hardware/HIL validation or grid-code assessment.", 54, 250, 610, "SlideSmall")
    panel(c, 36, 82, 648, 112, fill=colors.HexColor("#1B3552"), stroke=colors.HexColor("#385572"))
    para(c, "Isaac Oguns · Electrical and Control Engineer", 54, 170, 610, "SlideTitle")
    para(c, "GitHub-ready package staged for review. Repository URL is added after upload.", 54, 126, 610, "SlideSub")
    c.save()


def draw_cover_png(path: Path):
    W, H = 2400, 1350
    bg = (16, 35, 61)
    image = Image.new("RGB", (W, H), bg)
    draw = ImageDraw.Draw(image)
    font = lambda name, size: ImageFont.truetype(str(FONT_DIR / name), size) if (FONT_DIR / name).exists() else ImageFont.load_default()
    regular = font("arial.ttf", 32)
    medium = font("arial.ttf", 28)
    bold = font("arialbd.ttf", 74)
    title = font("arialbd.ttf", 76)
    small = font("arial.ttf", 24)
    metric = font("arialbd.ttf", 44)
    draw.rounded_rectangle((120, 92, 250, 110), radius=9, fill=(240, 100, 53))
    draw.text((120, 144), "MODEL-BASED POWER SYSTEMS STUDY", font=regular, fill=(160, 182, 207))
    draw.text((120, 220), "Grid-forming BESS", font=title, fill=(255, 255, 255))
    draw.text((120, 318), "for data-centre", font=title, fill=(255, 255, 255))
    draw.text((120, 416), "resilience", font=title, fill=(255, 255, 255))
    draw.text((120, 528), "Campus controls · UPS ride-through", font=medium, fill=(211, 224, 239))
    draw.text((120, 572), "Islanding · protection · numerical verification", font=medium, fill=(211, 224, 239))
    draw.text((120, 626), "Synthetic loads · 50 Hz · averaged campus + separate switching module", font=small, fill=(153, 175, 200))

    # Existing MATLAB/PLECS project plot; no data are regenerated or reshaped.
    plot = Image.open(FIG / "phase3_1" / "Phase31_Extended_Disturbance_Sensitivity.png").convert("RGB")
    plot.thumbnail((1030, 470), Image.Resampling.LANCZOS)
    px, py = 1190, 140
    draw.rounded_rectangle((px - 14, py - 14, px + plot.width + 14, py + plot.height + 14), radius=18, fill=(248, 250, 252))
    image.paste(plot, (px, py))
    draw.text((px, py + plot.height + 27), "Executed PLECS UPS-module sag matrix · 15 cases", font=small, fill=(218, 229, 241))

    # Evidence cards.
    card_y, card_h, gap = 710, 178, 28
    card_w = (W - 2 * 120 - 3 * gap) // 4
    cards = [
        ("122 / 122", "configured regression checks"),
        ("53 / 53", "numerical-refinement screens"),
        ("360 / 360", "UPS-module sag checks"),
        ("24 + 79", "retained failures, separate records"),
    ]
    for idx, (value, label) in enumerate(cards):
        x = 120 + idx * (card_w + gap)
        draw.rounded_rectangle((x, card_y, x + card_w, card_y + card_h), radius=22, fill=(27, 53, 82), outline=(56, 85, 114), width=3)
        draw.text((x + 28, card_y + 32), value, font=metric, fill=(67, 180, 199))
        draw.text((x + 28, card_y + 106), label, font=small, fill=(224, 234, 245))

    # Simple vector architecture summary.
    y0 = 930
    draw.rounded_rectangle((120, y0, 1180, 1170), radius=20, fill=(27, 48, 75), outline=(67, 180, 199), width=3)
    draw.rounded_rectangle((1220, y0, 2280, 1170), radius=20, fill=(27, 48, 75), outline=(67, 180, 199), width=3)
    draw.text((154, y0 + 24), "CAMPUS STUDY · MATLAB / SIMULINK", font=font("arialbd.ttf", 30), fill=(255, 255, 255))
    draw.text((154, y0 + 78), "Utility → transformer → PCC/LV → GFM BESS → campus loads", font=medium, fill=(218, 229, 241))
    draw.text((154, y0 + 132), "GFL · droop · VSM · island/reclose supervisory cases", font=small, fill=(177, 196, 218))
    draw.text((1254, y0 + 24), "UPS MODULE BENCH · PLECS", font=font("arialbd.ttf", 30), fill=(255, 255, 255))
    draw.text((1254, y0 + 78), "Rectifier + battery/DC-DC → DC link → inverter/LC → critical load", font=medium, fill=(218, 229, 241))
    draw.text((1254, y0 + 132), "Standalone module · not electrically coupled to campus LV in PLECS", font=small, fill=(177, 196, 218))

    draw.text((120, 1290), "ISAAC OGUNS  ·  ELECTRICAL AND CONTROL ENGINEER", font=font("arialbd.ttf", 25), fill=(255, 255, 255))
    draw.text((1260, 1292), "SIMULATION ONLY · NO HARDWARE OR GRID-CODE VALIDATION", font=font("arial.ttf", 22), fill=(160, 182, 207))
    image.save(path, format="PNG", optimize=True)


def build_case_study(path: Path):
    from reportlab.pdfgen import canvas

    page = landscape(A4)
    c = canvas.Canvas(str(path), pagesize=page, pageCompression=1)
    w, h = page
    c.setFillColor(NAVY)
    c.rect(0, h - 50 * mm, w, 50 * mm, fill=1, stroke=0)
    c.setFillColor(ORANGE)
    c.rect(15 * mm, h - 18 * mm, 18 * mm, 2.3 * mm, fill=1, stroke=0)
    c.setFont(FONT_BOLD, 20)
    c.setFillColor(WHITE)
    c.drawString(15 * mm, h - 30 * mm, "Grid-forming BESS for data-centre resilience")
    c.setFont(FONT, 9)
    c.setFillColor(colors.HexColor("#DCE7F4"))
    c.drawString(15 * mm, h - 40 * mm, "Isaac Oguns  ·  MATLAB/Simulink R2024b  ·  PLECS Blockset  ·  Simulation-based study")

    metric_y = h - 76 * mm
    metric_w = 48 * mm
    for i, item in enumerate([
        ("122/122", "configured regression checks"),
        ("53/53", "refinement screens"),
        ("360/360", "module sag checks"),
        ("2.87–2.94%", "one-case phase THD"),
    ]):
        x = 15 * mm + i * (metric_w + 6 * mm)
        panel(c, x, metric_y, metric_w, 21 * mm, fill=PALE, stroke=colors.HexColor("#CCD7E2"), radius=5)
        c.setFillColor(BLUE)
        c.setFont(FONT_BOLD, 12)
        c.drawString(x + 4 * mm, metric_y + 13 * mm, item[0])
        para(c, item[1], x + 4 * mm, metric_y + 11 * mm, metric_w - 8 * mm, "PortSmall")

    # Left: system architecture.
    left_x = 15 * mm
    arch_y = 65 * mm
    arch_w = 146 * mm
    arch_h = 66 * mm
    draw_architecture(c, left_x, arch_y, arch_w, arch_h, dark=False)
    # Keep the schematic, equations, measured figure, and limitations in
    # separate horizontal bands so the one-page case study remains readable.
    panel(c, left_x, 43 * mm, arch_w, 19 * mm, fill=PALE, stroke=colors.HexColor("#CCD7E2"), radius=4)
    para(c, "Control equations", left_x + 3 * mm, 60 * mm, arch_w - 6 * mm, "PortH3")
    para(c, "GFM droop: ω* = ω0 − mp(P − P*); V* = V0 − nq(Q − Q*)", left_x + 3 * mm, 55 * mm, arch_w - 6 * mm, "PortSmall")
    para(c, "UPS DC link: Cdc·Vdc·dVdc/dt = Vdc(Irect + Ibat − Iinv) − Ploss", left_x + 3 * mm, 49 * mm, arch_w - 6 * mm, "PortSmall")

    # Right: actual project plot.
    plot_path = FIG / "phase3_1" / "Phase31_Extended_Disturbance_Sensitivity.png"
    add_img(c, plot_path, 168 * mm, 65 * mm, 118 * mm, 66 * mm, pad=4)
    para(c, "Executed sag matrix (module boundary)", 170 * mm, 61 * mm, 112 * mm, "PortH3")
    para(c, "15 cases across 15–100 ms and 0.20–0.70 pu residual utility voltage. Minimum module output: 0.998253 pu; peak battery discharge: 373.759 A / 258.612 kW, within assumed 450 A / 300 kW limits.", 170 * mm, 57 * mm, 112 * mm, "PortSmall")

    # Footer panel with evidence caveats.
    foot_y = 10 * mm
    panel(c, 15 * mm, foot_y, w - 30 * mm, 31 * mm, fill=colors.HexColor("#FFF7F1"), stroke=colors.HexColor("#F2C4AE"), radius=5)
    para(c, "Engineering disposition", 19 * mm, foot_y + 26 * mm, w - 38 * mm, "PortH3")
    caveat = ("Phase 2.1 has 24 retained failure records; the separate Phase 2.2/2.3 campaign has 79 failed check rows. "
              "No integrated campus-level PLECS BESS+UPS validation, hardware/HIL test, or grid-code/site qualification. "
              "The UPS bench uses an assumed 20 mF at 750 V; the separate Phase 2 BESS module uses 60 mF at 1,250 V. Neither is vendor-validated. No-go for deployment claims.")
    para(c, caveat, 19 * mm, foot_y + 16 * mm, w - 38 * mm, "PortSmall")
    c.setFont(FONT, 7)
    c.setFillColor(MUTED)
    c.drawString(15 * mm, 7 * mm, "Evidence: Phase 2.3 reconciliation report; Phase 3.1 numerical verification report; raw result records and CSV tables in the accompanying repository package.")
    c.save()


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    (ROOT / "assets" / "cover").mkdir(parents=True, exist_ok=True)
    report_sections = [
        ("Portfolio validation and evidence status", ROOT / "docs" / "portfolio" / "Portfolio_Final_Validation_Summary.md",
         (ROOT / "docs" / "portfolio" / "Portfolio_Final_Validation_Summary.md").read_text(encoding="utf-8")),
        ("Phase 2.3 model reconciliation and failure correction", ROOT / "docs" / "audit" / "Phase23_Model_Reconciliation_Failure_Correction_Validation.md",
         (ROOT / "docs" / "audit" / "Phase23_Model_Reconciliation_Failure_Correction_Validation.md").read_text(encoding="utf-8")),
        ("Phase 3.0 technical report", ROOT / "docs" / "reports" / "Phase3_Technical_Report_v0.4.1.md",
         (ROOT / "docs" / "reports" / "Phase3_Technical_Report_v0.4.1.md").read_text(encoding="utf-8")),
        ("Phase 3.1 numerical verification report", ROOT / "docs" / "reports" / "Phase3_1_Numerical_Verification_Report.md",
         (ROOT / "docs" / "reports" / "Phase3_1_Numerical_Verification_Report.md").read_text(encoding="utf-8")),
    ]
    report_sections[0] = (report_sections[0][0], report_sections[0][1], "# Portfolio validation and evidence status\n\n" + report_sections[0][2])
    report_path = OUT / "Portfolio_Technical_Validation_Report.pdf"
    build_markdown_pdf(report_path, "Technical validation report", report_sections, page_size=landscape(A4))

    guide_sections = [
        ("Beginner learning guide: Phase 3.1", None,
         (ROOT / "docs" / "learning" / "Phase3_1_Beginner_Learning_Guide.md").read_text(encoding="utf-8")),
        ("30 technical interview questions and detailed answers", None,
         (ROOT / "docs" / "learning" / "Phase3_1_Interview_QA_30.md").read_text(encoding="utf-8")),
    ]
    guide_path = ROOT / "docs" / "learning" / "Phase3_1_Learning_Guide_and_30_Interview_QA.pdf"
    build_markdown_pdf(guide_path, "Learning guide and interview questions", guide_sections, page_size=A4)

    build_case_study(OUT / "Grid_Forming_BESS_Technical_Case_Study.pdf")
    build_carousel(OUT / "Grid_Forming_BESS_LinkedIn_Carousel_6_Slides.pdf")
    draw_cover_png(ROOT / "assets" / "cover" / "Grid_Forming_BESS_Portfolio_Cover_2400x1350.png")

    print(f"Created: {report_path}")
    print(f"Created: {guide_path}")
    print(f"Created: {OUT / 'Grid_Forming_BESS_Technical_Case_Study.pdf'}")
    print(f"Created: {OUT / 'Grid_Forming_BESS_LinkedIn_Carousel_6_Slides.pdf'}")
    print(f"Created: {ROOT / 'assets' / 'cover' / 'Grid_Forming_BESS_Portfolio_Cover_2400x1350.png'}")


if __name__ == "__main__":
    main()
