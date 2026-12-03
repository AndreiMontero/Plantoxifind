"""
Extract embedded plant reference images from the revised Excel workbook,
upload them to S3, and store their public URLs in DynamoDB.

Dry run:
    python backend/scripts/upload_plant_reference_images.py --xlsx "dataset/Revised 2 DATASET.xlsx" --dry-run

Upload:
    python backend/scripts/upload_plant_reference_images.py --xlsx "dataset/Revised 2 DATASET.xlsx"
"""

import argparse
import csv
import io
import json
import os
import posixpath
import re
import time
import urllib.request
import zipfile
from collections import defaultdict
from pathlib import Path
from xml.etree import ElementTree as ET

import boto3
from PIL import Image
from PIL import ImageFile


REGION = os.environ.get("AWS_REGION", "ap-southeast-1")
TABLE_NAME = "PlanToxiFindPlants"
BUCKET_NAME = os.environ.get("UPLOAD_BUCKET", "your-plant-toxifind-uploads-bucket")
S3_PREFIX = "plant-references"

ImageFile.LOAD_TRUNCATED_IMAGES = True

NS = {
    "main": "http://schemas.openxmlformats.org/spreadsheetml/2006/main",
    "xdr": "http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing",
    "a": "http://schemas.openxmlformats.org/drawingml/2006/main",
    "r": "http://schemas.openxmlformats.org/officeDocument/2006/relationships",
}


def col_number(cell_ref):
    match = re.match(r"([A-Z]+)", cell_ref)
    if not match:
        return 0
    value = 0
    for char in match.group(1):
        value = value * 26 + ord(char) - 64
    return value


def sanitize_name(name):
    cleaned = re.sub(r"[^A-Za-z0-9._-]+", "_", name.strip())
    return cleaned.strip("_") or "unknown"


def content_type_for(path):
    ext = Path(path).suffix.lower()
    if ext in (".jpg", ".jpeg"):
        return "image/jpeg"
    if ext == ".png":
        return "image/png"
    if ext == ".webp":
        return "image/webp"
    return "application/octet-stream"


def read_shared_strings(zip_file):
    if "xl/sharedStrings.xml" not in zip_file.namelist():
        return []

    root = ET.fromstring(zip_file.read("xl/sharedStrings.xml"))
    strings = []
    for item in root.findall("main:si", NS):
        strings.append("".join(text.text or "" for text in item.findall(".//main:t", NS)))
    return strings


def read_workbook_sheets(zip_file):
    workbook = ET.fromstring(zip_file.read("xl/workbook.xml"))
    rels = ET.fromstring(zip_file.read("xl/_rels/workbook.xml.rels"))
    rel_targets = {rel.attrib["Id"]: rel.attrib["Target"] for rel in rels}

    sheets = []
    for sheet in workbook.findall("main:sheets/main:sheet", NS):
        if sheet.attrib.get("state", "visible") != "visible":
            continue

        rel_id = sheet.attrib["{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"]
        target = rel_targets[rel_id]
        sheet_path = "xl/" + target.lstrip("/") if not target.startswith("xl/") else target
        sheets.append((sheet.attrib["name"], posixpath.normpath(sheet_path)))
    return sheets


def read_sheet_rows(zip_file, sheet_path, shared_strings):
    root = ET.fromstring(zip_file.read(sheet_path))
    rows = {}
    formulas = {}

    for row in root.findall("main:sheetData/main:row", NS):
        row_number = int(row.attrib["r"])
        values = {}
        row_formulas = {}
        for cell in row.findall("main:c", NS):
            column = col_number(cell.attrib.get("r", ""))
            formula_node = cell.find("main:f", NS)
            value_node = cell.find("main:v", NS)
            cell_type = cell.attrib.get("t")

            if formula_node is not None and formula_node.text:
                row_formulas[column] = formula_node.text

            if value_node is None:
                value = ""
            elif cell_type == "s":
                value = shared_strings[int(value_node.text)]
            else:
                value = value_node.text or ""

            values[column] = value
        rows[row_number] = values
        if row_formulas:
            formulas[row_number] = row_formulas

    return root, rows, formulas


def read_relationships(zip_file, rels_path):
    if rels_path not in zip_file.namelist():
        return {}

    rels_root = ET.fromstring(zip_file.read(rels_path))
    return {rel.attrib["Id"]: rel.attrib["Target"] for rel in rels_root}


