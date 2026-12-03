import json
import os
import boto3
from boto3.dynamodb.conditions import Key
from handlers.utils import decimal_to_number, cors_response
from handlers.notifications import create_social_notification

dynamodb = boto3.resource('dynamodb')
INTERACTIONS_TABLE = os.environ.get('INTERACTIONS_TABLE', 'PlanToxiFindInteractions')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
COMMENTS_TABLE = os.environ.get('COMMENTS_TABLE', 'PlanToxiFindComments')
interactions_table = dynamodb.Table(INTERACTIONS_TABLE)
submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)
comments_table = dynamodb.Table(COMMENTS_TABLE)


def interact_handler(event, context):
    """
    POST /submit/{submission_id}/interact
    Body: { "action": "LIKE" | "UNLIKE" | "FAVORITE" | "UNFAVORITE" }
    
    On LIKE:   puts LIKE#{submission_id} row, increments likes_count on the post.
    On UNLIKE: deletes LIKE#{submission_id} row, decrements likes_count.
    FAVORITE / UNFAVORITE work the same but use FAV#{submission_id} and don't touch likes_count.
    """
    try:
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})

        actor_name = claims.get('name') or claims.get('preferred_username') or claims.get('email', 'A member')
        actor_photo = claims.get('picture')

        submission_id = event['pathParameters']['submission_id']
        body = json.loads(event.get('body', '{}'))
        action = body.get('action', '').upper()

        if action not in ('LIKE', 'UNLIKE', 'FAVORITE', 'UNFAVORITE'):
            return cors_response(400, {'error': 'action must be LIKE, UNLIKE, FAVORITE, or UNFAVORITE'})

        is_like = action in ('LIKE', 'UNLIKE')
        prefix = 'LIKE' if is_like else 'FAV'
        target_id = f"{prefix}#{submission_id}"

        if action in ('LIKE', 'FAVORITE'):
            # Idempotent put
            interactions_table.put_item(Item={
                'user_id': user_id,
                'target_id': target_id,
            })
            # Increment likes_count on the post (only for LIKE)
            if is_like:
                submissions_table.update_item(
                    Key={'submission_id': submission_id},
                    UpdateExpression='SET likes_count = if_not_exists(likes_count, :zero) + :one',
                    ExpressionAttributeValues={':one': 1, ':zero': 0},
                )
                # Dispatch aggregated notification to post owner
                try:
                    post = submissions_table.get_item(Key={'submission_id': submission_id}).get('Item')
                    if post and post.get('user_id'):
                        create_social_notification(
                            target_user_id=post.get('user_id'),
                            actor_id=user_id,
                            actor_name=actor_name,
                            notif_type='LIKE',
                            submission_id=submission_id,
                            post_title=post.get('plant_name') or post.get('notes', 'Plant Post'),
                            post_image_url=post.get('image_url', ''),
                            actor_photo=actor_photo,
                        )
                except Exception as notify_err:
                    print(f"Post like notification failed: {notify_err}")
        else:
            # Delete interaction row
            interactions_table.delete_item(Key={
                'user_id': user_id,
                'target_id': target_id,
            })
            # Decrement likes_count (only for UNLIKE), floor at 0
            if is_like:
                submissions_table.update_item(
                    Key={'submission_id': submission_id},
                    UpdateExpression='SET likes_count = if_not_exists(likes_count, :zero) - :one',
                    ConditionExpression='likes_count > :zero',
                    ExpressionAttributeValues={':one': 1, ':zero': 0},
                )

        return cors_response(200, {'message': f'{action} successful'})

    except submissions_table.meta.client.exceptions.ConditionalCheckFailedException:
        # likes_count was already 0 — that's fine, just succeed silently
        return cors_response(200, {'message': 'UNLIKE successful'})
    except Exception as e:
        print(f"Interact error: {e}")
        return cors_response(500, {'error': 'Failed to process interaction'})


