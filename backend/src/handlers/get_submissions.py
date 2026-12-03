import json
import os
import base64
import boto3
from boto3.dynamodb.conditions import Key
from handlers.utils import decimal_to_number, cors_response, sanitize_public_submission

# Initialize DynamoDB
dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
table = dynamodb.Table(SUBMISSIONS_TABLE)

DEFAULT_PAGE_SIZE = 20


def lambda_handler(event, context):
    """
    Retrieves submissions for community feed with cursor-based pagination.

    Query Parameters:
        limit (int): Number of items per page (default: 20, max: 50)
        cursor (str): Base64-encoded cursor for next page (omit for first page)
        type (str): Optional. 'EDUCATIONAL' to fetch only educational posts.
                     Omit or any other value fetches standard question posts.
    """
    try:
        params = event.get('queryStringParameters', {}) or {}
        limit = min(int(params.get('limit', DEFAULT_PAGE_SIZE)), 50)
        cursor = params.get('cursor')
        post_type = params.get('type')

        # Decode cursor if present
        exclusive_start_key = None
        if cursor:
            try:
                exclusive_start_key = json.loads(base64.b64decode(cursor).decode('utf-8'))
            except Exception:
                return cors_response(400, {'error': 'Invalid cursor'})

        # Educational Posts: single-index query
        if post_type == 'EDUCATIONAL':
            query_params = {
                'IndexName': 'TypeTimestampIndex',
                'KeyConditionExpression': Key('post_type').eq('EDUCATIONAL'),
                'ScanIndexForward': False,
                'Limit': limit,
            }
            if exclusive_start_key:
                query_params['ExclusiveStartKey'] = exclusive_start_key

            response = table.query(**query_params)
            items = [sanitize_public_submission(i) for i in decimal_to_number(response.get('Items', []))]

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

        # Standard Question Posts: multi-status query
        exclusive_start_keys = {}
        if exclusive_start_key:
            exclusive_start_keys = exclusive_start_key  # {status: LastEvaluatedKey, ...}

        statuses = ['PENDING', 'VERIFIED', 'CANDIDATE']
        all_items = []
        new_cursors = {}

        for status in statuses:
            query_params = {
                'IndexName': 'StatusTimestampIndex',
                'KeyConditionExpression': Key('status').eq(status),
                'ScanIndexForward': False,
                'Limit': limit,
            }

            if status in exclusive_start_keys:
                if exclusive_start_keys[status] is None:
                    continue
                query_params['ExclusiveStartKey'] = exclusive_start_keys[status]

            response = table.query(**query_params)
            all_items.extend(response.get('Items', []))

            if 'LastEvaluatedKey' in response:
                new_cursors[status] = response['LastEvaluatedKey']
            else:
                new_cursors[status] = None

        items = [sanitize_public_submission(i) for i in decimal_to_number(all_items)]
        items.sort(key=lambda x: x.get('timestamp', ''), reverse=True)
        items = items[:limit]

        has_more = any(v is not None for v in new_cursors.values())
        next_cursor = None
        if has_more:
            next_cursor = base64.b64encode(
                json.dumps(decimal_to_number(new_cursors)).encode('utf-8')
            ).decode('utf-8')

        return cors_response(200, {
            'submissions': items,
            'count': len(items),
            'next_cursor': next_cursor,
        })

    except Exception as e:
        print(f"Error: {e}")
        return cors_response(500, {'error': 'Failed to fetch submissions'})
