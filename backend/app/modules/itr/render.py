"""Report files (FR-ITR-04, D-32): CSV (UTF-8 with BOM, opens in spreadsheet apps) and PDF (Noto Naskh
Arabic + Roboto, right-to-left for Arabic), in the owner's language, from the stored figures only."""

from __future__ import annotations

import csv
import io
from pathlib import Path
from typing import Any

from fpdf import FPDF
from fpdf.fonts import FontFace

FONTS = Path(__file__).resolve().parents[2] / "assets" / "fonts"

# Formulas and units in the report's language (the stored figures keep the English formula).
FORMULA = {
    "EN": {"MEALS": "food kg ÷ kg per meal", "FOOD_WASTE_AVOIDED": "food kg × waste factor for the category",
           "CO2_AVOIDED": "food kg × CO₂ factor for the category", "ESTIMATED_KG": "pieces or boxes × average kg for the category"},
    "AR": {"MEALS": "كغ الطعام ÷ كغ لكل وجبة", "FOOD_WASTE_AVOIDED": "كغ الطعام × معامل الهدر للفئة",
           "CO2_AVOIDED": "كغ الطعام × معامل ثاني أكسيد الكربون للفئة", "ESTIMATED_KG": "القطع أو العلب × متوسط الوزن للفئة"},
}
UNIT = {"EN": {"meals": "meals", "kg": "kg", "kg CO₂": "kg CO₂"}, "AR": {"meals": "وجبة", "kg": "كغ", "kg CO₂": "كغ CO₂"}}

T = {
    "EN": {
        "title_org": "Impact report", "title_platform": "Platform impact report", "period": "Period", "generated": "Generated",
        "confirmed": "Donations confirmed", "completed": "Donations completed", "cancelled": "Donations cancelled",
        "completion_rate": "Completion rate", "available_offers": "Available offers", "active_requests": "Active requests",
        "verified": "Verified totals (completed donations)", "estimated": "Estimates", "unit": "Unit", "category": "Category",
        "quantity": "Quantity", "metric": "Figure", "value": "Value", "formula": "Formula", "factors": "Factors",
        "label_verified": "Verified", "label_estimated": "Estimated", "accounts": "Accounts by type and status",
        "org_type": "Type", "status": "Status", "count": "Count", "none": "None", "from": "From", "to": "To",
    },
    "AR": {
        "title_org": "تقرير الأثر", "title_platform": "تقرير أثر المنصة", "period": "الفترة", "generated": "تاريخ الإنشاء",
        "confirmed": "التبرعات المؤكدة", "completed": "التبرعات المكتملة", "cancelled": "التبرعات الملغاة",
        "completion_rate": "نسبة الإكمال", "available_offers": "العروض المتاحة", "active_requests": "الطلبات النشطة",
        "verified": "المجاميع المؤكدة (تبرعات مكتملة)", "estimated": "التقديرات", "unit": "الوحدة", "category": "الفئة",
        "quantity": "الكمية", "metric": "المؤشر", "value": "القيمة", "formula": "المعادلة", "factors": "المعاملات",
        "label_verified": "مؤكد", "label_estimated": "تقديري", "accounts": "الحسابات حسب النوع والحالة",
        "org_type": "النوع", "status": "الحالة", "count": "العدد", "none": "لا يوجد", "from": "من", "to": "إلى",
    },
}

NAMES = {
    "EN": {"KG": "kg", "PIECES": "pieces", "BOXES": "boxes", "LITRES": "litres",
           "COOKED_FOOD": "Cooked food", "PACKAGED_FOOD": "Packaged food", "FRESH_PRODUCE": "Fresh produce", "CLOTHING": "Clothing",
           "CLEANING_SUPPLIES": "Cleaning supplies", "FURNITURE": "Furniture", "SCHOOL_SUPPLIES": "School supplies",
           "HYGIENE_PRODUCTS": "Hygiene products", "OTHER": "Other", "MEALS": "Meals", "FOOD_WASTE_AVOIDED": "Food waste avoided",
           "CO2_AVOIDED": "CO₂ avoided", "ESTIMATED_KG": "Estimated kg", "DONATOR": "Donator", "RECEIVER": "Receiver",
           "VOLUNTEER_PROVIDER": "Volunteer provider", "PENDING": "Pending", "APPROVED": "Approved", "REJECTED": "Rejected",
           "SUSPENDED": "Suspended", "DEACTIVATED": "Deactivated"},
    "AR": {"KG": "كغ", "PIECES": "قطعة", "BOXES": "علبة", "LITRES": "لتر",
           "COOKED_FOOD": "طعام مطبوخ", "PACKAGED_FOOD": "طعام معلّب", "FRESH_PRODUCE": "منتجات طازجة", "CLOTHING": "ملابس",
           "CLEANING_SUPPLIES": "مواد تنظيف", "FURNITURE": "أثاث", "SCHOOL_SUPPLIES": "لوازم مدرسية",
           "HYGIENE_PRODUCTS": "منتجات النظافة الشخصية", "OTHER": "أخرى", "MEALS": "وجبات", "FOOD_WASTE_AVOIDED": "هدر الطعام المتجنَّب",
           "CO2_AVOIDED": "ثاني أكسيد الكربون المتجنَّب", "ESTIMATED_KG": "كغ تقديرية", "DONATOR": "متبرع", "RECEIVER": "جمعية",
           "VOLUNTEER_PROVIDER": "مقدّم تطوع", "PENDING": "قيد المراجعة", "APPROVED": "معتمد", "REJECTED": "مرفوض",
           "SUSPENDED": "موقوف", "DEACTIVATED": "معطّل"},
}


