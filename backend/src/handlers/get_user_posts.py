import json
import os
import base64
import boto3
from boto3.dynamodb.conditions import Key
from handlers.utils import decimal_to_number, cors_response

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
table = dynamodb.Table(SUBMISSIONS_TABLE)

DEFAULT_PAGE_SIZE = 20


def lambda_handler(event, context):
    """
    Returns posts for the authenticated user, newest first.
    Uses the UserTimestampIndex GSI.

    Query Parameters:
        limit (int): Number of items per page (default: 20, max: 50)
        cursor (str): Base64-encoded ExclusiveStartKey for pagination
    """
    claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
    user_id = claims.get('sub')

    if not user_id:
        return cors_response(401, {'error': 'Authentication required'})

    try:
        params = event.get('queryStringParameters', {}) or {}
        limit = min(int(params.get('limit', DEFAULT_PAGE_SIZE)), 50)
        cursor = params.get('cursor')

        query_params = {
            'IndexName': 'UserTimestampIndex',
            'KeyConditionExpression': Key('user_id').eq(user_id),
            'ScanIndexForward': False,
            'Limit': limit,
        }

        if cursor:
            try:
                query_params['ExclusiveStartKey'] = json.loads(
                    base64.b64decode(cursor).decode('utf-8')
                )
            except Exception:
                return cors_response(400, {'error': 'Invalid cursor'})

        response = table.query(**query_params)
        items = decimal_to_number(response.get('Items', []))

        next_cursor = None
        if 'LastEvaluatedKey' in response:
            next_cursor = base64.b64encode(
                json.dumps(decimal_to_number(response['LastEvaluatedKey'])).encode('utf-8')
            ).decode('utf-8')

        return cors_response(200, {
            'submissions': items,
            'count': len(items),
            'next_cursor': next_cursor,
        })

    except Exception as e:
        print(f"Error: {e}")
        return cors_response(500, {'error': 'Failed to fetch user posts'})