def extract_image_map(xlsx_path):
    """
    Returns:
        dict scientific_name -> list of image entries:
        { "source": "xl/media/image1.png", "sheet": "...", "row": 2, "column": 8 }
    """
    plant_images = defaultdict(list)
    seen_per_plant = defaultdict(set)

    with zipfile.ZipFile(xlsx_path) as zip_file:
        shared_strings = read_shared_strings(zip_file)
        sheets = read_workbook_sheets(zip_file)

        for sheet_name, sheet_path in sheets:
            sheet_root, rows, formulas = read_sheet_rows(zip_file, sheet_path, shared_strings)
            drawing_node = sheet_root.find("main:drawing", NS)
            if drawing_node is not None:
                sheet_dir = posixpath.dirname(sheet_path)
                sheet_rels_path = posixpath.join(sheet_dir, "_rels", posixpath.basename(sheet_path) + ".rels")
                sheet_rels = read_relationships(zip_file, sheet_rels_path)
                drawing_rel_id = drawing_node.attrib[
                    "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id"
                ]
                drawing_target = sheet_rels.get(drawing_rel_id)
                if drawing_target:
                    drawing_path = posixpath.normpath(posixpath.join(sheet_dir, drawing_target))
                    drawing_dir = posixpath.dirname(drawing_path)
                    drawing_rels_path = posixpath.join(drawing_dir, "_rels", posixpath.basename(drawing_path) + ".rels")
                    drawing_rels = read_relationships(zip_file, drawing_rels_path)
                    image_targets = {
                        rel_id: posixpath.normpath(posixpath.join(drawing_dir, target))
                        for rel_id, target in drawing_rels.items()
                    }

                    drawing_root = ET.fromstring(zip_file.read(drawing_path))
                    anchors = []
                    for anchor_type in ("twoCellAnchor", "oneCellAnchor"):
                        anchors.extend(drawing_root.findall(f"xdr:{anchor_type}", NS))

                    for anchor in anchors:
                        from_node = anchor.find("xdr:from", NS)
                        blip_node = anchor.find(".//a:blip", NS)
                        if from_node is None or blip_node is None:
                            continue

                        row_number = int(from_node.find("xdr:row", NS).text) + 1
                        column_number = int(from_node.find("xdr:col", NS).text) + 1
                        rel_id = blip_node.attrib.get(
                            "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}embed"
                        )
                        image_path = image_targets.get(rel_id)
                        scientific_name = rows.get(row_number, {}).get(2, "").strip()

                        if not image_path or not scientific_name or scientific_name == "Scientific Name":
                            continue

                        duplicate_key = (image_path, sheet_name, row_number, column_number)
                        if duplicate_key in seen_per_plant[scientific_name]:
                            continue

                        seen_per_plant[scientific_name].add(duplicate_key)
                        plant_images[scientific_name].append(
                            {
                                "source": image_path,
                                "source_type": "embedded",
                                "sheet": sheet_name,
                                "row": row_number,
                                "column": column_number,
                            }
                        )

            for row_number, row_formulas in formulas.items():
                scientific_name = rows.get(row_number, {}).get(2, "").strip()
                if not scientific_name or scientific_name == "Scientific Name":
                    continue

                for column_number, formula in row_formulas.items():
                    image_url = parse_image_formula(formula)
                    if not image_url:
                        continue

                    duplicate_key = (image_url, sheet_name, row_number, column_number)
                    if duplicate_key in seen_per_plant[scientific_name]:
                        continue

                    seen_per_plant[scientific_name].add(duplicate_key)
                    plant_images[scientific_name].append(
                        {
                            "url": image_url,
                            "source_type": "image_formula",
                            "sheet": sheet_name,
                            "row": row_number,
                            "column": column_number,
                        }
                    )


    return dict(plant_images)


def parse_image_formula(formula):
    match = re.search(r'(?:^|=)(?:_xlfn\.)?IMAGE\(\s*"([^"]+)"', formula or "", re.IGNORECASE)
    return match.group(1) if match else None


def convert_image_to_jpeg(zip_file, image_path, max_size, quality):
    with Image.open(io.BytesIO(zip_file.read(image_path))) as image:
        image = image.convert("RGBA")
        image.thumbnail((max_size, max_size))

        background = Image.new("RGB", image.size, (255, 255, 255))
        background.paste(image, mask=image.getchannel("A"))

        output = io.BytesIO()
        background.save(output, format="JPEG", quality=quality, optimize=True)
        return output.getvalue()


