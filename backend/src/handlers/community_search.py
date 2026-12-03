"""
Community Search Lambda Handler
Provides full-text search across all community submissions (Expert Tips and Questions).
Implements container-level caching to prevent expensive DynamoDB scans.
"""

import json
import boto3
import os
import time
from handlers.utils import decimal_to_number, cors_response, sanitize_public_submission

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
table = dynamodb.Table(SUBMISSIONS_TABLE)

# Lambda container cache for submissions to avoid DB scan overhead
_cache = {
    'items': None,
    'expires_at': 0
}
CACHE_TTL_SECONDS = 60  # Cache stays fresh for 1 minute

def _get_all_submissions():
    """Return all public submissions from cache, refreshing if stale."""
    now = time.time()
    if _cache['items'] is not None and now < _cache['expires_at']:
        return _cache['items']

    # Cache miss — scan table for public items
    items = []
    scan_kwargs = {}
    while True:
        response = table.scan(**scan_kwargs)
        items.extend(response.get('Items', []))
        if 'LastEvaluatedKey' not in response:
            break
        scan_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

    # Filter out draft or non-public items (only keep PENDING, VERIFIED, CANDIDATE OR EDUCATIONAL)
    public_items = [
        item for item in items 
        if item.get('status') in ['PENDING', 'VERIFIED', 'CANDIDATE'] or item.get('post_type') == 'EDUCATIONAL'
    ]

    _cache['items'] = public_items
    _cache['expires_at'] = now + CACHE_TTL_SECONDS
    
    return public_items

def lambda_handler(event, context):
    try:
        params = event.get('queryStringParameters', {}) or {}
        query = params.get('q', '').strip().lower()
        limit = min(int(params.get('limit', 20)), 50)

        if not query or len(query) < 2:
            return cors_response(400, {'error': 'Query must be at least 2 characters'})

        all_items = _get_all_submissions()
        results = []

        for item in all_items:
            notes = str(item.get('notes', '')).lower()
            title = str(item.get('title', '')).lower()
            final_label = str(item.get('final_label', '')).lower()

            relevance = 0

            # Independent checks so multi-field matches accumulate
            if query in title:
                relevance += 10
            if query in final_label:
                relevance += 8
            if query in notes:
                relevance += 5
            # Also search by author name
            user_name = str(item.get('user_name', '')).lower()
            if query in user_name:
                relevance += 3
                
            # Bonus if it's an educational post and matches
            if relevance > 0 and item.get('post_type') == 'EDUCATIONAL':
                relevance += 2

            if relevance > 0:
                # Store relevance to sort later
                item_copy = dict(item)
                item_copy['relevance_score'] = relevance
                results.append(item_copy)

        # Sort by relevance, then timestamp
        results.sort(key=lambda x: (x['relevance_score'], x.get('timestamp', '')), reverse=True)
        results = [sanitize_public_submission(r) for r in decimal_to_number(results[:limit])]

        return cors_response(200, {
            'submissions': results,
            'total': len(results),
            'query': query
        })

    except Exception as e:
        print(f"Error in community search: {e}")
        return cors_response(500, {'error': 'Failed to search community'})
