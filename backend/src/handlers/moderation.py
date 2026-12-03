"""
Post Moderation Handlers
- Flag for Appeal: hides post, notifies user to edit it
- Permanent Delete: removes post forever, notifies user with warning
"""

import json
import os
import uuid
import boto3
from datetime import datetime
from decimal import Decimal, InvalidOperation
from boto3.dynamodb.conditions import Attr, Key
from handlers.utils import cors_response, require_role
from handlers.admin_logs import write_log
from handlers.report_events import mark_submission_reports_resolved

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
COMMENTS_TABLE = os.environ.get('COMMENTS_TABLE', 'PlanToxiFindComments')
NOTIFICATIONS_TABLE = os.environ.get('NOTIFICATIONS_TABLE', 'PlanToxiFindNotifications')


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


def _require_admin(event):
    claims, err = require_role(event, ('Admin',))
    return err if err else claims


def _create_notification(user_id, notif_type, submission_id, admin_message,
                         post_title='', post_image_url=''):
    """Insert a notification record into DynamoDB."""
    table = dynamodb.Table(NOTIFICATIONS_TABLE)
    notification_id = str(uuid.uuid4())
    timestamp = datetime.utcnow().isoformat() + 'Z'

    table.put_item(Item={
        'notification_id': notification_id,
        'user_id': user_id,
        'type': notif_type,           # FLAGGED_FOR_EDIT | PERMANENTLY_DELETED
        'submission_id': submission_id,
        'admin_message': admin_message,
        'post_title': post_title,
        'post_image_url': post_image_url,
        'is_read': False,
        'timestamp': timestamp,
    })
    return notification_id


def _delete_flagged_notifications_for_submission(submission_id):
    """Remove stale edit/appeal notifications for a deleted submission."""
    table = dynamodb.Table(NOTIFICATIONS_TABLE)
    scan_kwargs = {
        'FilterExpression': Attr('submission_id').eq(submission_id) &
                            Attr('type').eq('FLAGGED_FOR_EDIT'),
        'ProjectionExpression': 'notification_id',
    }

    while True:
        response = table.scan(**scan_kwargs)
        for item in response.get('Items', []):
            table.delete_item(Key={'notification_id': item['notification_id']})

        last_key = response.get('LastEvaluatedKey')
        if not last_key:
            break
        scan_kwargs['ExclusiveStartKey'] = last_key


def flag_for_appeal_handler(event, context):
    """
    POST /admin/moderate/flag
    Body: { submission_id, message }
    Sets submission status to FLAGGED and creates a notification.
    """
    auth = _require_admin(event)
    if isinstance(auth, dict) and auth.get('statusCode') in (401, 403):
        return auth

    try:
        body = json.loads(event['body'])
        submission_id = body.get('submission_id')
        admin_message = body.get('message', 'Your post has been flagged for review.')

        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)

        # Fetch the submission to get the owner and post info
        response = submissions_table.get_item(Key={'submission_id': submission_id})
        item = response.get('Item')
        if not item:
            return cors_response(404, {'error': 'Submission not found'})

        user_id = item.get('user_id')
        post_title = item.get('notes', 'Untitled Post')
        post_image_url = item.get('image_url', '')
        admin_id = auth.get('sub', 'unknown') if isinstance(auth, dict) else 'unknown'

        mark_submission_reports_resolved(
            submission_id=submission_id,
            resolution_action='FLAGGED_FOR_EDIT',
            resolved_by=admin_id,
        )

        # Set status to FLAGGED and clear report data
        submissions_table.update_item(
            Key={'submission_id': submission_id},
            UpdateExpression=(
                "SET #status = :flagged, moderation_message = :msg "
                "REMOVE reports, report_count, reporter_ids"
            ),
            ExpressionAttributeNames={'#status': 'status'},
            ExpressionAttributeValues={
                ':flagged': 'FLAGGED',
                ':msg': admin_message,
            }
        )

        # Create a notification for the post owner
        notif_id = _create_notification(
            user_id=user_id,
            notif_type='FLAGGED_FOR_EDIT',
            submission_id=submission_id,
            admin_message=admin_message,
            post_title=post_title,
            post_image_url=post_image_url,
        )

        write_log(admin_id, auth.get('email', '') if isinstance(auth, dict) else '',
                  'POST_FLAGGED', 'SUBMISSION', submission_id,
                  {'message': admin_message, 'post_title': post_title})

        return cors_response(200, {
            'message': 'Post flagged for appeal',
            'notification_id': notif_id,
            'submission_id': submission_id,
        })

    except Exception as e:
        print(f"Error flagging submission: {e}")
        return cors_response(500, {'error': 'Failed to flag submission'})