def download_image_to_jpeg(image_url, max_size, quality):
    request = urllib.request.Request(
        image_url,
        headers={"User-Agent": "Mozilla/5.0"},
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        image_data = response.read()

    with Image.open(io.BytesIO(image_data)) as image:
        image = image.convert("RGBA")
        image.thumbnail((max_size, max_size))

        background = Image.new("RGB", image.size, (255, 255, 255))
        background.paste(image, mask=image.getchannel("A"))

        output = io.BytesIO()
        background.save(output, format="JPEG", quality=quality, optimize=True)
        return output.getvalue()


def load_csv_names(csv_path):
    if not csv_path:
        return None

    with open(csv_path, "r", encoding="utf-8-sig", newline="") as file:
        return {
            row.get("Scientific Name", "").strip()
            for row in csv.DictReader(file)
            if row.get("Scientific Name", "").strip()
        }


def build_upload_plan(xlsx_path, csv_path=None):
    plant_images = extract_image_map(xlsx_path)
    allowed_names = load_csv_names(csv_path)

    if allowed_names is not None:
        plant_images = {
            name: images for name, images in plant_images.items() if name in allowed_names
        }

    return plant_images


def filter_to_names(plant_images, names):
    if not names:
        return plant_images

    wanted = {name.strip().lower() for name in names if name.strip()}
    return {
        name: images
        for name, images in plant_images.items()
        if name.lower() in wanted
    }


def public_s3_url(bucket, key):
    return f"https://{bucket}.s3.amazonaws.com/{key}"


def upload_and_update(args, plant_images):
    s3_client = boto3.client("s3", region_name=args.region)
    dynamodb = boto3.resource("dynamodb", region_name=args.region)
    table = dynamodb.Table(args.table)

    manifest = {
        "xlsx": args.xlsx,
        "bucket": args.bucket,
        "table": args.table,
        "prefix": args.prefix,
        "started_at": int(time.time()),
        "plants": {},
    }

    with zipfile.ZipFile(args.xlsx) as zip_file:
        for plant_index, (scientific_name, images) in enumerate(sorted(plant_images.items()), start=1):
            safe_name = sanitize_name(scientific_name)
            urls = []

            for image_index, image_info in enumerate(images, start=1):
                if image_info.get("url"):
                    image_bytes = download_image_to_jpeg(
                        image_info["url"],
                        max_size=args.max_size,
                        quality=args.quality,
                    )
                else:
                    image_bytes = convert_image_to_jpeg(
                        zip_file,
                        image_info["source"],
                        max_size=args.max_size,
                        quality=args.quality,
                    )
                key = f"{args.prefix}/{safe_name}/reference_{image_index}.jpg"

                s3_client.put_object(
                    Bucket=args.bucket,
                    Key=key,
                    Body=image_bytes,
                    ContentType="image/jpeg",
                    CacheControl="public, max-age=31536000",
                )
                urls.append(public_s3_url(args.bucket, key))

            table.update_item(
                Key={"scientific_name": scientific_name},
                UpdateExpression="SET image_references = :images",
                ExpressionAttributeValues={":images": urls},
            )

            manifest["plants"][scientific_name] = {
                "image_count": len(urls),
                "urls": urls,
            }
            print(f"[{plant_index}/{len(plant_images)}] {scientific_name}: {len(urls)} images")

    output_dir = Path(args.manifest_dir)
    output_dir.mkdir(parents=True, exist_ok=True)
    manifest_path = output_dir / f"plant_reference_images_manifest-{time.strftime('%Y%m%d-%H%M%S')}.json"
    manifest_path.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"\nManifest saved: {manifest_path}")


def print_summary(plant_images):
    total_images = sum(len(images) for images in plant_images.values())
    print(f"Plants with images: {len(plant_images)}")
    print(f"Images mapped: {total_images}")
    print("\nFirst 15 mappings:")
    for name, images in list(sorted(plant_images.items()))[:15]:
        print(f"  {name}: {len(images)} image(s)")


def main():
    parser = argparse.ArgumentParser(description="Upload embedded Excel plant reference images to S3/DynamoDB")
    parser.add_argument("--xlsx", required=True, help="Path to Revised 2 DATASET.xlsx")
    parser.add_argument("--csv", help="Optional CSV path; when set, only plants in this CSV are processed")
    parser.add_argument("--bucket", default=BUCKET_NAME, help="S3 bucket for reference images")
    parser.add_argument("--prefix", default=S3_PREFIX, help="S3 key prefix")
    parser.add_argument("--table", default=TABLE_NAME, help="DynamoDB table name")
    parser.add_argument("--region", default=REGION, help="AWS region")
    parser.add_argument("--max-size", type=int, default=900, help="Max image width/height in pixels")
    parser.add_argument("--quality", type=int, default=82, help="JPEG quality")
    parser.add_argument("--manifest-dir", default="backend/backups", help="Where to save upload manifest")
    parser.add_argument("--only", action="append", default=[], help="Only process this scientific name; repeatable")
    parser.add_argument("--dry-run", action="store_true", help="Only print what would be uploaded")
    args = parser.parse_args()

    plant_images = build_upload_plan(args.xlsx, args.csv)
    plant_images = filter_to_names(plant_images, args.only)
    print_summary(plant_images)

    if args.dry_run:
        print("\nDRY RUN: no S3 uploads or DynamoDB updates were made.")
        return

    upload_and_update(args, plant_images)


if __name__ == "__main__":
    main()
