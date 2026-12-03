import json
import os
import boto3
from boto3.dynamodb.conditions import Attr
from handlers.utils import decimal_to_number, cors_response, require_role

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ['SUBMISSIONS_TABLE']
COMMENTS_TABLE = os.environ.get('COMMENTS_TABLE', 'PlanToxiFindComments')

def lambda_handler(event, context):
    """
    Returns all submissions that either:
    - have at least 1 community report (report_count >= 1), OR
    - were admin-flagged for user appeal (status = FLAGGED)
    Sorted by report_count descending, then flagged-only posts after.
    """
    _, err = require_role(event, ('Admin',))
    if err:
        return err

    table = dynamodb.Table(SUBMISSIONS_TABLE)

    try:
        items = []
        scan_kwargs = {
            'FilterExpression': Attr('report_count').gte(1) | Attr('status').eq('FLAGGED'),
        }

        while True:
            response = table.scan(**scan_kwargs)
            items.extend(response.get('Items', []))
            if 'LastEvaluatedKey' not in response:
                break
            scan_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

        # Deduplicate by submission_id (a post can be both reported and flagged)
        seen = set()
        unique_items = []
        for item in items:
            sid = item.get('submission_id')
            if sid not in seen:
                seen.add(sid)
                unique_items.append(item)

        # Sort: community-reported first (by report_count), then admin-flagged only
        unique_items.sort(key=lambda x: int(x.get('report_count', 0)), reverse=True)

        comment_reports = []
        comments_table = dynamodb.Table(COMMENTS_TABLE)
        comment_scan_kwargs = {
            'FilterExpression': Attr('report_count').gte(1),
        }

        while True:
            comment_response = comments_table.scan(**comment_scan_kwargs)
            comment_reports.extend(comment_response.get('Items', []))
            if 'LastEvaluatedKey' not in comment_response:
                break
            comment_scan_kwargs['ExclusiveStartKey'] = comment_response['LastEvaluatedKey']

        comment_reports.sort(key=lambda x: int(x.get('report_count', 0)), reverse=True)
        for comment in comment_reports:
            comment['target_type'] = 'COMMENT'

        return cors_response(200, {
            'reports': unique_items,
            'comment_reports': decimal_to_number(comment_reports)
        })

    except Exception as e:
        print(f"Error: {e}")
        return cors_response(500, {'error': 'Failed to fetch reported submissions'})
