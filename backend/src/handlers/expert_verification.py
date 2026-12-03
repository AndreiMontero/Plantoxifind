"""
Expert Verification Lambda Handler
Handles submission of expert verification requests (PRC ID, credentials).
Validates image size before Base64 decode and stores verification images
privately, returning presigned URLs to admins.
"""

import json
import boto3
import os
import uuid
import base64
from datetime import datetime
from handlers.utils import decimal_to_number, cors_response, require_role
from handlers.admin_logs import write_log

dynamodb = boto3.resource('dynamodb')
cognito = boto3.client('cognito-idp')
s3 = boto3.client('s3')

VERIFICATIONS_TABLE = os.environ.get('VERIFICATIONS_TABLE_NAME')
USER_POOL_ID = os.environ.get('COGNITO_USER_POOL_ID')
BUCKET_NAME = os.environ.get('BUCKET_NAME')
NOTIFICATIONS_TABLE = os.environ.get('NOTIFICATIONS_TABLE', 'PlanToxiFindNotifications')

verifications_table = dynamodb.Table(VERIFICATIONS_TABLE)


def _send_verification_notification(user_id, notif_type, admin_message=''):
    """Sends a notification to the user when their expert application is approved or rejected."""
    if not user_id:
        return
    try:
        table = dynamodb.Table(NOTIFICATIONS_TABLE)
        notification_id = str(uuid.uuid4())
        now_ts = datetime.utcnow().isoformat() + 'Z'
        table.put_item(Item={
            'notification_id': notification_id,
            'user_id': user_id,
            'type': notif_type,
            'admin_message': admin_message,
            'submission_id': '',
            'post_title': 'Expert Verification',
            'post_image_url': '',
            'is_read': False,
            'timestamp': now_ts,
        })
    except Exception as e:
        print(f"Error sending expert verification notification: {e}")

# Max Base64-encoded size allowed per image.
MAX_IMAGE_B64_BYTES = 4_000_000  # ~3MB decoded


def _presign_s3_url(image_url):
    """Convert a private s3:// image URI to a short-lived HTTPS URL."""
    if not image_url or not image_url.startswith('s3://'):
        return image_url or None

    try:
        parts = image_url.replace('s3://', '').split('/', 1)
        bucket, key = parts[0], parts[1]
        return s3.generate_presigned_url(
            'get_object',
            Params={'Bucket': bucket, 'Key': key},
            ExpiresIn=900
        )
    except Exception as e:
        print(f"Failed to generate presigned URL for {image_url}: {e}")
        return None


def _decode_required_image(body, field_name, display_name):
    """Validate and decode a required Base64 image field from a request body."""
    raw_b64 = body.get(field_name)
    if not raw_b64:
        return None, cors_response(400, {'error': f'{display_name} image is required'})

    if not isinstance(raw_b64, str):
        return None, cors_response(400, {'error': f'{display_name} image data must be Base64 text'})

    if len(raw_b64) > MAX_IMAGE_B64_BYTES:
        return None, cors_response(413, {
            'error': f'{display_name} image too large. Maximum encoded size is 4MB. '
                     f'Received ~{len(raw_b64) // 1_000_000}MB encoded.'
        })

    try:
        return base64.b64decode(raw_b64, validate=True), None
    except Exception:
        return None, cors_response(400, {'error': f'Invalid Base64 data for {display_name} image'})


def _decode_optional_image(body, field_name, display_name):
    """Validate and decode an optional Base64 image field from a request body."""
    raw_b64 = body.get(field_name)
    if not raw_b64:
        return None, None

    if not isinstance(raw_b64, str):
        return None, cors_response(400, {'error': f'{display_name} image data must be Base64 text'})

    if len(raw_b64) > MAX_IMAGE_B64_BYTES:
        return None, cors_response(413, {
            'error': f'{display_name} image too large. Maximum encoded size is 4MB. '
                     f'Received ~{len(raw_b64) // 1_000_000}MB encoded.'
        })

    try:
        return base64.b64decode(raw_b64, validate=True), None
    except Exception:
        return None, cors_response(400, {'error': f'Invalid Base64 data for {display_name} image'})


