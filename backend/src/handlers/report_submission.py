import json
import os
import boto3
import uuid
from datetime import datetime
from botocore.exceptions import ClientError
from handlers.utils import cors_response
from handlers.report_events import put_report_event

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ['SUBMISSIONS_TABLE']

# Number of UNIQUE reporters required before a submission is marked as REPORTED
REPORT_THRESHOLD = 3

def lambda_handler(event, context):
    table = dynamodb.Table(SUBMISSIONS_TABLE)

    try:
        # Read reporter identity from Cognito claims rather than the request body
        # This prevents a single user faking multiple reporter IDs to auto-flag posts.
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        reporter_id = claims.get('sub')
        if not reporter_id:
            return cors_response(401, {'error': 'Authentication required'})

        body = json.loads(event['body'])
        submission_id = body.get('submission_id')
        reason = body.get('reason')

        if not submission_id or not reason:
            return cors_response(400, {'error': 'Missing required fields: submission_id, reason'})

        timestamp = datetime.utcnow().isoformat() + 'Z'
        report_id = str(uuid.uuid4())

        report_data = {
            'report_id': report_id,
            'reporter_id': reporter_id,
            'reason': reason,
            'timestamp': timestamp
        }

        # Step 1: Append report only if this user has NOT already reported this submission.
        # Uses a DynamoDB ConditionExpression to enforce the one-report-per-user rule atomically.
        existing = table.get_item(
            Key={'submission_id': submission_id},
            ProjectionExpression='submission_id, user_id',
        ).get('Item')
        if not existing:
            return cors_response(404, {'error': 'Submission not found'})

        try:
            response = table.update_item(
                Key={'submission_id': submission_id},
                UpdateExpression=(
                    "SET reports = list_append(if_not_exists(reports, :empty_list), :report), "
                    "report_count = if_not_exists(report_count, :zero) + :inc"
                ),
                ConditionExpression=(
                    "attribute_not_exists(reporter_ids) OR NOT contains(reporter_ids, :reporter_id)"
                ),
                ExpressionAttributeValues={
                    ':report': [report_data],
                    ':empty_list': [],
                    ':zero': 0,
                    ':inc': 1,
                    ':reporter_id': reporter_id,
                },
                ReturnValues="UPDATED_NEW"
            )
        except ClientError as e:
            if e.response['Error']['Code'] == 'ConditionalCheckFailedException':
                return cors_response(409, {'error': 'You have already reported this submission'})
            print(f"Error updating item: {e}")
            return cors_response(500, {'error': 'Failed to report submission'})

        # Step 2: Add reporter to the reporter_ids set (separate update to use ADD for sets)
        table.update_item(
            Key={'submission_id': submission_id},
            UpdateExpression="ADD reporter_ids :reporter_set",
            ExpressionAttributeValues={':reporter_set': {reporter_id}}
        )

        # Step 3: Store an append-only report event for analytics history. Active
        # report fields may be cleared later, but this event remains.
        put_report_event(
            report_id=report_id,
            submission_id=submission_id,
            reported_user_id=existing.get('user_id'),
            reporter_id=reporter_id,
            reason=reason,
            reported_at=timestamp,
        )

        # Step 4: Set status to REPORTED only once threshold is reached
        new_count = int(response['Attributes'].get('report_count', 0))
        if new_count >= REPORT_THRESHOLD:
            try:
                table.update_item(
                    Key={'submission_id': submission_id},
                    UpdateExpression="SET #status = :reported",
                    ConditionExpression="#status <> :reported",
                    ExpressionAttributeNames={'#status': 'status'},
                    ExpressionAttributeValues={':reported': 'REPORTED'},
                )
            except ClientError:
                pass  # Already REPORTED or condition failed — safe to ignore

        return cors_response(200, {
            'message': 'Report submitted successfully',
            'report_id': report_id
        })

    except Exception as e:
        print(f"Error: {e}")
        return cors_response(500, {'error': 'Failed to report submission'})
