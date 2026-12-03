"""
Expert Activity Report Handler
GET /admin/reports/expert-activity
Returns per-expert review counts, avg review time, and last activity.
"""
import os
import boto3
from boto3.dynamodb.conditions import Attr
from handlers.utils import cors_response, require_role

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')


def _parse_timestamp(ts):
    """Return timestamp as float seconds. Accepts ISO string or numeric."""
    if ts is None:
        return None
    try:
        if isinstance(ts, (int, float)):
            return float(ts)
        from datetime import datetime, timezone
        dt = datetime.fromisoformat(str(ts).replace('Z', '+00:00'))
        return dt.timestamp()
    except Exception:
        return None


def lambda_handler(event, context):
    _, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        table = dynamodb.Table(SUBMISSIONS_TABLE)

        # Scan for reviewed submissions. Current expert reviews are stored in
        # expert_review.expert_id / verified_at; older flows used reviewed_by / reviewed_at.
        items = []
        scan_kwargs = {
            'FilterExpression': Attr('expert_review').exists() | Attr('reviewed_by').exists(),
            'ProjectionExpression': (
                'submission_id, expert_review, verified_at, reviewed_by, '
                'reviewed_at, #ts, #st'
            ),
            'ExpressionAttributeNames': {'#ts': 'timestamp', '#st': 'status'},
        }
        while True:
            resp = table.scan(**scan_kwargs)
            items.extend(resp.get('Items', []))
            if 'LastEvaluatedKey' not in resp:
                break
            scan_kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']

        # Group by reviewer
        experts = {}
        for item in items:
            expert_review = item.get('expert_review') or {}
            reviewer = expert_review.get('expert_id') or item.get('reviewed_by')
            if not reviewer:
                continue

            if reviewer not in experts:
                experts[reviewer] = {
                    'expert_id': reviewer,
                    'review_count': 0,
                    'total_review_hours': 0.0,
                    'timed_review_count': 0,
                    'last_review_date': None,
                    'status_counts': {},
                }

            e = experts[reviewer]
            e['review_count'] += 1

            # Track last review date
            reviewed_at_ts = _parse_timestamp(item.get('verified_at') or item.get('reviewed_at'))
            submitted_ts = _parse_timestamp(item.get('timestamp'))

            if reviewed_at_ts:
                if e['last_review_date'] is None or reviewed_at_ts > e['last_review_date']:
                    e['last_review_date'] = reviewed_at_ts

                if submitted_ts and reviewed_at_ts > submitted_ts:
                    hours = (reviewed_at_ts - submitted_ts) / 3600
                    e['total_review_hours'] += hours
                    e['timed_review_count'] += 1

            status = item.get('status', 'UNKNOWN')
            e['status_counts'][status] = e['status_counts'].get(status, 0) + 1

        # Build response list
        result = []
        for expert_id, data in experts.items():
            avg_hours = (
                round(data['total_review_hours'] / data['timed_review_count'], 1)
                if data['timed_review_count'] > 0 else None
            )
            last_date = None
            if data['last_review_date']:
                from datetime import datetime, timezone
                last_date = datetime.fromtimestamp(
                    data['last_review_date'], tz=timezone.utc
                ).strftime('%Y-%m-%dT%H:%M:%SZ')

            result.append({
                'expert_id': expert_id,
                'review_count': data['review_count'],
                'avg_review_hours': avg_hours,
                'last_review_date': last_date,
                'status_counts': data['status_counts'],
            })

        # Sort by review count descending
        result.sort(key=lambda x: x['review_count'], reverse=True)

        return cors_response(200, {
            'expert_activity': result,
            'total_reviewers': len(result),
            'total_reviews': sum(e['review_count'] for e in result),
        })

    except Exception as e:
        print(f"Error generating expert activity report: {e}")
        return cors_response(500, {'error': 'Failed to generate expert activity report'})