def list_pending_verifications_handler(event, context):
    """List all pending verification requests with presigned image URLs"""
    _, err = require_role(event, ('Admin',))
    if err:
        return err
    try:
        response = verifications_table.scan(
            FilterExpression='#status = :pending',
            ExpressionAttributeNames={'#status': 'status'},
            ExpressionAttributeValues={':pending': 'PENDING'}
        )

        verifications = response.get('Items', [])
        verifications.sort(key=lambda x: x.get('submitted_at', ''), reverse=True)

        # Convert s3:// URIs to presigned HTTPS URLs so the browser can load them
        for v in verifications:
            v['prc_id_image_url'] = _presign_s3_url(v.get('prc_id_image_url', ''))
            v['selfie_image_url'] = _presign_s3_url(v.get('selfie_image_url', ''))

        return cors_response(200, {'verifications': verifications})

    except Exception as e:
        print(f"Error listing verifications: {str(e)}")
        return cors_response(500, {'error': 'Failed to list verifications'})


def approve_verification_handler(event, context):
    """Approve a verification request and update user role to Expert"""
    claims, err = require_role(event, ('Admin',))
    if err:
        return err
    try:
        verification_id = event['pathParameters']['verification_id']

        response = verifications_table.get_item(Key={'verification_id': verification_id})
        verification = response.get('Item')

        if not verification:
            return cors_response(404, {'error': 'Verification not found'})

        admin_id = claims.get('sub', 'unknown')
        admin_email = claims.get('email') or claims.get('cognito:username') or 'unknown'
        reviewed_by = admin_email if admin_email != 'unknown' else admin_id

        verifications_table.update_item(
            Key={'verification_id': verification_id},
            UpdateExpression='SET #status = :approved, reviewed_at = :now, reviewed_by = :admin',
            ExpressionAttributeNames={'#status': 'status'},
            ExpressionAttributeValues={
                ':approved': 'APPROVED',
                ':now': datetime.utcnow().isoformat() + 'Z',
                ':admin': reviewed_by
            }
        )

        username = verification.get('email', verification.get('user_id'))
        cognito.admin_update_user_attributes(
            UserPoolId=USER_POOL_ID,
            Username=username,
            UserAttributes=[{'Name': 'custom:role', 'Value': 'Expert'}]
        )

        write_log(admin_id, admin_email, 'VERIFICATION_APPROVED', 'VERIFICATION',
                  verification_id, {'user': username, 'name': verification.get('full_name', '')})

        user_id = verification.get('user_id')
        if user_id:
            _send_verification_notification(
                user_id,
                'EXPERT_APPLICATION_APPROVED',
                'Congratulations! Your application to become a verified Expert has been approved! You now have Expert privileges.'
            )

        return cors_response(200, {'message': 'Verification approved, user is now an Expert'})

    except Exception as e:
        print(f"Error approving verification: {str(e)}")
        return cors_response(500, {'error': 'Failed to approve verification'})


def reject_verification_handler(event, context):
    """Reject a verification request"""
    claims, err = require_role(event, ('Admin',))
    if err:
        return err
    try:
        verification_id = event['pathParameters']['verification_id']
        body = json.loads(event.get('body') or '{}')
        rejection_reason = body.get('reason', 'Not specified')

        response = verifications_table.get_item(Key={'verification_id': verification_id})
        verification = response.get('Item')

        if not verification:
            return cors_response(404, {'error': 'Verification not found'})

        admin_id = claims.get('sub', 'unknown')
        admin_email = claims.get('email') or claims.get('cognito:username') or 'unknown'
        reviewed_by = admin_email if admin_email != 'unknown' else admin_id

        verifications_table.update_item(
            Key={'verification_id': verification_id},
            UpdateExpression='SET #status = :rejected, reviewed_at = :now, reviewed_by = :admin, rejection_reason = :reason',
            ExpressionAttributeNames={'#status': 'status'},
            ExpressionAttributeValues={
                ':rejected': 'REJECTED',
                ':now': datetime.utcnow().isoformat() + 'Z',
                ':admin': reviewed_by,
                ':reason': rejection_reason
            }
        )

        write_log(admin_id, admin_email, 'VERIFICATION_REJECTED', 'VERIFICATION',
                  verification_id, {'reason': rejection_reason,
                                    'name': verification.get('full_name', '')})

        user_id = verification.get('user_id')
        if user_id:
            msg = rejection_reason if rejection_reason and rejection_reason != 'Not specified' else 'Your application to become an Expert was not approved. Please verify your credentials and feel free to reapply.'
            _send_verification_notification(
                user_id,
                'EXPERT_APPLICATION_REJECTED',
                msg
            )

        return cors_response(200, {'message': 'Verification rejected'})

    except Exception as e:
        print(f"Error rejecting verification: {str(e)}")
        return cors_response(500, {'error': 'Failed to reject verification'})


