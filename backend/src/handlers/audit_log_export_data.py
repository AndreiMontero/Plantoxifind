"""
Audit Log Export Handler
GET /admin/reports/export/audit-logs?start_date=YYYY-MM-DD&end_date=YYYY-MM-DD&admin_id=optional
Returns filtered audit logs for CSV export.
"""
import os
import boto3
from boto3.dynamodb.conditions import Key, Attr
from handlers.utils import decimal_to_number, cors_response, require_role

dynamodb = boto3.resource('dynamodb')
AUDIT_LOGS_TABLE = os.environ.get('AUDIT_LOGS_TABLE', 'PlanToxiFindAuditLogs')
MAX_ROWS = 10000


def lambda_handler(event, context):
    _, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        params = event.get('queryStringParameters') or {}
        start_date = params.get('start_date')
        end_date = params.get('end_date')
        filter_admin_id = params.get('admin_id')

        table = dynamodb.Table(AUDIT_LOGS_TABLE)

        items = []
        if start_date and end_date:
            query_kwargs = {
                'IndexName': 'TimestampIndex',
                'KeyConditionExpression': (
                    Key('log_type').eq('ADMIN') &
                    Key('timestamp').between(
                        f"{start_date}T00:00:00Z", f"{end_date}T23:59:59Z"
                    )
                ),
                'ScanIndexForward': False,
            }
            while len(items) < MAX_ROWS:
                resp = table.query(**query_kwargs)
                items.extend(resp.get('Items', []))
                if 'LastEvaluatedKey' not in resp:
                    break
                query_kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']
        else:
            # No date filter — scan all
            scan_kwargs = {}
            while len(items) < MAX_ROWS:
                resp = table.scan(**scan_kwargs)
                items.extend(resp.get('Items', []))
                if 'LastEvaluatedKey' not in resp:
                    break
                scan_kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']

        # Optional admin filter
        if filter_admin_id:
            items = [i for i in items if i.get('admin_id') == filter_admin_id]

        items = items[:MAX_ROWS]
        items = decimal_to_number(items)

        return cors_response(200, {
            'logs': items,
            'total_count': len(items),
            'truncated': len(items) >= MAX_ROWS,
        })

    except Exception as e:
        print(f"Error exporting audit logs: {e}")
        return cors_response(500, {'error': 'Failed to export audit logs'})
