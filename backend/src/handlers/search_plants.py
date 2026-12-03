"""
Search Plants Lambda Handler
Search for plants by scientific or common name.

Performance fix applied:
- Results are cached at the Lambda container level with a 5-minute TTL.
  This means the DynamoDB full table scan happens AT MOST once every 5 minutes
  per Lambda container, instead of once per request. Effectively free for
  normal usage patterns, and makes spam-calling this endpoint cost near-zero.
- Supports force refresh via _t or refresh=true query parameters for immediate admin/user sync.
"""

import json
import boto3
import os
import time
from handlers.utils import decimal_to_number, cors_response

dynamodb = boto3.resource('dynamodb')
table_name = os.environ.get('PLANTS_TABLE', 'PlanToxiFindPlants')
table = dynamodb.Table(table_name)

# --- Module-level cache to avoid full table scan on every request ---
_cache = {
    'items': None,
    'expires_at': 0  # Unix timestamp
}
CACHE_TTL_SECONDS = 300  # 5 minutes


def _get_all_plants(force_refresh=False):
    """Return all plants from cache, refreshing if stale or forced."""
    now = time.time()
    if not force_refresh and _cache['items'] is not None and now < _cache['expires_at']:
        return _cache['items']

    # Cache miss or forced refresh — scan the full table
    items = []
    scan_kwargs = {}
    while True:
        response = table.scan(**scan_kwargs)
        items.extend(response.get('Items', []))
        if 'LastEvaluatedKey' not in response:
            break
        scan_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

    # DynamoDB scans can occasionally surface duplicate keys around fresh writes.
    # Keep one row per scientific_name for stable browse/search results.
    items = list({item.get('scientific_name'): item for item in items if item.get('scientific_name')}.values())

    _cache['items'] = items
    _cache['expires_at'] = now + CACHE_TTL_SECONDS
    print(f"Plants cache refreshed: {len(items)} items, expires in {CACHE_TTL_SECONDS}s")
    return items


def lambda_handler(event, context):
    """
    Search for plants by query string.

    Query Parameters:
        query: Search term (scientific or common name)
        limit: Max results (default: 10, max: 50)
    """
    try:
        params = event.get('queryStringParameters', {}) or {}
        query = params.get('q', '').strip().lower()
        force_refresh = bool(params.get('_t') or params.get('refresh') == 'true')

        raw_limit = int(params.get('limit', 500))
        limit = min(raw_limit, 500)

        if query and len(query) < 2:
            return cors_response(400, {'error': 'Query must be at least 2 characters'})

        # Get plants from cache (or scan fresh if forced)
        all_items = _get_all_plants(force_refresh=force_refresh)

        # If no query, return all plants sorted alphabetically (browse mode)
        if not query:
            results = []
            for item in all_items:
                results.append({
                    'scientific_name': item.get('scientific_name'),
                    'common_name': item.get('common_name', ''),
                    'common_names': item.get('common_names', []),
                    'is_dangerous': item.get('is_dangerous', False),
                    'danger_level': item.get('danger_level', 'unknown'),
                    'toxic_level': item.get('toxic_level', 'unknown'),
                    'description': item.get('description', ''),
                    'primary_uses': item.get('primary_uses', ''),
                    'edibility_status': item.get('edibility_status', ''),
                    'relevance_score': 0
                })
            results.sort(key=lambda x: (x.get('common_name') or x.get('scientific_name', '')).lower())
            results = results[:limit]
        else:
            # Filter and rank results
            results = []
            for item in all_items:
                scientific_name = item.get('scientific_name', '').lower()
                common_names = [name.lower() for name in item.get('common_names', [])]

                relevance = 0

                if scientific_name == query:
                    relevance = 10
                elif query in scientific_name:
                    relevance = 8

                for common_name in common_names:
                    if common_name == query:
                        relevance = max(relevance, 9)
                    elif query in common_name:
                        relevance = max(relevance, 7)

                if relevance > 0:
                    results.append({
                        'scientific_name': item.get('scientific_name'),
                        'common_name': item.get('common_name', ''),
                        'common_names': item.get('common_names', []),
                        'is_dangerous': item.get('is_dangerous', False),
                        'danger_level': item.get('danger_level', 'unknown'),
                        'toxic_level': item.get('toxic_level', 'unknown'),
                        'description': item.get('description', ''),
                        'primary_uses': item.get('primary_uses', ''),
                        'edibility_status': item.get('edibility_status', ''),
                        'relevance_score': relevance
                    })

            results.sort(key=lambda x: x['relevance_score'], reverse=True)
            results = results[:limit]

        return cors_response(200, {
            'results': results,
            'total': len(results),
            'query': query
        })

    except Exception as e:
        print(f"Error: {str(e)}")
        return cors_response(500, {'error': 'Internal server error'})
