import json
import math
import os
import boto3
from datetime import datetime
from decimal import Decimal
from handlers.utils import cors_response

dynamodb = boto3.resource('dynamodb')
FEEDBACK_TABLE = os.environ.get('FEEDBACK_TABLE', 'PlanToxiFindScanFeedback')


def lambda_handler(event, context):
    http_method = event.get('httpMethod', '')
    if http_method == 'OPTIONS':
        return cors_response(200, {'message': 'OK'})

    if http_method != 'POST':
        return cors_response(405, {'error': 'Method not allowed'})

    try:
        body = json.loads(event.get('body') or '{}')
        predicted_species = str(body.get('predicted_species') or '').strip()[:120]
        if not predicted_species:
            return cors_response(400, {'error': 'predicted_species is required'})

        try:
            raw_conf = float(body.get('confidence', 0.0))
        except (TypeError, ValueError):
            return cors_response(400, {'error': 'Invalid confidence value'})
        if not math.isfinite(raw_conf) or raw_conf < 0.0 or raw_conf > 1.0:
            return cors_response(400, {'error': 'confidence must be between 0.0 and 1.0'})

        feedback_id = str(body.get('feedback_id') or ('fb_' + str(int(datetime.utcnow().timestamp() * 1000))))[:80]
        confidence = Decimal(str(round(raw_conf, 4)))
        is_correct = bool(body.get('is_correct', True))
        device_id = str(body.get('device_id') or 'anonymous')[:80]
        alternate_species = body.get('alternate_species')
        if alternate_species is not None:
            alternate_species = str(alternate_species).strip()[:120] or None
        timestamp = str(body.get('timestamp') or (datetime.utcnow().isoformat() + 'Z'))[:40]

        item = {
            'feedback_id': feedback_id,
            'device_id': device_id,
            'predicted_species': predicted_species,
            'confidence': confidence,
            'is_correct': is_correct,
            'timestamp': timestamp,
        }
        if alternate_species:
            item['alternate_species'] = alternate_species

        table = dynamodb.Table(FEEDBACK_TABLE)
        table.put_item(Item=item)

        return cors_response(201, {
            'message': 'Feedback recorded successfully',
            'feedback_id': feedback_id
        })
    except Exception as e:
        print('Error recording scan feedback:', str(e))
        return cors_response(500, {'error': 'Failed to record scan feedback'})