def get_user_interactions_handler(event, context):
    """
    GET /user/interactions
    Returns: {
      "liked": ["sub_id_1", ...],
      "favorited": ["sub_id_2", ...],
      "liked_comments": ["comment_id_1", ...]
    }
    """
    try:
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})

        response = interactions_table.query(
            KeyConditionExpression=Key('user_id').eq(user_id),
        )
        items = response.get('Items', [])

        liked = []
        favorited = []
        liked_comments = []
        for item in items:
            target_id = item['target_id']
            if target_id.startswith('LIKE#'):
                liked.append(target_id[5:])  # strip "LIKE#"
            elif target_id.startswith('FAV#'):
                favorited.append(target_id[4:])  # strip "FAV#"
            elif target_id.startswith('COMMENT_LIKE#'):
                liked_comments.append(target_id[13:])  # strip "COMMENT_LIKE#"

        return cors_response(200, {
            'liked': liked,
            'favorited': favorited,
            'liked_comments': liked_comments
        })

    except Exception as e:
        print(f"GetInteractions error: {e}")
        return cors_response(500, {'error': 'Failed to fetch interactions'})


def comment_interact_handler(event, context):
    """
    POST /comments/{comment_id}/interact
    Body: { "action": "LIKE" | "UNLIKE" }
    """
    try:
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})

        comment_id = event.get('pathParameters', {}).get('comment_id')
        body = json.loads(event.get('body', '{}'))
        action = body.get('action', '').upper()

        if not comment_id:
            return cors_response(400, {'error': 'Missing comment_id'})
        if action not in ('LIKE', 'UNLIKE'):
            return cors_response(400, {'error': 'action must be LIKE or UNLIKE'})

        actor_name = claims.get('name') or claims.get('preferred_username') or claims.get('email', 'A member')
        actor_photo = claims.get('picture')

        target_id = f"COMMENT_LIKE#{comment_id}"

        if action == 'LIKE':
            try:
                interactions_table.put_item(
                    Item={'user_id': user_id, 'target_id': target_id},
                    ConditionExpression='attribute_not_exists(user_id) AND attribute_not_exists(target_id)'
                )
                response = comments_table.update_item(
                    Key={'comment_id': comment_id},
                    UpdateExpression='SET likes_count = if_not_exists(likes_count, :zero) + :one',
                    ExpressionAttributeValues={':one': 1, ':zero': 0},
                    ReturnValues='UPDATED_NEW'
                )
                # Dispatch notification to comment author
                try:
                    comment = comments_table.get_item(Key={'comment_id': comment_id}).get('Item')
                    if comment and comment.get('user_id'):
                        create_social_notification(
                            target_user_id=comment.get('user_id'),
                            actor_id=user_id,
                            actor_name=actor_name,
                            notif_type='COMMENT_LIKE',
                            submission_id=comment.get('submission_id', ''),
                            comment_id=comment_id,
                            comment_text=comment.get('comment_text', ''),
                            actor_photo=actor_photo,
                        )
                except Exception as notify_err:
                    print(f"Comment like notification failed: {notify_err}")
            except interactions_table.meta.client.exceptions.ConditionalCheckFailedException:
                comment = comments_table.get_item(
                    Key={'comment_id': comment_id},
                    ProjectionExpression='likes_count'
                ).get('Item', {})
                return cors_response(200, {
                    'message': 'LIKE successful',
                    'likes_count': int(comment.get('likes_count', 0))
                })
        else:
            existing = interactions_table.get_item(
                Key={'user_id': user_id, 'target_id': target_id}
            ).get('Item')
            if not existing:
                comment = comments_table.get_item(
                    Key={'comment_id': comment_id},
                    ProjectionExpression='likes_count'
                ).get('Item', {})
                return cors_response(200, {
                    'message': 'UNLIKE successful',
                    'likes_count': int(comment.get('likes_count', 0))
                })

            interactions_table.delete_item(Key={'user_id': user_id, 'target_id': target_id})
            try:
                response = comments_table.update_item(
                    Key={'comment_id': comment_id},
                    UpdateExpression='SET likes_count = if_not_exists(likes_count, :zero) - :one',
                    ConditionExpression='likes_count > :zero',
                    ExpressionAttributeValues={':one': 1, ':zero': 0},
                    ReturnValues='UPDATED_NEW'
                )
            except comments_table.meta.client.exceptions.ConditionalCheckFailedException:
                return cors_response(200, {'message': 'UNLIKE successful', 'likes_count': 0})

        return cors_response(200, {
            'message': f'{action} successful',
            'likes_count': int(response['Attributes'].get('likes_count', 0))
        })
    except Exception as e:
        print(f"Comment interact error: {e}")
        return cors_response(500, {'error': 'Failed to process comment interaction'})