def submit_verification_request_handler(event, context):
    """
    Submit a new expert verification request.

    'prc_id_image' is required for new submissions. 'selfie_image' is accepted
    as an optional legacy field so older app versions remain compatible.
    Images are validated for size and Base64 correctness before decoding.
    """
    try:
        body = json.loads(event['body'])
        user_id = event['requestContext']['authorizer']['claims']['sub']
        email = event['requestContext']['authorizer']['claims']['email']

        verification_id = f"ver_{uuid.uuid4().hex[:12]}"
        full_name = str(body.get('full_name') or '').strip()
        prc_id_number = str(body.get('prc_id_number') or '').strip()
        profession = str(body.get('profession') or '').strip()

        if not full_name or not prc_id_number or not profession:
            return cors_response(400, {
                'error': 'Full name, PRC ID number, and profession are required'
            })

        prc_image_data, error_response = _decode_required_image(body, 'prc_id_image', 'PRC ID')
        if error_response:
            return error_response

        selfie_image_data, error_response = _decode_optional_image(body, 'selfie_image', 'Selfie with PRC ID')
        if error_response:
            return error_response

        prc_image_key = f"prc_images/{user_id}_{verification_id}.jpg"

        s3.put_object(
            Bucket=BUCKET_NAME,
            Key=prc_image_key,
            Body=prc_image_data,
            ContentType='image/jpeg'
        )

        prc_id_image_url = f"s3://{BUCKET_NAME}/{prc_image_key}"

        verification = {
            'verification_id': verification_id,
            'user_id': user_id,
            'email': email,
            'full_name': full_name,
            'prc_id_number': prc_id_number,
            'prc_id_image_url': prc_id_image_url,
            'profession': profession,
            'status': 'PENDING',
            'submitted_at': datetime.utcnow().isoformat() + 'Z'
        }

        if selfie_image_data is not None:
            selfie_image_key = f"verification_selfies/{user_id}_{verification_id}.jpg"
            s3.put_object(
                Bucket=BUCKET_NAME,
                Key=selfie_image_key,
                Body=selfie_image_data,
                ContentType='image/jpeg'
            )
            verification['selfie_image_url'] = f"s3://{BUCKET_NAME}/{selfie_image_key}"

        verifications_table.put_item(Item=verification)

        return cors_response(201, {
            'message': 'Verification request submitted',
            'verification_id': verification_id
        })

    except Exception as e:
        print(f"Error submitting verification: {str(e)}")
        return cors_response(500, {'error': 'Failed to submit verification'})


def get_presigned_image_url_handler(event, context):
    """
    Generate a short-lived presigned GET URL for admins to view a PRC ID image.
    Since the bucket is now private, images cannot be viewed without this.
    GET /admin/verifications/{verification_id}/image
    """
    _, err = require_role(event, ('Admin',))
    if err:
        return err
    try:
        verification_id = event['pathParameters']['verification_id']

        response = verifications_table.get_item(Key={'verification_id': verification_id})
        verification = response.get('Item')
        if not verification:
            return cors_response(404, {'error': 'Verification not found'})

        image_url = verification.get('prc_id_image_url', '')
        if not image_url or not image_url.startswith('s3://'):
            return cors_response(404, {'error': 'No image on record for this verification'})

        # Parse s3://bucket/key
        parts = image_url.replace('s3://', '').split('/', 1)
        bucket, key = parts[0], parts[1]

        presigned_url = s3.generate_presigned_url(
            'get_object',
            Params={'Bucket': bucket, 'Key': key},
            ExpiresIn=300  # URL valid for 5 minutes
        )

        return cors_response(200, {'presigned_url': presigned_url})

    except Exception as e:
        print(f"Error generating presigned URL: {str(e)}")
        return cors_response(500, {'error': 'Failed to generate image URL'})