def permanent_delete_handler(event, context):
    """
    POST /admin/moderate/delete
    Body: { submission_id, message }
    Hard-deletes the submission + comments and creates a warning notification.
    """
    auth = _require_admin(event)
    if isinstance(auth, dict) and auth.get('statusCode') in (401, 403):
        return auth

    try:
        body = json.loads(event['body'])
        submission_id = body.get('submission_id')
        admin_message = body.get('message', 'Your post has been permanently removed for violating community guidelines.')

        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)

        # Fetch the submission to get the owner and post info BEFORE deleting
        response = submissions_table.get_item(Key={'submission_id': submission_id})
        item = response.get('Item')
        if not item:
            return cors_response(404, {'error': 'Submission not found'})

        user_id = item.get('user_id')
        post_title = item.get('notes', 'Untitled Post')
        post_image_url = item.get('image_url', '')
        admin_id = auth.get('sub', 'unknown') if isinstance(auth, dict) else 'unknown'

        mark_submission_reports_resolved(
            submission_id=submission_id,
            resolution_action='PERMANENTLY_DELETED',
            resolved_by=admin_id,
        )

        _delete_flagged_notifications_for_submission(submission_id)

        # Hard-delete the submission
        submissions_table.delete_item(Key={'submission_id': submission_id})

        # Delete all associated comments
        comments_table = dynamodb.Table(COMMENTS_TABLE)
        comment_response = comments_table.query(
            IndexName='SubmissionCommentsIndex',
            KeyConditionExpression=Key('submission_id').eq(submission_id)
        )
        for comment in comment_response.get('Items', []):
            comments_table.delete_item(Key={'comment_id': comment['comment_id']})

        # Create a warning notification for the post owner
        notif_id = _create_notification(
            user_id=user_id,
            notif_type='PERMANENTLY_DELETED',
            submission_id=submission_id,
            admin_message=admin_message,
            post_title=post_title,
            post_image_url=post_image_url,
        )

        write_log(admin_id, auth.get('email', '') if isinstance(auth, dict) else '',
                  'POST_DELETED', 'SUBMISSION', submission_id,
                  {'message': admin_message, 'post_title': post_title})

        return cors_response(200, {
            'message': 'Post permanently deleted and user notified',
            'notification_id': notif_id,
            'submission_id': submission_id,
        })

    except Exception as e:
        print(f"Error permanently deleting submission: {e}")
        return cors_response(500, {'error': 'Failed to delete submission'})


def get_own_submission_handler(event, context):
    """
    GET /submit/{submission_id}/mine
    Returns a submission ONLY if the caller is the post owner.
    Used to let users view their own flagged/hidden posts.
    """
    claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
    user_id = claims.get('sub')
    if not user_id:
        return cors_response(401, {'error': 'Authentication required'})

    try:
        submission_id = event.get('pathParameters', {}).get('submission_id')
        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)
        response = submissions_table.get_item(Key={'submission_id': submission_id})
        item = response.get('Item')

        if not item:
            return cors_response(404, {'error': 'Submission not found'})

        if item.get('user_id') != user_id:
            return cors_response(403, {'error': 'Not your submission'})

        # Convert Decimal types for JSON serialization
        from handlers.utils import decimal_to_number
        return cors_response(200, {'submission': decimal_to_number(item)})

    except Exception as e:
        print(f"Error fetching own submission: {e}")
        return cors_response(500, {'error': 'Failed to fetch submission'})


