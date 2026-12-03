import os
from datetime import datetime

import boto3
from botocore.exceptions import ClientError
from boto3.dynamodb.conditions import Key


dynamodb = boto3.resource('dynamodb')
REPORT_EVENTS_TABLE = os.environ.get('REPORT_EVENTS_TABLE', 'PlanToxiFindReportEvents')


def _table():
    return dynamodb.Table(REPORT_EVENTS_TABLE)


def utc_now_iso():
    return datetime.utcnow().isoformat() + 'Z'


def put_report_event(report_id, submission_id, reported_user_id, reporter_id, reason, reported_at):
    _table().put_item(
        Item={
            'report_id': report_id,
            'event_type': 'REPORT',
            'submission_id': submission_id,
            'reported_user_id': reported_user_id or 'unknown',
            'reporter_id': reporter_id,
            'reason': reason,
            'reported_at': reported_at,
        },
        ConditionExpression='attribute_not_exists(report_id)',
    )


def mark_submission_reports_resolved(submission_id, resolution_action, resolved_by):
    table = _table()
    resolved_at = utc_now_iso()
    updated = 0

    query_kwargs = {
        'IndexName': 'SubmissionIndex',
        'KeyConditionExpression': Key('submission_id').eq(submission_id),
        'ProjectionExpression': 'report_id',
    }

    while True:
        response = table.query(**query_kwargs)
        for item in response.get('Items', []):
            try:
                table.update_item(
                    Key={'report_id': item['report_id']},
                    UpdateExpression=(
                        'SET resolved_at = :resolved_at, '
                        'resolved_by = :resolved_by, '
                        'resolution_action = :action'
                    ),
                    ConditionExpression='attribute_not_exists(resolution_action)',
                    ExpressionAttributeValues={
                        ':resolved_at': resolved_at,
                        ':resolved_by': resolved_by or 'unknown',
                        ':action': resolution_action,
                    },
                )
                updated += 1
            except ClientError as e:
                if e.response.get('Error', {}).get('Code') != 'ConditionalCheckFailedException':
                    raise

        if 'LastEvaluatedKey' not in response:
            break
        query_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

    return updated
