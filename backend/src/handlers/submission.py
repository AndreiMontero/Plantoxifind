import json
import uuid
import boto3
import os
import base64
from datetime import datetime
from decimal import Decimal, InvalidOperation
from handlers.utils import cors_response, contains_banned_keyword
from handlers.plants import resolve_catalog_species

# Initialize DynamoDB client
dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
PLANTS_TABLE = os.environ.get('PLANTS_TABLE', 'PlanToxiFindPlants')
table = dynamodb.Table(SUBMISSIONS_TABLE)
plants_table = dynamodb.Table(PLANTS_TABLE)


def _parse_coordinate(value, minimum, maximum):
    if value is None or value == "":
        return None
    try:
        coordinate = Decimal(str(value))
    except (InvalidOperation, ValueError):
        raise ValueError("Invalid coordinate")
    if coordinate < Decimal(str(minimum)) or coordinate > Decimal(str(maximum)):
        raise ValueError("Coordinate out of range")
    return coordinate

def lambda_handler(event, context):
    """
    Handles plant submissions from the mobile app.
    user_id is resolved from Cognito JWT claims — never trusted from the body.
    """
    try:
        # Read user identity from Cognito claims rather than the request body
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})

        # Parse body
        body = json.loads(event.get('body', '{}'))

        # Create submission record
        submission_id = str(uuid.uuid4())
        timestamp = datetime.utcnow().isoformat() + 'Z'

        # Validate and cap image_count
        image_count = int(body.get('image_count', 1))
        if image_count <= 0:
            image_count = 1
        if image_count > 5:
            image_count = 5  # Max 5 images

        # Generate S3 Keys and Presigned URLs
        bucket_name = os.environ.get('UPLOAD_BUCKET')
        s3_client = boto3.client('s3')
        
        presigned_urls = []
        image_urls = []
        
        for i in range(image_count):
            image_key = f"submissions/{submission_id}_{i}.jpg" if image_count > 1 else f"submissions/{submission_id}.jpg"
            try:
                presigned_url = s3_client.generate_presigned_url(
                    'put_object',
                    Params={
                        'Bucket': bucket_name,
                        'Key': image_key,
                        'ContentType': 'image/jpeg'
                    },
                    ExpiresIn=300  # 5 minutes
                )
                image_url = f"https://{bucket_name}.s3.amazonaws.com/{image_key}"
                presigned_urls.append(presigned_url)
                image_urls.append(image_url)
            except Exception as e:
                print(f"Error generating presigned URL for {image_key}: {e}")


        post_type = body.get('post_type', 'QUESTION')
        user_role = claims.get('custom:role', 'User')
        if post_type not in ['QUESTION', 'EDUCATIONAL']:
            post_type = 'QUESTION'

        try:
            latitude = _parse_coordinate(body.get('location_latitude'), -90, 90)
            longitude = _parse_coordinate(body.get('location_longitude'), -180, 180)
        except ValueError:
            return cors_response(400, {'error': 'Invalid location coordinates'})
        if (latitude is None) != (longitude is None):
            return cors_response(400, {'error': 'Both latitude and longitude are required'})

        # 1. Proactive Text Moderation Gate
        has_banned_word = contains_banned_keyword(body.get('title', '')) or contains_banned_keyword(body.get('notes', ''))
        if has_banned_word:
            return cors_response(400, {
                'error': 'Post rejected: Caption contains prohibited or inappropriate language.',
                'code': 'BANNED_KEYWORD'
            })

        # 2. Proactive AI Vision Moderation Gate (Amazon Rekognition)
        image_preview_b64 = body.get('image_preview')
        if image_preview_b64:
            try:
                if ',' in image_preview_b64:
                    image_preview_b64 = image_preview_b64.split(',', 1)[1]
                preview_bytes = base64.b64decode(image_preview_b64)

                rekognition = boto3.client('rekognition', region_name=os.environ.get('AWS_REGION', 'ap-southeast-1'))
                rek_resp = rekognition.detect_moderation_labels(
                    Image={'Bytes': preview_bytes},
                    MinConfidence=60.0
                )
                mod_labels = rek_resp.get('ModerationLabels', [])
                if mod_labels:
                    flagged = []
                    for l in mod_labels:
                        name = l.get('Name')
                        parent = l.get('ParentName')
                        flagged.append(f"{parent} ({name})" if parent else name)
                    summary = ", ".join(list(dict.fromkeys(flagged))[:3])
                    print(f"[AI Moderation] Blocked post for user {user_id}: {summary}")
                    return cors_response(400, {
                        'error': f'Post rejected by AI Safety Gate: Inappropriate content detected ({summary}). Please ensure photos comply with community guidelines.',
                        'code': 'MODERATION_BLOCKED',
                        'labels': [l.get('Name') for l in mod_labels]
                    })
            except Exception as e:
                print(f"[AI Moderation] Rekognition check warning: {e}")

        # 3. Automated Botanical Insights (On-Device EfficientNet-B0 + DB Verification)
        ai_insight = None
        predicted_species = str(body.get('predicted_species') or '').strip()
        raw_conf = body.get('predicted_confidence')
        conf_ok = True
        if raw_conf is not None:
            try:
                conf_ok = float(raw_conf) >= 0.35
            except (TypeError, ValueError):
                conf_ok = False

        if predicted_species and conf_ok and predicted_species.lower() not in ('unknown', 'non plant', 'non_plant'):
            try:
                resolved = resolve_catalog_species(predicted_species)
                sci_name = resolved.get('canonical_name') or predicted_species.replace('_', ' ').strip()
                db_plant_info = {}
                if sci_name and sci_name != 'Unknown':
                    try:
                        db_resp = plants_table.get_item(Key={'scientific_name': sci_name})
                        if 'Item' in db_resp:
                            db_plant_info = db_resp['Item']
                    except Exception as e:
                        print(f"DynamoDB lookup failed for {sci_name}: {e}")

                if db_plant_info:
                    raw_danger = str(
                        db_plant_info.get('danger_level')
                        or db_plant_info.get('toxic_level')
                        or 'caution'
                    ).lower()

                    ai_insight = {
                        'scientific_name': sci_name,
                        'common_name': db_plant_info.get('common_name') or sci_name,
                        'danger_level': raw_danger,
                        'description': str(db_plant_info.get('description') or '').strip(),
                        'symptoms': str(db_plant_info.get('symptoms') or '').strip(),
                        'first_aid': str(db_plant_info.get('first_aid') or '').strip(),
                        'primary_uses': str(db_plant_info.get('primary_uses') or '').strip(),
                        'edibility_status': str(db_plant_info.get('edibility_status') or '').strip(),
                        'found_in_database': True,
                        'model_version': 'efficientnet-b0-tflite'
                    }
                    print(f"[Submission] Attached EfficientNet-B0 DB insight: {sci_name}")
            except Exception as e:
                print(f"[Submission] Automated DB insight error: {e}")
                ai_insight = None

        status = 'PENDING'
        item = {
            'submission_id': submission_id,
            'user_id': user_id,  # Always from verified Cognito claims
            'timestamp': timestamp,
            'status': status,
            'post_type': post_type,
            'title': body.get('title', ''),  # Used for EDUCATIONAL posts
            'likes_count': 0,
            'image_count': len(image_urls),
            'location': body.get('location', 'Unknown'),
            'notes': body.get('notes', ''),
            'image_urls': image_urls,
            'image_url': image_urls[0] if image_urls else None,
            'expert_review': None,
            'is_in_training_batch': False,
            'user_name': body.get('user_name', 'Unknown User'),
            'user_photo': body.get('user_photo'),
            'user_role': user_role,
            'ai_insight': ai_insight
        }

        if has_banned_word:
            item['flag_reason'] = 'BANNED_KEYWORD'
            item['flagged_at'] = timestamp

        if post_type == 'EDUCATIONAL':
            item['tip_author_role'] = user_role
            item['tip_status'] = 'EXPERT_VERIFIED' if user_role in ['Expert', 'Admin'] else 'COMMUNITY'
            item['expert_tip_endorsements'] = 0

        if latitude is not None and longitude is not None:
            item['location_latitude'] = latitude
            item['location_longitude'] = longitude
            item['is_outside_ncr'] = bool(body.get('is_outside_ncr', False))

        # Save to DynamoDB
        try:
            table.put_item(Item=item)
        except Exception as e:
            print(f"Warning: DB write failed: {e}")

        # 4. Insert Automated AI Identification Comment into PlanToxiFindComments
        if ai_insight and ai_insight.get('scientific_name'):
            try:
                comments_table_name = os.environ.get('COMMENTS_TABLE', 'PlanToxiFindComments')
                comments_table = dynamodb.Table(comments_table_name)
                sci = ai_insight.get('scientific_name')
                comm = ai_insight.get('common_name') or sci
                danger = str(ai_insight.get('danger_level', 'caution')).upper()
                desc = ai_insight.get('description', '')
                symp = ai_insight.get('symptoms', '')
                first_aid = ai_insight.get('first_aid', '')

                body_lines = [
                    f"[Botanical AI Preliminary Assessment]\n• Detected Species: {sci} ({comm})\n• Danger Risk Level: {danger}"
                ]
                if desc:
                    body_lines.append(f"• Botanical Description: {desc}")
                if symp:
                    body_lines.append(f"• Potential Symptoms: {symp}")
                if first_aid:
                    body_lines.append(f"• First-Aid Guidance: {first_aid}")
                body_lines.append("Note: Preliminary identification matched via on-device EfficientNet-B0 against the PlanToxiFind database. Registered PRC Experts may endorse or refine this identification.")

                ai_comment_id = f"ai_{submission_id}"
                ai_comment_item = {
                    'comment_id': ai_comment_id,
                    'submission_id': submission_id,
                    'user_id': 'system_bot_plantoxifind_ai',
                    'expert_name': 'PlanToxiFind Botanical AI',
                    'expert_role': 'Botanical AI Assistant',
                    'comment_type': 'EXPERT_OPINION',
                    'comment_text': "\n\n".join(body_lines),
                    'proposed_label': sci,
                    'endorsements': 0,
                    'likes_count': 0,
                    'timestamp': str(int(datetime.utcnow().timestamp())),
                }
                comments_table.put_item(Item=ai_comment_item)
                print(f"[Submission] Successfully inserted AI Botanical comment {ai_comment_id} for submission {submission_id}")
            except Exception as e:
                print(f"[Submission] Warning: Failed to insert AI Botanical comment: {e}")

        return cors_response(201, {
            'message': 'Submission received for review' if has_banned_word else 'Submission received',
            'submission_id': submission_id,
            'status': 'FLAGGED' if has_banned_word else 'PENDING_REVIEW',
            'upload_urls': presigned_urls,
            'image_urls': image_urls
        })

    except Exception as e:
        print(f"Error: {e}")
        return cors_response(500, {'error': 'Internal server error'})
