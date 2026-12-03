"""
Shared utility functions for PlantToxifind Lambda handlers.
"""

import json
import os
from decimal import Decimal


def decimal_to_number(obj):
    """Convert DynamoDB Decimal types to JSON-serializable int/float.
    Also handles sets (e.g. DynamoDB String Sets) by converting to lists.
    """
    if isinstance(obj, list):
        return [decimal_to_number(i) for i in obj]
    elif isinstance(obj, set):
        return [decimal_to_number(i) for i in obj]
    elif isinstance(obj, dict):
        return {k: decimal_to_number(v) for k, v in obj.items()}
    elif isinstance(obj, Decimal):
        return int(obj) if obj % 1 == 0 else float(obj)
    else:
        return obj


def get_cors_headers():
    """Build standardized CORS headers using the configured allowed origin."""
    return {
        'Content-Type': 'application/json',
        'Access-Control-Allow-Origin': os.environ.get('ALLOWED_ORIGIN', '*'),
        'Access-Control-Allow-Methods': 'GET,POST,PUT,DELETE,OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type,Authorization',
    }


CORS_HEADERS = get_cors_headers()


def cors_response(status_code, body):
    """Build a Lambda response dict with standardized CORS headers.
    Automatically converts DynamoDB Decimal/set values for dict/list bodies.
    """
    if isinstance(body, (dict, list)):
        body = json.dumps(decimal_to_number(body))
    elif not isinstance(body, str):
        body = json.dumps(body)
    return {
        'statusCode': status_code,
        'headers': get_cors_headers(),
        'body': body,
    }


def require_role(event, allowed_roles=('Admin',)):
    """Verify caller identity and Cognito custom:role claim.
    Returns (claims, None) when authorized, or (None, cors_response) otherwise.
    """
    claims = (
        (event or {})
        .get('requestContext', {})
        .get('authorizer', {})
        .get('claims', {})
        or {}
    )
    if not claims.get('sub'):
        return None, cors_response(401, {'error': 'Authentication required'})

    role = (claims.get('custom:role') or '').strip()
    if role not in allowed_roles:
        if tuple(allowed_roles) == ('Admin',):
            return None, cors_response(403, {'error': 'Admin access required'})
        return None, cors_response(403, {'error': 'Insufficient permissions'})
    return claims, None


def escape_cognito_filter(value: str) -> str:
    """Escape backslashes and double quotes for Cognito ListUsers filter strings."""
    return str(value or '').replace('\\', '\\\\').replace('"', '\\"')


_PRIVATE_SUBMISSION_FIELDS = (
    'reports',
    'reporter_ids',
    'verification_voters',
    'moderation_message',
    'dataset_rejection_reason',
)


def sanitize_public_submission(item: dict) -> dict:
    """Return a copy of a submission item with internal moderation/voter fields stripped."""
    if not isinstance(item, dict):
        return item
    return {k: v for k, v in item.items() if k not in _PRIVATE_SUBMISSION_FIELDS}


_banned_keywords_cache = {
    'keywords': None,
    'expires_at': 0
}


def get_banned_keywords():
    """Retrieve banned keywords list from DynamoDB settings with a 60-second cache."""
    import time
    import os
    import boto3

    now = time.time()
    if _banned_keywords_cache['keywords'] is not None and now < _banned_keywords_cache['expires_at']:
        return _banned_keywords_cache['keywords']

    try:
        settings_table_name = os.environ.get('SETTINGS_TABLE', 'PlanToxiFindSystemConfig')
        dynamodb = boto3.resource('dynamodb')
        table = dynamodb.Table(settings_table_name)
        response = table.get_item(Key={'config_id': 'MODERATION'})
        item = response.get('Item', {})
        raw_keywords = item.get('bannedKeywords', 'scam, spam, fake, hate speech')
    except Exception as e:
        print(f"Error fetching banned keywords: {e}")
        raw_keywords = 'scam, spam, fake, hate speech'

    keywords = [k.strip().lower() for k in str(raw_keywords).split(',') if k.strip()]
    _banned_keywords_cache['keywords'] = keywords
    _banned_keywords_cache['expires_at'] = now + 60
    return keywords


def contains_banned_keyword(text: str) -> bool:
    """Check if text contains any banned keyword."""
    if not text:
        return False
    text_lower = text.lower()
    keywords = get_banned_keywords()
    for kw in keywords:
        if kw in text_lower:
            return True
    return False

