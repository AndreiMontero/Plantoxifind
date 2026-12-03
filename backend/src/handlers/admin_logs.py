"""
Admin Audit Log Handler
- write_log(): internal helper imported by other handlers to record admin actions
- GET /admin/logs: paginated log viewer (admin only)
"""

import json
import os
import uuid
from datetime import datetime

import boto3
from boto3.dynamodb.conditions import Key
from handlers.utils import cors_response, require_role

dynamodb = boto3.resource('dynamodb')
LOGS_TABLE = os.environ.get('ADMIN_LOGS_TABLE', 'PlanToxiFindAdminLogs')


def write_log(admin_id: str, admin_email: str, action: str,
              target_type: str, target_id: str, details: dict):
    """
    Write an admin audit log entry. Fire-and-forget — never raises.
    Call this after every successful admin action.

    action values:
      ROLE_CHANGED, USER_DISABLED, USER_ENABLED, USER_DELETED,
      VERIFICATION_APPROVED, VERIFICATION_REJECTED,
      SUBMISSION_REVIEWED, DATASET_MERGED, DATASET_REJECTED,
      POST_FLAGGED, POST_DELETED, REPORT_DISMISSED, SETTINGS_UPDATED
    """
    try:
        table = dynamodb.Table(LOGS_TABLE)
        table.put_item(Item={
            'log_id': str(uuid.uuid4()),
            'log_type': 'ADMIN',
            'admin_id': admin_id or 'unknown',
            'admin_email': admin_email or 'unknown',
            'action': action,
            'target_type': target_type,
            'target_id': target_id or '',
            'details': details or {},
            'timestamp': datetime.utcnow().isoformat() + 'Z',
        })
    except Exception as e:
        print(f"[audit_log] Failed to write log: {e}")


def get_logs_handler(event, context):
    """
    GET /admin/logs?limit=50&cursor=<last_evaluated_key_b64>
    Returns paginated admin audit logs in reverse-chronological order.
    Admin only.
    """
    _, err = require_role(event, ('Admin',))
    if err:
        return err

    params = event.get('queryStringParameters') or {}
    limit = min(int(params.get('limit', 50)), 100)
    cursor = params.get('cursor')

    try:
        table = dynamodb.Table(LOGS_TABLE)

        scan_kwargs = {
            'IndexName': 'TimestampIndex',
            'KeyConditionExpression': Key('log_type').eq('ADMIN'),
            'ScanIndexForward': False,
            'Limit': limit,
        }
        if cursor:
            import base64
            try:
                lek = json.loads(base64.b64decode(cursor).decode())
                scan_kwargs['ExclusiveStartKey'] = lek
            except Exception:
                pass

        resp = table.query(**scan_kwargs)
        items = resp.get('Items', [])

        next_cursor = None
        if 'LastEvaluatedKey' in resp:
            import base64
            next_cursor = base64.b64encode(
                json.dumps(resp['LastEvaluatedKey']).encode()
            ).decode()

        return cors_response(200, {
            'logs': items,
            'next_cursor': next_cursor,
        })

    except Exception as e:
        print(f"Error fetching admin logs: {e}")
        return cors_response(500, {'error': 'Failed to fetch logs'})
