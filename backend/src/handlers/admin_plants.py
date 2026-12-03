"""
Admin Plants Database Viewer
Lists all plants with search and toxicity filtering for admin dashboard.
"""

import json
import boto3
import os
import time
import urllib.parse
from handlers.utils import cors_response, require_role
from handlers.admin_logs import write_log

dynamodb = boto3.resource('dynamodb')
table_name = os.environ.get('PLANTS_TABLE', 'PlanToxiFindPlants')
table = dynamodb.Table(table_name)

# Cache all plants at container level (same pattern as search_plants)
_cache = {
    'items': None,
    'expires_at': 0
}
CACHE_TTL_SECONDS = 300
TOXIC_LEVELS = {'safe', 'caution', 'toxic'}
EDITABLE_FIELDS = [
    'common_name',
    'common_names',
    'toxic_level',
    'danger_level',
    'is_dangerous',
    'description',
    'how_toxic',
    'toxicity_source',
    'symptoms',
    'first_aid',
    'primary_uses',
    'edibility_status',
    'family',
    'image_references',
]


def _require_admin(event):
    return require_role(event, ('Admin',))


def _clear_cache():
    _cache['items'] = None
    _cache['expires_at'] = 0


def _path_scientific_name(event):
    name = (event.get('pathParameters') or {}).get('scientific_name', '')
    return urllib.parse.unquote(name).strip()


def _clean_string(value):
    return str(value or '').strip()


def _clean_string_list(value):
    if not isinstance(value, list):
        return []
    return [_clean_string(item) for item in value if _clean_string(item)]


def _plant_response(plant):
    return {
        'scientific_name': plant.get('scientific_name', ''),
        'common_name': plant.get('common_name', ''),
        'common_names': plant.get('common_names', []),
        'toxic_level': plant.get('toxic_level', ''),
        'danger_level': plant.get('danger_level', ''),
        'is_dangerous': plant.get('is_dangerous', False),
        'description': plant.get('description', ''),
        'how_toxic': plant.get('how_toxic', ''),
        'toxicity_source': plant.get('toxicity_source', ''),
        'symptoms': plant.get('symptoms', ''),
        'first_aid': plant.get('first_aid', ''),
        'primary_uses': plant.get('primary_uses', ''),
        'edibility_status': plant.get('edibility_status', ''),
        'family': plant.get('family', ''),
        'image_references': plant.get('image_references', []),
    }


def _validate_payload(body, existing=None):
    scientific_name = _clean_string(body.get('scientific_name'))
    common_name = _clean_string(body.get('common_name'))
    toxic_level = _clean_string(body.get('toxic_level')).lower()

    if not scientific_name or not common_name or not toxic_level:
        return None, cors_response(400, {
            'error': 'scientific_name, common_name, and toxic_level are required'
        })

    if toxic_level not in TOXIC_LEVELS:
        return None, cors_response(400, {
            'error': 'toxic_level must be safe, caution, or toxic'
        })

    plant = dict(existing or {})
    plant['scientific_name'] = scientific_name
    plant['common_name'] = common_name
    plant['common_names'] = _clean_string_list(body.get('common_names'))
    plant['toxic_level'] = toxic_level
    plant['danger_level'] = _clean_string(body.get('danger_level')) or toxic_level
    plant['is_dangerous'] = bool(body.get('is_dangerous', toxic_level != 'safe'))
    plant['description'] = _clean_string(body.get('description'))
    plant['how_toxic'] = _clean_string(body.get('how_toxic'))
    plant['toxicity_source'] = _clean_string(body.get('toxicity_source'))
    plant['symptoms'] = _clean_string(body.get('symptoms'))
    plant['first_aid'] = _clean_string(body.get('first_aid'))
    plant['primary_uses'] = _clean_string(body.get('primary_uses'))
    plant['edibility_status'] = _clean_string(body.get('edibility_status'))
    plant['family'] = _clean_string(body.get('family'))
    plant['image_references'] = _clean_string_list(body.get('image_references'))

    return plant, None


def _get_all_plants():
    now = time.time()
    if _cache['items'] is not None and now < _cache['expires_at']:
        return _cache['items']

    items = []
    scan_kwargs = {}
    while True:
        response = table.scan(**scan_kwargs)
        items.extend(response.get('Items', []))
        if 'LastEvaluatedKey' not in response:
            break
        scan_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

    # DynamoDB scans can occasionally surface duplicate keys around fresh writes.
    # Keep one row per scientific_name so the admin database count stays stable.
    items = list({item.get('scientific_name'): item for item in items if item.get('scientific_name')}.values())

    _cache['items'] = items
    _cache['expires_at'] = now + CACHE_TTL_SECONDS
    return items