def _n(lang: str, code: str | None) -> str:
    return "—" if code is None else NAMES[lang].get(code, code)


def _factors_text(e: dict[str, Any]) -> str:
    return "; ".join(f"{f['kind']} = {f['value']} {f['unit']} ({f['source']}, {f['effective_date']})" for f in e["factors"])


def sections(figures: dict[str, Any], scope: str, lang: str, created: str) -> list[tuple[str, list[str], list[list[str]]]]:
    """(heading, columns, rows) for both formats, from the stored figures only."""
    t = T[lang]
    summary = [[t["from"], figures["from"]], [t["to"], figures["to"]], [t["generated"], created],
               [t["confirmed"], str(figures["donations_confirmed"])], [t["completed"], str(figures["donations_completed"])]]
    if scope == "PLATFORM":
        rate = figures.get("completion_rate")
        summary += [[t["completion_rate"], "—" if rate is None else f"{round(rate * 100, 2)}%"],
                    [t["available_offers"], str(figures["available_offers"])], [t["active_requests"], str(figures["active_requests"])]]
    else:
        summary.append([t["cancelled"], str(figures["donations_cancelled"])])
    out = [(t["title_platform"] if scope == "PLATFORM" else t["title_org"], ["", ""], summary)]
    if scope == "PLATFORM":
        out.append((t["accounts"], [t["org_type"], t["status"], t["count"]],
                    [[_n(lang, a["org_type"]), _n(lang, a["status"]), str(a["count"])] for a in figures["accounts_by_type_and_status"]]))
    out.append((t["verified"], [t["unit"], t["category"], t["quantity"], ""],
                [[_n(lang, v["unit"]), _n(lang, v["category"]), v["quantity"], t["label_verified"]] for v in figures["verified_totals"]]))
    out.append((t["estimated"], [t["metric"], t["category"], t["value"], t["formula"], t["factors"], ""],
                [[_n(lang, e["metric"]), _n(lang, e["category"]), e["value"] + " " + UNIT[lang].get(e["unit"], e["unit"]),
                  FORMULA[lang].get(e["metric"], e["formula"]), _factors_text(e), t["label_estimated"]]
                 for e in figures["estimates"]]))
    return out


def render_csv(figures: dict[str, Any], scope: str, lang: str, created: str) -> bytes:
    buf = io.StringIO()
    w = csv.writer(buf)
    for heading, cols, rows in sections(figures, scope, lang, created):
        w.writerow([heading])
        if any(cols):
            w.writerow(cols)
        for r in rows or [[T[lang]["none"]]]:
            w.writerow(r)
        w.writerow([])
    return "﻿".encode() + buf.getvalue().encode("utf-8")


def render_pdf(figures: dict[str, Any], scope: str, lang: str, created: str) -> bytes:
    pdf = FPDF()
    pdf.add_page()
    pdf.add_font("naskh", fname=str(FONTS / "NotoNaskhArabic-Regular.ttf"))
    pdf.add_font("roboto", fname=str(FONTS / "Roboto-Regular.ttf"))
    rtl = lang == "AR"
    pdf.set_font("naskh" if rtl else "roboto", size=10)
    pdf.set_fallback_fonts(["roboto", "naskh"])
    pdf.set_text_shaping(use_shaping_engine=True, direction="rtl" if rtl else "ltr", script="arab" if rtl else "latn",
                         language="ar" if rtl else "en")
    align = "R" if rtl else "L"
    for i, (heading, cols, rows) in enumerate(sections(figures, scope, lang, created)):
        pdf.set_font_size(16 if i == 0 else 12)
        pdf.cell(text=heading, new_x="LMARGIN", new_y="NEXT", align=align)
        pdf.set_font_size(9)
        body = rows or [[T[lang]["none"]]]
        width = max(len(cols), max(len(r) for r in body))
        with pdf.table(headings_style=FontFace(emphasis="", fill_color=(230, 236, 233)), first_row_as_headings=any(cols),
                       text_align=align) as table:
            for r in ([cols] if any(cols) else []) + body:
                cells = list(reversed(r)) if rtl else list(r)
                row = table.row()
                for c in cells + [""] * (width - len(cells)):
                    row.cell(c)
        pdf.ln(4)
    return bytes(pdf.output())
