"""
Dataset Quality Report Handler
GET /admin/reports/dataset-quality
Returns dataset growth timeline, merged vs rejected ratio, class distribution.
"""
import os
from datetime import datetime, timezone, timedelta
import boto3
from boto3.dynamodb.conditions import Key, Attr
from handlers.utils import decimal_to_number, cors_response, require_role

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')


def _parse_date(ts):
    """Extract YYYY-MM-DD from timestamp string or numeric."""
    try:
        if isinstance(ts, (int, float)):
            dt = datetime.fromtimestamp(float(ts), tz=timezone.utc)
        else:
            dt = datetime.fromisoformat(str(ts).replace('Z', '+00:00'))
        return dt.strftime('%Y-%m-%d')
    except Exception:
        return None


def _scan_by_status(table, status):
    items = []
    kwargs = {
        'IndexName': 'StatusTimestampIndex',
        'KeyConditionExpression': Key('status').eq(status),
        'ProjectionExpression': 'submission_id, dataset_folder, #ts',
        'ExpressionAttributeNames': {'#ts': 'timestamp'},
    }
    while True:
        resp = table.query(**kwargs)
        items.extend(resp.get('Items', []))
        if 'LastEvaluatedKey' not in resp:
            break
        kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']
    return items


def lambda_handler(event, context):
    _, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        table = dynamodb.Table(SUBMISSIONS_TABLE)

        merged_items = _scan_by_status(table, 'MERGED_TO_DATASET')
        rejected_items = _scan_by_status(table, 'DATASET_REJECTED')

        # Build 30-day timeline
        today = datetime.now(tz=timezone.utc).date()
        days = [(today - timedelta(days=i)).strftime('%Y-%m-%d') for i in range(29, -1, -1)]
        merged_by_day = {d: 0 for d in days}
        rejected_by_day = {d: 0 for d in days}

        for item in merged_items:
            d = _parse_date(item.get('timestamp'))
            if d and d in merged_by_day:
                merged_by_day[d] += 1

        for item in rejected_items:
            d = _parse_date(item.get('timestamp'))
            if d and d in rejected_by_day:
                rejected_by_day[d] += 1

        growth_timeline = [
            {'date': d, 'merged': merged_by_day[d], 'rejected': rejected_by_day[d]}
            for d in days
        ]

        # Class distribution from dataset_folder
        class_counts = {}
        for item in merged_items:
            folder = item.get('dataset_folder')
            if folder:
                class_counts[folder] = class_counts.get(folder, 0) + 1

        total_merged = len(merged_items)
        total_rejected = len(rejected_items)
        total = total_merged + total_rejected

        class_distribution = sorted(
            [
                {
                    'species': species,
                    'count': count,
                    'percentage': round(count / total_merged * 100, 1) if total_merged > 0 else 0,
                }
                for species, count in class_counts.items()
            ],
            key=lambda x: x['count'],
            reverse=True,
        )

        # Class balance: flag if max > 3x min
        imbalance_warning = False
        if len(class_distribution) > 1:
            max_count = class_distribution[0]['count']
            min_count = class_distribution[-1]['count']
            imbalance_warning = max_count > min_count * 3

        return cors_response(200, {
            'growth_timeline': growth_timeline,
            'total_merged': total_merged,
            'total_rejected': total_rejected,
            'merge_rate': round(total_merged / total * 100, 1) if total > 0 else 0,
            'class_distribution': class_distribution,
            'imbalance_warning': imbalance_warning,
            'species_count': len(class_counts),
        })

    except Exception as e:
        print(f"Error generating dataset quality report: {e}")
        return cors_response(500, {'error': 'Failed to generate dataset quality report'})
