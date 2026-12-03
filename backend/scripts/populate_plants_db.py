"""
Populate Plants Database with 500 Species
Batch writes plant information to DynamoDB from CSV file

Updated CSV Format:
No., Scientific Name, Common Name, Toxicity Category, Physical Description, Primary Uses, Edibility Status
"""

import boto3
import csv
import re
import sys
from decimal import Decimal

# AWS Configuration
REGION = 'ap-southeast-1'
TABLE_NAME = 'PlanToxiFindPlants'

dynamodb = boto3.resource('dynamodb', region_name=REGION)
table = dynamodb.Table(TABLE_NAME)

TOXICITY_COLUMN_ALIASES = ('Toxicity Category', 'Toxicity')


def get_row_value(row, *column_names):
    """Return the first matching CSV value for the provided column aliases."""
    for column_name in column_names:
        if column_name in row and row[column_name] is not None:
            return row[column_name]
    return ''


def parse_toxicity_category(raw):
    """
    Parse 'Toxicity Category' into toxic_level, danger_level, how_toxic, is_dangerous.

    Examples:
        'Safe' -> safe
        'Low (Sap irritant)' -> caution
        'Moderate (Oxalates)' -> caution
        'Moderate/High (Seeds raw)' -> toxic
        'High (Fatal if eaten)' -> toxic
        'Safe/Edible' -> safe
    """
    raw = (raw or '').strip()
    normalized = raw.lower()

    if not normalized:
        return 'caution', 'Caution', '', False

    # The revised dataset uses long prose values like:
    # "High (All parts) highly toxic..." instead of only "High (...)".
    # Keep the full detail for display, but classify from the leading severity.
    if normalized.startswith(('safe', 'safe/edible')):
        return 'safe', 'Safe', raw, False
    elif normalized.startswith(('moderate/high', 'high')):
        return 'toxic', 'Toxic', raw, True
    elif normalized.startswith('moderate') or normalized.startswith('(moderate)'):
        return 'caution', 'Caution', raw, True
    elif normalized.startswith(('low/moderate', 'low')):
        return 'caution', 'Caution', raw, False
    else:
        # Fallback for unexpected values
        return 'caution', 'Caution', raw, False


def parse_common_names(raw):
    """
    Parse common name into a display name and a searchable array.

    Examples:
        'San Francisco (Croton)' -> 'San Francisco (Croton)', ['san francisco', 'croton']
        'Adelfa (Oleander)' -> 'Adelfa (Oleander)', ['adelfa', 'oleander']
        'Gumamela' -> 'Gumamela', ['gumamela']
        'Kantutay / Lantana' -> 'Kantutay / Lantana', ['kantutay', 'lantana']
    """
    display = raw.strip()
    names = set()

    # Extract parenthetical names
    paren = re.findall(r'\(([^)]+)\)', display)
    for p in paren:
        names.add(p.strip().lower())

    # Get base name without parenthetical
    base = re.sub(r'\s*\([^)]*\)', '', display).strip()

    # Split on / for alternate names
    for part in base.split('/'):
        cleaned = part.strip()
        if cleaned:
            names.add(cleaned.lower())

    return display, list(names)


def load_plants_from_csv(csv_file):
    """Load plants from the updated CSV and batch write to DynamoDB."""

    with open(csv_file, 'r', encoding='utf-8') as f:
        reader = csv.DictReader(f)

        batch = []
        total_count = 0
        success_count = 0

        for row in reader:
            try:
                scientific_name = row['Scientific Name'].strip()
                common_display, common_names_arr = parse_common_names(row['Common Name'])
                toxic_level, danger_level, how_toxic, is_dangerous = parse_toxicity_category(
                    get_row_value(row, *TOXICITY_COLUMN_ALIASES)
                )

                item = {
                    'scientific_name': scientific_name,
                    'common_name': common_display,
                    'common_names': common_names_arr,
                    'toxic_level': toxic_level,
                    'danger_level': danger_level,
                    'how_toxic': how_toxic,
                    'is_dangerous': is_dangerous,
                    'description': get_row_value(row, 'Physical Description').strip(),
                    'primary_uses': get_row_value(row, 'Primary Uses').strip(),
                    'edibility_status': get_row_value(row, 'Edibility Status').strip(),
                }

                batch.append(item)
                total_count += 1

                # Batch write every 25 items (DynamoDB batch limit)
                if len(batch) == 25:
                    success_count += write_batch(batch)
                    batch = []
                    print(f"Progress: {total_count} plants processed, {success_count} written")

            except Exception as e:
                print(f"Error processing row {total_count + 1}: {e}")
                print(f"Row data: {row}")
                continue

        # Write remaining items
        if batch:
            success_count += write_batch(batch)
            print(f"Progress: {total_count} plants processed, {success_count} written")

        print(f"\n{'='*60}")
        print(f"Database Population Complete!")
        print(f"{'='*60}")
        print(f"Total plants processed: {total_count}")
        print(f"Successfully written: {success_count}")
        print(f"Failed: {total_count - success_count}")
        print(f"{'='*60}")


def write_batch(items):
    """Batch write to DynamoDB."""
    try:
        with table.batch_writer() as writer:
            for item in items:
                writer.put_item(Item=item)
        return len(items)
    except Exception as e:
        print(f"Error writing batch: {e}")
        return 0


def dry_run(csv_file, count=5):
    """Preview parsed output without writing to DynamoDB."""
    with open(csv_file, 'r', encoding='utf-8') as f:
        reader = csv.DictReader(f)
        for i, row in enumerate(reader):
            if i >= count:
                break
            scientific_name = row['Scientific Name'].strip()
            common_display, common_names_arr = parse_common_names(row['Common Name'])
            toxic_level, danger_level, how_toxic, is_dangerous = parse_toxicity_category(
                get_row_value(row, *TOXICITY_COLUMN_ALIASES)
            )
            print(f"\n--- Plant {i+1}: {scientific_name} ---")
            print(f"  common_name:      {common_display}")
            print(f"  common_names:     {common_names_arr}")
            print(f"  toxic_level:      {toxic_level}")
            print(f"  danger_level:     {danger_level}")
            print(f"  how_toxic:        {how_toxic}")
            print(f"  is_dangerous:     {is_dangerous}")
            print(f"  description:      {get_row_value(row, 'Physical Description').strip()[:80]}...")
            print(f"  primary_uses:     {get_row_value(row, 'Primary Uses').strip()[:80]}")
            print(f"  edibility_status: {get_row_value(row, 'Edibility Status').strip()}")


def main():
    import argparse

    parser = argparse.ArgumentParser(description='Populate Plants Database (Updated CSV)')
    parser.add_argument('--csv', type=str, required=True, help='Path to CSV file')
    parser.add_argument('--dry-run', action='store_true', help='Preview parsing without writing to DB')
    parser.add_argument('--preview-count', type=int, default=5, help='Number of rows to preview in dry-run')

    args = parser.parse_args()

    if args.dry_run:
        print(f"DRY RUN: Previewing {args.preview_count} rows from {args.csv}...\n")
        dry_run(args.csv, args.preview_count)
    else:
        print(f"Loading plants from {args.csv}...")
        load_plants_from_csv(args.csv)


if __name__ == '__main__':
    main()