def _list_plants(event):
    """
    GET /admin/plants?q=search&toxicity=safe|caution|toxic&page=1&limit=50
    Returns paginated plant list for admin viewer.
    """
    params = event.get('queryStringParameters', {}) or {}
    query = params.get('q', '').strip().lower()
    toxicity_filter = params.get('toxicity', '').strip().lower()
    page = max(1, int(params.get('page', 1)))
    limit = min(int(params.get('limit', 1000)), 1000)

    all_plants = _get_all_plants()

    # Filter
    filtered = []
    for plant in all_plants:
        # Toxicity filter
        if toxicity_filter and plant.get('toxic_level', '') != toxicity_filter:
            continue

        # Search filter
        if query:
            scientific = plant.get('scientific_name', '').lower()
            common = plant.get('common_name', '').lower()
            common_names = [n.lower() for n in plant.get('common_names', [])]
            match = (query in scientific or
                     query in common or
                     any(query in cn for cn in common_names))
            if not match:
                continue

        filtered.append(_plant_response(plant))

    # Sort alphabetically by scientific name
    filtered.sort(key=lambda p: p['scientific_name'].lower())

    # Paginate
    total = len(filtered)
    start = (page - 1) * limit
    end = start + limit
    page_items = filtered[start:end]

    return cors_response(200, {
        'plants': page_items,
        'total': total,
        'page': page,
        'limit': limit,
        'total_pages': (total + limit - 1) // limit,
    })


def _create_plant(event, claims):
    body = json.loads(event.get('body') or '{}')
    plant, err = _validate_payload(body)
    if err:
        return err

    existing = table.get_item(Key={'scientific_name': plant['scientific_name']}).get('Item')
    if existing:
        return cors_response(409, {'error': 'A plant with this scientific name already exists'})

    table.put_item(Item=plant)
    _clear_cache()
    write_log(
        claims.get('sub', 'unknown'),
        claims.get('email', ''),
        'PLANT_CREATED',
        'PLANT',
        plant['scientific_name'],
        {'common_name': plant.get('common_name', ''), 'toxic_level': plant.get('toxic_level', '')}
    )
    return cors_response(201, {'plant': _plant_response(plant)})


def _update_plant(event, claims):
    original_name = _path_scientific_name(event)
    if not original_name:
        return cors_response(400, {'error': 'Missing scientific_name path parameter'})

    existing = table.get_item(Key={'scientific_name': original_name}).get('Item')
    if not existing:
        return cors_response(404, {'error': 'Plant not found'})

    body = json.loads(event.get('body') or '{}')
    plant, err = _validate_payload(body, existing=existing)
    if err:
        return err

    new_name = plant['scientific_name']
    if new_name != original_name:
        name_conflict = table.get_item(Key={'scientific_name': new_name}).get('Item')
        if name_conflict:
            return cors_response(409, {'error': 'A plant with this scientific name already exists'})

        table.put_item(Item=plant)
        table.delete_item(Key={'scientific_name': original_name})
    else:
        table.put_item(Item=plant)

    _clear_cache()
    write_log(
        claims.get('sub', 'unknown'),
        claims.get('email', ''),
        'PLANT_UPDATED',
        'PLANT',
        new_name,
        {'previous_scientific_name': original_name, 'common_name': plant.get('common_name', '')}
    )
    return cors_response(200, {'plant': _plant_response(plant)})


def _delete_plant(event, claims):
    scientific_name = _path_scientific_name(event)
    if not scientific_name:
        return cors_response(400, {'error': 'Missing scientific_name path parameter'})

    existing = table.get_item(Key={'scientific_name': scientific_name}).get('Item')
    if not existing:
        return cors_response(404, {'error': 'Plant not found'})

    table.delete_item(Key={'scientific_name': scientific_name})
    _clear_cache()
    write_log(
        claims.get('sub', 'unknown'),
        claims.get('email', ''),
        'PLANT_DELETED',
        'PLANT',
        scientific_name,
        {'common_name': existing.get('common_name', '')}
    )
    return cors_response(200, {'message': 'Plant deleted'})


def lambda_handler(event, context):
    """Admin plant database list/create/update/delete handler."""
    claims, err = _require_admin(event)
    if err:
        return err

    try:
        method = event.get('httpMethod', 'GET').upper()
        if method == 'GET':
            return _list_plants(event)
        if method == 'POST':
            return _create_plant(event, claims)
        if method == 'PUT':
            return _update_plant(event, claims)
        if method == 'DELETE':
            return _delete_plant(event, claims)

        return cors_response(405, {'error': 'Method not allowed'})

    except Exception as e:
        print(f"Error: {str(e)}")
        return cors_response(500, {'error': 'Internal server error'})
