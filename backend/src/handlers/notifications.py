"""
User Notification Handlers
- Get notifications for the authenticated user
- Mark a notification as read
- Mark all notifications as read
- Dispatch social activity notifications (likes, comments, endorsements, verifications)
"""

import json
import os
import uuid
import time
import boto3
from boto3.dynamodb.conditions import Key
from handlers.utils import decimal_to_number, cors_response

dynamodb = boto3.resource('dynamodb')
NOTIFICATIONS_TABLE = os.environ.get('NOTIFICATIONS_TABLE', 'PlanToxiFindNotifications')


def create_social_notification(
    target_user_id: str,
    actor_id: str,
    actor_name: str,
    notif_type: str,
    submission_id: str,
    post_title: str = '',
    post_image_url: str = '',
    actor_photo: str = None,
    comment_text: str = None,
    comment_id: str = None,
    expert_role: str = None,
    verified_label: str = None,
):
    """
    Creates or updates a notification for target_user_id.
    - Suppresses self-notifications (actor_id == target_user_id).
    - Aggregates LIKE notifications per post so users aren't spammed with multiple rows.
    """
    try:
        if not target_user_id or not actor_id:
            return
        if target_user_id == actor_id:
            return  # Self-action suppression: Don't notify on own actions

        table = dynamodb.Table(NOTIFICATIONS_TABLE)
        now_ts = str(int(time.time()))

        if notif_type == 'LIKE':
            # Deterministic key per post and recipient to enable rolling aggregation
            notif_id = f"LIKE#{submission_id}#{target_user_id}"

            try:
                existing = table.get_item(Key={'notification_id': notif_id}).get('Item')
                if existing and not existing.get('is_read', False):
                    # Update existing unread like notification
                    current_count = int(existing.get('actor_count', 1))
                    new_count = current_count + 1
                    table.update_item(
                        Key={'notification_id': notif_id},
                        UpdateExpression="SET actor_count = :count, actor_name = :actor_name, actor_photo = :photo, #ts = :ts, post_title = :title, post_image_url = :img, is_read = :unread",
                        ExpressionAttributeNames={'#ts': 'timestamp'},
                        ExpressionAttributeValues={
                            ':count': new_count,
                            ':actor_name': actor_name,
                            ':photo': actor_photo or '',
                            ':ts': now_ts,
                            ':title': post_title or existing.get('post_title', 'Post'),
                            ':img': post_image_url or existing.get('post_image_url', ''),
                            ':unread': False,
                        }
                    )
                    return
            except Exception as check_err:
                print(f"Error checking existing like notification: {check_err}")

            # If not existing or was already marked read, create fresh aggregated notification
            item = {
                'notification_id': notif_id,
                'user_id': target_user_id,
                'actor_id': actor_id,
                'actor_name': actor_name,
                'actor_photo': actor_photo or '',
                'actor_count': 1,
                'type': 'LIKE',
                'submission_id': submission_id,
                'post_title': post_title or 'Post',
                'post_image_url': post_image_url or '',
                'is_read': False,
                'timestamp': now_ts,
            }
            table.put_item(Item=item)

        else:
            # Non-aggregated notifications (COMMENT, EXPERT_OPINION, ENDORSEMENT, EXPERT_VERIFIED, COMMENT_LIKE)
            notif_id = str(uuid.uuid4())
            item = {
                'notification_id': notif_id,
                'user_id': target_user_id,
                'actor_id': actor_id,
                'actor_name': actor_name,
                'actor_photo': actor_photo or '',
                'type': notif_type,
                'submission_id': submission_id,
                'post_title': post_title or 'Post',
                'post_image_url': post_image_url or '',
                'is_read': False,
                'timestamp': now_ts,
            }
            if comment_text:
                item['comment_text'] = comment_text[:150]
            if comment_id:
                item['comment_id'] = comment_id
            if expert_role:
                item['expert_role'] = expert_role
            if verified_label:
                item['verified_label'] = verified_label

            table.put_item(Item=item)

    except Exception as e:
        # Non-blocking: Logging notification failure shouldn't crash primary user action
        print(f"Error dispatching social notification: {e}")


