import json
import boto3
import os
import time
from handlers.utils import cors_response, require_role
from handlers.admin_logs import write_log

# Initialize DynamoDB
dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
table = dynamodb.Table(SUBMISSIONS_TABLE)

def lambda_handler(event, context):
    """
    Processes an expert's review of a submission.
    expert_id is extracted from the Cognito JWT (not from the request body).
    Expected Payload:
    {
        "submission_id": "uuid",
        "verdict": "TOXIC" | "NON_TOXIC" | "UNCERTAIN",
        "scientific_name": "string",
        "common_name": "string",
        "notes": "string"
    }
    """
    claims, err = require_role(event, ('Expert', 'Admin'))
    if err:
        return err

    try:
        expert_id = claims['sub']

        body = json.loads(event.get('body', '{}'))
        submission_id = body.get('submission_id')

        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        # Update the item in DynamoDB
        # We transition status PENDING_REVIEW -> VERIFIED
        response = table.update_item(
            Key={'submission_id': submission_id},
            UpdateExpression="set #s = :s, expert_review = :r, verified_at = :t",
            ExpressionAttributeNames={
                '#s': 'status'
            },
            ExpressionAttributeValues={
                ':s': 'VERIFIED',
                ':r': {
                    'expert_id': expert_id,
                    'verdict': body.get('verdict'),
                    'scientific_name': body.get('scientific_name'),
                    'common_name': body.get('common_name'),
                    'notes': body.get('notes')
                },
                ':t': int(time.time())
            },
            ReturnValues="UPDATED_NEW"
        )

        write_log(expert_id, '', 'SUBMISSION_REVIEWED', 'SUBMISSION', submission_id,
                  {'verdict': body.get('verdict'),
                   'scientific_name': body.get('scientific_name', '')})

        return cors_response(200, {
            'message': 'Review submitted successfully',
            'submission_id': submission_id
        })

    except Exception as e:
        print(f"Error submitting review: {e}")
        return cors_response(500, {'error': 'Failed to submit review'})
