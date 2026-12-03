"""
Submissions Export Handler
GET /admin/reports/export/submissions?start_date=YYYY-MM-DD&end_date=YYYY-MM-DD
Returns full submission list for CSV export.
"""
import os
import boto3
from boto3.dynamodb.conditions import Attr
from handlers.utils import decimal_to_number, cors_response, require_role

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
MAX_ROWS = 10000


def lambda_handler(event, context):
    _, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        params = event.get('queryStringParameters') or {}
        start_date = params.get('start_date')
        end_date = params.get('end_date')

        table = dynamodb.Table(SUBMISSIONS_TABLE)

        filter_expr = None
        if start_date and end_date:
            # end_date inclusive: append T23:59:59Z
            filter_expr = Attr('timestamp').between(
                f"{start_date}T00:00:00Z", f"{end_date}T23:59:59Z"
            )

        items = []
        scan_kwargs = {
            'ProjectionExpression': (
                'submission_id, user_id, #st, #ts, post_type, '
                'dataset_folder, report_count, reviewed_by, reviewed_at, '
                'verification_approvals, verification_rejections, notes, #loc'
            ),
            'ExpressionAttributeNames': {
                '#st': 'status',
                '#ts': 'timestamp',
                '#loc': 'location',
            },
        }
        if filter_expr:
            scan_kwargs['FilterExpression'] = filter_expr

        while len(items) < MAX_ROWS:
            resp = table.scan(**scan_kwargs)
            items.extend(resp.get('Items', []))
            if 'LastEvaluatedKey' not in resp:
                break
            scan_kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']

        items = items[:MAX_ROWS]
        items = decimal_to_number(items)

        return cors_response(200, {
            'submissions': items,
            'total_count': len(items),
            'truncated': len(items) >= MAX_ROWS,
        })

    except Exception as e:
        print(f"Error exporting submissions: {e}")
        return cors_response(500, {'error': 'Failed to export submissions'})
