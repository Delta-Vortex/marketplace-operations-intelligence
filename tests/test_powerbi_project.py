"""Static checks on the Power BI project files. They do not replace opening the report."""
import json
import re

from conftest import ROOT

PROJECT = ROOT / "powerbi"
TABLES = PROJECT / "MarketplaceOperations.SemanticModel" / "definition" / "tables"
PAGES = PROJECT / "MarketplaceOperations.Report" / "definition" / "pages"


def model_fields() -> set:
    fields = set()
    for file in TABLES.glob("*.tmdl"):
        for name in re.findall(r"^\t(?:column|measure) (?:'([^']+)'|(\S+))", file.read_text(encoding="utf-8"), re.M):
            fields.add((file.stem, name[0] or name[1]))
    return fields


def used_fields(node):
    if isinstance(node, dict):
        source = node.get("Expression", {}).get("SourceRef", {}) if isinstance(node.get("Expression"), dict) else {}
        if "Property" in node and "Entity" in source:
            yield source["Entity"], node["Property"]
        for value in node.values():
            yield from used_fields(value)
    elif isinstance(node, list):
        for value in node:
            yield from used_fields(value)


def visuals():
    return {file: json.loads(file.read_text(encoding="utf-8")) for file in PAGES.glob("*/visuals/*/visual.json")}


def test_report_has_at_least_four_pages():
    order = json.loads((PAGES / "pages.json").read_text(encoding="utf-8"))["pageOrder"]
    assert len(order) >= 4 and all((PAGES / name / "page.json").exists() for name in order)


def test_every_field_in_a_visual_exists_in_the_model():
    missing = {field for visual in visuals().values() for field in used_fields(visual)} - model_fields()
    assert missing == set()


def test_date_region_category_and_seller_filters_are_on_every_page():
    for page in (p for p in PAGES.iterdir() if p.is_dir()):
        fields = {f for file, v in visuals().items() if file.parts[-4] == page.name and v["visual"]["visualType"] == "slicer" for f in used_fields(v)}
        assert {("DimDate", "Month"), ("DimState", "Region"), ("DimState", "State"), ("DimCategory", "Category"), ("DimSeller", "Seller")} <= fields


def test_every_displayed_measure_is_in_the_reconciliation():
    export = (PROJECT / "MarketplaceOperations.SemanticModel" / "DAXQueries" / "Reconciliation export.dax").read_text(encoding="utf-8")
    displayed = {name for visual in visuals().values() for table, name in used_fields(visual) if table == "_Measures"}
    assert {name for name in displayed if f"[{name}]" not in export} == set()


def test_visuals_do_not_overlap():
    for page in (p for p in PAGES.iterdir() if p.is_dir()):
        boxes = [(f.parts[-2], v["position"]) for f, v in visuals().items() if f.parts[-4] == page.name]
        for i, (a, p) in enumerate(boxes):
            for b, q in boxes[i + 1:]:
                apart = (p["x"] + p["width"] <= q["x"] or q["x"] + q["width"] <= p["x"]
                         or p["y"] + p["height"] <= q["y"] or q["y"] + q["height"] <= p["y"])
                assert apart, f"{page.name}: {a} overlaps {b}"
