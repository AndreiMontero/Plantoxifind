"""
Moderation Efficiency Report Handler
GET /admin/reports/moderation-efficiency
Returns avg resolution time, appeal outcomes, flagging trends.
"""
import os
from datetime import datetime
import boto3
from boto3.dynamodb.conditions import Attr
from handlers.utils import cors_response, require_role

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
REPORT_EVENTS_TABLE = os.environ.get('REPORT_EVENTS_TABLE', 'PlanToxiFindReportEvents')


def _parse_ts(ts):
    if ts is None:
        return None
    try:
        if isinstance(ts, (int, float)):
            return float(ts)
        dt = datetime.fromisoformat(str(ts).replace('Z', '+00:00'))
        return dt.timestamp()
    except Exception:
        return None


def lambda_handler(event, context):
    _, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        report_events_table = dynamodb.Table(REPORT_EVENTS_TABLE)

        # Scan durable report events. These remain after active report fields are cleared.
        events = []
        scan_kwargs = {
            'FilterExpression': Attr('event_type').eq('REPORT'),
            'ProjectionExpression': 'report_id, reported_at, resolved_at, resolution_action',
        }
        while True:
            resp = report_events_table.scan(**scan_kwargs)
            events.extend(resp.get('Items', []))
            if 'LastEvaluatedKey' not in resp:
                break
            scan_kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']

        total = len(events)
        dismissed = 0
        flagged_for_edit = 0
        permanently_deleted = 0
        pending = 0
        resolution_hours = []

        for event in events:
            action = event.get('resolution_action')
            reported_ts = _parse_ts(event.get('reported_at'))
            resolved_ts = _parse_ts(event.get('resolved_at'))

            if action == 'DISMISSED':
                dismissed += 1
            elif action == 'FLAGGED_FOR_EDIT':
                flagged_for_edit += 1
            elif action == 'PERMANENTLY_DELETED':
                permanently_deleted += 1
            else:
                pending += 1

            if reported_ts and resolved_ts and resolved_ts > reported_ts:
                hours = (resolved_ts - reported_ts) / 3600
                resolution_hours.append(hours)

        # Backward-compatible fallback before the report-events table is backfilled.
        if total == 0:
            table = dynamodb.Table(SUBMISSIONS_TABLE)
            items = []
            legacy_kwargs = {
                'FilterExpression': Attr('report_count').gte(1),
                'ProjectionExpression': 'submission_id, #ts, reviewed_at, #st, report_count, moderation_message',
                'ExpressionAttributeNames': {'#ts': 'timestamp', '#st': 'status'},
            }
            while True:
                resp = table.scan(**legacy_kwargs)
                items.extend(resp.get('Items', []))
                if 'LastEvaluatedKey' not in resp:
                    break
                legacy_kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']

            total = len(items)
            for item in items:
                status = item.get('status', '')
                submitted_ts = _parse_ts(item.get('timestamp'))
                reviewed_ts = _parse_ts(item.get('reviewed_at'))

                if status == 'VERIFIED':
                    dismissed += 1
                elif status in ('PERMANENTLY_DELETED', 'FLAGGED'):
                    permanently_deleted += 1
                else:
                    pending += 1

                if submitted_ts and reviewed_ts and reviewed_ts > submitted_ts:
                    hours = (reviewed_ts - submitted_ts) / 3600
                    resolution_hours.append(hours)

        avg_hours = None
        median_hours = None
        if resolution_hours:
            avg_hours = round(sum(resolution_hours) / len(resolution_hours), 1)
            sorted_hours = sorted(resolution_hours)
            mid = len(sorted_hours) // 2
            median_hours = round(
                sorted_hours[mid] if len(sorted_hours) % 2 != 0
                else (sorted_hours[mid - 1] + sorted_hours[mid]) / 2,
                1
            )

        resolved_total = dismissed + flagged_for_edit + permanently_deleted
        resolve_rate = round(resolved_total / total * 100, 1) if total > 0 else 0

        return cors_response(200, {
            'total_reported': total,
            'avg_resolution_hours': avg_hours,
            'median_resolution_hours': median_hours,
            'outcomes': {
                'dismissed': dismissed,
                'flagged_for_edit': flagged_for_edit,
                'permanently_deleted': permanently_deleted,
                'pending': pending,
            },
            'appeal_outcomes': {
                'resolved_verified': dismissed,
                'resolved_deleted': permanently_deleted,
                'resolved_flagged_for_edit': flagged_for_edit,
                'still_active': pending,
            },
            'resolve_rate': resolve_rate,
        })

    except Exception as e:
        print(f"Error generating moderation efficiency report: {e}")
        return cors_response(500, {'error': 'Failed to generate moderation efficiency report'})