def get_notifications_handler(event, context):
    """
    GET /notifications
    Returns all notifications for the authenticated user, sorted by timestamp descending.
    """
    claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
    user_id = claims.get('sub')
    if not user_id:
        return cors_response(401, {'error': 'Authentication required'})

    try:
        table = dynamodb.Table(NOTIFICATIONS_TABLE)
        response = table.query(
            IndexName='UserNotificationsIndex',
            KeyConditionExpression=Key('user_id').eq(user_id),
            ScanIndexForward=False,  # newest first
        )

        items = decimal_to_number(response.get('Items', []))
        # Count unread
        unread_count = sum(1 for item in items if not item.get('is_read', False))

        return cors_response(200, {
            'notifications': items,
            'unread_count': unread_count,
        })

    except Exception as e:
        print(f"Error fetching notifications: {e}")
        return cors_response(500, {'error': 'Failed to fetch notifications'})


def dismiss_handler(event, context):
    """
    DELETE /notifications/{notification_id}
    Permanently removes a notification for the authenticated user.
    """
    claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
    user_id = claims.get('sub')
    if not user_id:
        return cors_response(401, {'error': 'Authentication required'})

    try:
        notification_id = event.get('pathParameters', {}).get('notification_id')
        if not notification_id:
            return cors_response(400, {'error': 'Missing notification_id'})

        table = dynamodb.Table(NOTIFICATIONS_TABLE)

        response = table.get_item(Key={'notification_id': notification_id})
        item = response.get('Item')
        if not item:
            return cors_response(404, {'error': 'Notification not found'})
        if item.get('user_id') != user_id:
            return cors_response(403, {'error': 'Not your notification'})

        table.delete_item(Key={'notification_id': notification_id})

        return cors_response(200, {'message': 'Notification dismissed'})

    except Exception as e:
        print(f"Error dismissing notification: {e}")
        return cors_response(500, {'error': 'Failed to dismiss notification'})


def mark_read_handler(event, context):
    """
    POST /notifications/read
    Body: { notification_id }
    Marks a single notification as read.
    """
    claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
    user_id = claims.get('sub')
    if not user_id:
        return cors_response(401, {'error': 'Authentication required'})

    try:
        body = json.loads(event.get('body', '{}'))
        notification_id = body.get('notification_id')
        if not notification_id:
            return cors_response(400, {'error': 'Missing notification_id'})

        table = dynamodb.Table(NOTIFICATIONS_TABLE)

        # Verify the notification belongs to this user before marking
        response = table.get_item(Key={'notification_id': notification_id})
        item = response.get('Item')
        if not item:
            return cors_response(404, {'error': 'Notification not found'})
        if item.get('user_id') != user_id:
            return cors_response(403, {'error': 'Not your notification'})

        table.update_item(
            Key={'notification_id': notification_id},
            UpdateExpression="SET is_read = :val",
            ExpressionAttributeValues={':val': True}
        )

        return cors_response(200, {'message': 'Notification marked as read'})

    except Exception as e:
        print(f"Error marking notification: {e}")
        return cors_response(500, {'error': 'Failed to mark notification as read'})


def mark_all_read_handler(event, context):
    """
    POST /notifications/read-all
    Marks all notifications for the authenticated user as read.
    """
    claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
    user_id = claims.get('sub')
    if not user_id:
        return cors_response(401, {'error': 'Authentication required'})

    try:
        table = dynamodb.Table(NOTIFICATIONS_TABLE)
        response = table.query(
            IndexName='UserNotificationsIndex',
            KeyConditionExpression=Key('user_id').eq(user_id),
        )
        items = response.get('Items', [])

        with table.batch_writer() as batch:
            for item in items:
                if not item.get('is_read', False):
                    item['is_read'] = True
                    batch.put_item(Item=item)

        return cors_response(200, {'message': 'All notifications marked as read'})

    except Exception as e:
        print(f"Error marking all notifications as read: {e}")
        return cors_response(500, {'error': 'Failed to mark all notifications as read'})