def tip_endorse_handler(event, context):
    """
    POST /tips/{submission_id}/endorse
    Expert/Admin-only endorsement for educational tips. This does not affect
    dataset candidate promotion.
    """
    try:
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub')
        user_role = claims.get('custom:role', 'User')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})
        if user_role not in ['Expert', 'Admin']:
            return cors_response(403, {'error': 'Only Experts and Admins can endorse tips'})

        submission_id = event.get('pathParameters', {}).get('submission_id')
        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        submission = submissions_table.get_item(Key={'submission_id': submission_id}).get('Item')
        if not submission:
            return cors_response(404, {'error': 'Tip not found'})
        if submission.get('post_type') != 'EDUCATIONAL':
            return cors_response(400, {'error': 'Only educational tips can be endorsed'})
        if submission.get('user_id') == user_id:
            return cors_response(400, {'error': 'Experts cannot endorse their own tips'})

        try:
            response = submissions_table.update_item(
                Key={'submission_id': submission_id},
                UpdateExpression=(
                    "SET expert_tip_endorsements = if_not_exists(expert_tip_endorsements, :zero) + :one, "
                    "tip_status = :verified ADD expert_tip_endorsed_by :user_set"
                ),
                ConditionExpression="attribute_not_exists(expert_tip_endorsed_by) OR NOT contains(expert_tip_endorsed_by, :uid)",
                ExpressionAttributeValues={
                    ':zero': 0,
                    ':one': 1,
                    ':verified': 'EXPERT_VERIFIED',
                    ':user_set': {user_id},
                    ':uid': user_id
                },
                ReturnValues='UPDATED_NEW'
            )
            action = 'endorsed'
        except submissions_table.meta.client.exceptions.ConditionalCheckFailedException:
            fallback_status = 'EXPERT_VERIFIED' if submission.get('tip_author_role') in ['Expert', 'Admin'] or submission.get('user_role') in ['Expert', 'Admin'] else 'COMMUNITY'
            current_count = int(submission.get('expert_tip_endorsements', 0))
            next_status = 'EXPERT_VERIFIED' if current_count > 1 else fallback_status
            response = submissions_table.update_item(
                Key={'submission_id': submission_id},
                UpdateExpression=(
                    "SET expert_tip_endorsements = expert_tip_endorsements - :one, "
                    "tip_status = :status DELETE expert_tip_endorsed_by :user_set"
                ),
                ExpressionAttributeValues={
                    ':one': 1,
                    ':status': next_status,
                    ':user_set': {user_id}
                },
                ReturnValues='UPDATED_NEW'
            )
            action = 'unendorsed'

        endorsed_by = list(response['Attributes'].get('expert_tip_endorsed_by', set()))
        return cors_response(200, {
            'message': 'Tip endorsed' if action == 'endorsed' else 'Tip endorsement removed',
            'action': action,
            'expert_tip_endorsements': int(response['Attributes'].get('expert_tip_endorsements', 0)),
            'expert_tip_endorsed_by': endorsed_by,
            'tip_status': response['Attributes'].get('tip_status')
        })
    except Exception as e:
        print(f"Tip endorse error: {e}")
        return cors_response(500, {'error': 'Failed to process tip endorsement'})


def get_user_favorites_handler(event, context):
    """
    GET /user/favorites
    Returns full post data for all posts the user has favorited.
    """
    try:
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})

        # Get all FAV# interactions for this user
        response = interactions_table.query(
            KeyConditionExpression=Key('user_id').eq(user_id) & Key('target_id').begins_with('FAV#'),
        )
        fav_items = response.get('Items', [])
        submission_ids = [item['target_id'][4:] for item in fav_items]

        if not submission_ids:
            return cors_response(200, {'submissions': []})

        # Batch-get the actual submissions (max 100 at a time for DynamoDB)
        all_posts = []
        for i in range(0, len(submission_ids), 100):
            batch = submission_ids[i:i+100]
            keys = [{'submission_id': sid} for sid in batch]
            batch_response = dynamodb.batch_get_item(
                RequestItems={SUBMISSIONS_TABLE: {'Keys': keys}}
            )
            all_posts.extend(batch_response.get('Responses', {}).get(SUBMISSIONS_TABLE, []))

        all_posts = decimal_to_number(all_posts)
        all_posts.sort(key=lambda x: x.get('timestamp', ''), reverse=True)

        return cors_response(200, {'submissions': all_posts})

    except Exception as e:
        print(f"GetFavorites error: {e}")
        return cors_response(500, {'error': 'Failed to fetch favorites'})