def edit_submission_handler(event, context):
    """
    PUT /submit/{submission_id}/edit
    Body: { notes, location }
    Only the post owner can edit. On edit, status is restored to VERIFIED.
    """
    claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
    user_id = claims.get('sub')
    if not user_id:
        return cors_response(401, {'error': 'Authentication required'})

    try:
        submission_id = event.get('pathParameters', {}).get('submission_id')
        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        body = json.loads(event['body'])
        new_notes = body.get('notes')
        new_location = body.get('location')
        replace_image = body.get('replace_image', False)
        try:
            latitude = _parse_coordinate(body.get('location_latitude'), -90, 90)
            longitude = _parse_coordinate(body.get('location_longitude'), -180, 180)
        except ValueError:
            return cors_response(400, {'error': 'Invalid location coordinates'})
        if (latitude is None) != (longitude is None):
            return cors_response(400, {'error': 'Both latitude and longitude are required'})

        if not new_notes or not new_notes.strip():
            return cors_response(400, {'error': 'Notes cannot be empty'})

        submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)

        # Verify ownership
        response = submissions_table.get_item(Key={'submission_id': submission_id})
        item = response.get('Item')
        if not item:
            return cors_response(404, {'error': 'Submission not found'})
        if item.get('user_id') != user_id:
            return cors_response(403, {'error': 'Not your submission'})

        # Build update expression
        set_parts = ["notes = :notes", "#status = :verified"]
        remove_parts = ["moderation_message"]
        expr_names = {'#status': 'status'}
        expr_values = {
            ':notes': new_notes.strip(),
            ':verified': 'VERIFIED',
        }

        if new_location:
            set_parts.append("#loc = :loc")
            expr_names['#loc'] = 'location'
            expr_values[':loc'] = new_location.strip()

        if latitude is not None and longitude is not None:
            set_parts.extend([
                "location_latitude = :lat",
                "location_longitude = :lng",
                "is_outside_ncr = :outside_ncr",
            ])
            expr_values[':lat'] = latitude
            expr_values[':lng'] = longitude
            expr_values[':outside_ncr'] = bool(body.get('is_outside_ncr', False))
        else:
            remove_parts.extend([
                "location_latitude",
                "location_longitude",
                "is_outside_ncr",
            ])

        # Generate presigned upload URL if user wants to replace image
        upload_url = None
        if replace_image:
            bucket_name = os.environ.get('UPLOAD_BUCKET')
            if bucket_name:
                image_key = f"{submission_id}.jpg"
                s3_client = boto3.client('s3')
                upload_url = s3_client.generate_presigned_url(
                    'put_object',
                    Params={
                        'Bucket': bucket_name,
                        'Key': image_key,
                        'ContentType': 'image/jpeg',
                    },
                    ExpiresIn=300,
                )
                new_image_url = f"https://{bucket_name}.s3.amazonaws.com/{image_key}"
                set_parts.append("image_url = :img")
                expr_values[':img'] = new_image_url

        update_expr = "SET " + ", ".join(set_parts) + " REMOVE " + ", ".join(remove_parts)

        submissions_table.update_item(
            Key={'submission_id': submission_id},
            UpdateExpression=update_expr,
            ExpressionAttributeNames=expr_names,
            ExpressionAttributeValues=expr_values,
        )

        resp_body = {
            'message': 'Post updated and restored to community feed',
            'submission_id': submission_id,
        }
        if upload_url:
            resp_body['upload_url'] = upload_url

        return cors_response(200, resp_body)

    except Exception as e:
        print(f"Error editing submission: {e}")
        return cors_response(500, {'error': 'Failed to edit submission'})
