import json
import boto3
import os
import uuid
import time
from boto3.dynamodb.conditions import Key
from handlers.utils import decimal_to_number, cors_response, contains_banned_keyword
from handlers.notifications import create_social_notification
from handlers.plants import resolve_catalog_species

# Initialize DynamoDB
dynamodb = boto3.resource('dynamodb')
COMMENTS_TABLE = os.environ.get('COMMENTS_TABLE', 'PlanToxiFindComments')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
PLANTS_TABLE = os.environ.get('PLANTS_TABLE', 'PlanToxiFindPlants')
plants_table = dynamodb.Table(PLANTS_TABLE)
ENDORSEMENT_CONSENSUS_THRESHOLD = 1

def add_comment_handler(event, context):
    """
    Adds a community discussion comment or expert identification opinion.
    POST /comments
    Authenticated users may comment. Only Experts/Admins may attach proposed labels.
    """
    try:
        # Extract user info from Cognito claims (provided by API Gateway authorizer)
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub', '')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})

        user_role = claims.get('custom:role', 'User')
        is_expert = user_role in ['Expert', 'Admin']

        # Securely get author name and photo from claims instead of trusting request body
        author_name = claims.get('name') or claims.get('preferred_username') or claims.get('email', 'Community Member')
        expert_photo = claims.get('picture')

        body = json.loads(event.get('body', '{}'))
        submission_id = body.get('submission_id')
        comment_text = (body.get('comment_text') or '').strip()

        if not submission_id or not comment_text:
            return cors_response(400, {'error': 'Missing required fields'})

        proposed_label = (body.get('proposed_label') or '').strip()
        if not is_expert:
            proposed_label = ''

        requested_type = (body.get('comment_type') or '').upper()
        if is_expert and (requested_type == 'EXPERT_OPINION' or proposed_label):
            comment_type = 'EXPERT_OPINION'
        else:
            comment_type = 'COMMUNITY'

        has_banned_word = contains_banned_keyword(comment_text) or (proposed_label and contains_banned_keyword(proposed_label))

        comment_id = str(uuid.uuid4())
        timestamp = str(int(time.time()))

        table = dynamodb.Table(COMMENTS_TABLE)
        item = {
            'comment_id': comment_id,
            'submission_id': submission_id,
            'user_id': user_id,
            'expert_name': author_name,
            'expert_photo': expert_photo,
            'expert_role': user_role,
            'comment_type': comment_type,
            'comment_text': comment_text,
            'endorsements': 0,
            'likes_count': 0,
            'timestamp': timestamp
        }

        if has_banned_word:
            item['is_flagged'] = True
            item['hidden'] = True
            item['flag_reason'] = 'BANNED_KEYWORD'

        if proposed_label:
            item['proposed_label'] = proposed_label
            # Auto-funnel: set candidate label on submission for future dataset training
            # Supports BOTH augmenting existing classes AND expanding to brand new species
            try:
                submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)
                resolved = resolve_catalog_species(proposed_label)
                submissions_table.update_item(
                    Key={'submission_id': submission_id},
                    UpdateExpression="SET candidate_label = :lbl, is_existing_class = :is_exist, candidate_type = :c_type, canonical_scientific_name = :canon, target_dataset_folder = :folder",
                    ExpressionAttributeValues={
                        ':lbl': proposed_label,
                        ':is_exist': resolved['is_existing_class'],
                        ':c_type': resolved['candidate_type'],
                        ':canon': resolved['canonical_name'],
                        ':folder': resolved['target_folder']
                    }
                )
            except Exception as e:
                print(f"Auto-funnel candidate update warning: {e}")
        
        table.put_item(Item=item)

        # Dispatch notification to post owner only if not flagged
        if not has_banned_word:
            try:
                submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)
                post = submissions_table.get_item(Key={'submission_id': submission_id}).get('Item')
                if post and post.get('user_id'):
                    notif_type = 'EXPERT_OPINION' if comment_type == 'EXPERT_OPINION' else 'COMMENT'
                    create_social_notification(
                        target_user_id=post.get('user_id'),
                        actor_id=user_id,
                        actor_name=author_name,
                        notif_type=notif_type,
                        submission_id=submission_id,
                        post_title=post.get('plant_name') or post.get('notes', 'Plant Post'),
                        post_image_url=post.get('image_url', ''),
                        actor_photo=expert_photo,
                        comment_text=comment_text,
                        comment_id=comment_id,
                        expert_role=user_role,
                        verified_label=proposed_label if proposed_label else None,
                    )
            except Exception as notify_err:
                print(f"Comment notification error: {notify_err}")

        return cors_response(200, {
            'message': 'Comment submitted for review' if has_banned_word else 'Comment added',
            'comment_id': comment_id
        })
    except Exception as e:
        print(e)
        return cors_response(500, {'error': 'Failed to add comment'})

def get_comments_handler(event, context):
    """
    Retrieves all comments for a submission.
    GET /comments/{submission_id}
    """
    try:
        submission_id = event.get('pathParameters', {}).get('submission_id')
        
        table = dynamodb.Table(COMMENTS_TABLE)
        response = table.query(
            IndexName='SubmissionCommentsIndex',
            KeyConditionExpression=Key('submission_id').eq(submission_id)
        )
        
        # Convert Decimal types and filter out hidden/flagged comments
        comments = decimal_to_number(response.get('Items', []))
        comments = [c for c in comments if not c.get('hidden', False) and not c.get('is_flagged', False)]
        
        return cors_response(200, {'comments': comments})
    except Exception as e:
        print(e)
        return cors_response(500, {'error': 'Failed to fetch comments'})

def endorse_comment_handler(event, context):
    """
    Toggles endorsement on a comment. If not yet endorsed, adds endorsement.
    If already endorsed, removes it (unendorse).
    If the demo endorsement threshold is met after endorsing, promotes submission to CANDIDATE.
    POST /comments/endorse
    Body: { "comment_id": "...", "submission_id": "..." }
    """
    try:
        # Get endorsing user's ID from Cognito claims
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub', '')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})
        user_role = claims.get('custom:role', 'User')
        if user_role not in ['Expert', 'Admin']:
            return cors_response(403, {'error': 'Only Experts and Admins can endorse identification opinions'})

        body = json.loads(event.get('body', '{}'))
        comment_id = body.get('comment_id')
        submission_id = body.get('submission_id')
        if not comment_id or not submission_id:
            return cors_response(400, {'error': 'Missing required fields'})

        comments_table = dynamodb.Table(COMMENTS_TABLE)

        existing_comment = comments_table.get_item(Key={'comment_id': comment_id}).get('Item')
        if not existing_comment:
            return cors_response(404, {'error': 'Comment not found'})
        if existing_comment.get('submission_id') != submission_id:
            return cors_response(400, {'error': 'Comment does not belong to this submission'})
        if existing_comment.get('user_id') == user_id:
            return cors_response(400, {'error': 'Experts cannot endorse their own opinions'})
        if existing_comment.get('comment_type', 'EXPERT_OPINION') != 'EXPERT_OPINION':
            return cors_response(400, {'error': 'Only expert identification opinions can be endorsed'})
        if not existing_comment.get('proposed_label'):
            return cors_response(400, {'error': 'Only comments with a proposed label can be endorsed'})
        
        # Try to endorse (add user to set, increment count)
        try:
            response = comments_table.update_item(
                Key={'comment_id': comment_id},
                UpdateExpression="SET endorsements = endorsements + :val ADD endorsed_by :user_set",
                ConditionExpression="attribute_not_exists(endorsed_by) OR NOT contains(endorsed_by, :uid)",
                ExpressionAttributeValues={
                    ':val': 1,
                    ':user_set': {user_id},
                    ':uid': user_id
                },
                ReturnValues="UPDATED_NEW"
            )
            action = 'endorsed'
        except dynamodb.meta.client.exceptions.ConditionalCheckFailedException:
            # User already endorsed — unendorse (remove from set, decrement count)
            response = comments_table.update_item(
                Key={'comment_id': comment_id},
                UpdateExpression="SET endorsements = endorsements - :val DELETE endorsed_by :user_set",
                ExpressionAttributeValues={
                    ':val': 1,
                    ':user_set': {user_id}
                },
                ReturnValues="UPDATED_NEW"
            )
            action = 'unendorsed'
        
        new_count = int(response['Attributes'].get('endorsements', 0))
        endorsed_by = list(response['Attributes'].get('endorsed_by', set()))

        # Dispatch endorsement notification to comment author if endorsed
        if action == 'endorsed':
            try:
                if existing_comment and existing_comment.get('user_id'):
                    endorser_name = claims.get('name') or claims.get('preferred_username') or claims.get('email', 'An Expert')
                    expert_photo = claims.get('picture')
                    create_social_notification(
                        target_user_id=existing_comment.get('user_id'),
                        actor_id=user_id,
                        actor_name=endorser_name,
                        notif_type='ENDORSEMENT',
                        submission_id=submission_id,
                        comment_id=comment_id,
                        comment_text=existing_comment.get('comment_text', ''),
                        actor_photo=expert_photo,
                        expert_role=user_role,
                        verified_label=existing_comment.get('proposed_label', ''),
                    )
            except Exception as notify_err:
                print(f"Endorse notification error: {notify_err}")
        
        # Consensus Engine — recalculate winner every time threshold is met
        if action == 'endorsed' and new_count >= ENDORSEMENT_CONSENSUS_THRESHOLD:
            all_comments = comments_table.query(
                IndexName='SubmissionCommentsIndex',
                KeyConditionExpression=Key('submission_id').eq(submission_id)
            ).get('Items', [])
            
            # Find the comment with the highest endorsement count
            # Tie-breaker: most recent timestamp wins
            winner = max(
                all_comments,
                key=lambda c: (
                    int(c.get('endorsements', 0)),
                    c.get('timestamp', '0')
                )
            )
            
            winning_label = winner.get('proposed_label', winner.get('comment_text', ''))
            winning_endorsements = int(winner.get('endorsements', 0))
            winning_comment_id = winner.get('comment_id', '')
            
            # Only promote/update if the winner actually meets the threshold
            if winning_endorsements >= ENDORSEMENT_CONSENSUS_THRESHOLD:
                submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)
                submission = submissions_table.get_item(
                    Key={'submission_id': submission_id},
                    ProjectionExpression='consensus_comment_id, consensus_endorsements'
                ).get('Item', {})
                current_consensus_comment_id = submission.get('consensus_comment_id')
                current_consensus_endorsements = int(submission.get('consensus_endorsements', 0))
                if current_consensus_comment_id:
                    current_consensus = next(
                        (
                            c for c in all_comments
                            if c.get('comment_id') == current_consensus_comment_id
                        ),
                        None
                    )
                    if current_consensus is not None:
                        current_consensus_endorsements = int(
                            current_consensus.get('endorsements', 0)
                        )

                should_update_consensus = (
                    not current_consensus_comment_id or
                    winning_comment_id == current_consensus_comment_id or
                    winning_endorsements > current_consensus_endorsements
                )

                if not should_update_consensus:
                    return cors_response(200, {
                        'message': 'Comment endorsed — current consensus remains unchanged',
                        'endorsements': new_count,
                        'endorsed_by': endorsed_by,
                        'action': action,
                        'consensus_unchanged': True
                    })

                # Cross-reference winning_label against the documented Philippine botanical catalog baseline
                resolved = resolve_catalog_species(winning_label)

                submissions_table.update_item(
                    Key={'submission_id': submission_id},
                    UpdateExpression=(
                        "set #s = :status, final_label = :label, "
                        "consensus_comment_id = :comment_id, "
                        "consensus_endorsements = :endorsements, "
                        "is_existing_class = :is_exist, "
                        "candidate_type = :c_type, "
                        "canonical_scientific_name = :canon, "
                        "target_dataset_folder = :folder, "
                        "verification_approvals = :endorsements"
                    ),
                    ExpressionAttributeNames={'#s': 'status'},
                    ExpressionAttributeValues={
                        ':status': 'CANDIDATE',
                        ':label': winning_label,
                        ':comment_id': winning_comment_id,
                        ':endorsements': winning_endorsements,
                        ':is_exist': resolved['is_existing_class'],
                        ':c_type': resolved['candidate_type'],
                        ':canon': resolved['canonical_name'],
                        ':folder': resolved['target_folder']
                    }
                )
                
                return cors_response(200, {
                    'message': f'Endorsed — consensus label is now "{winning_label}"',
                    'endorsements': new_count,
                    'endorsed_by': endorsed_by,
                    'action': action,
                    'consensus_label': winning_label,
                    'consensus_comment_id': winning_comment_id,
                    'consensus_endorsements': winning_endorsements
                })

        return cors_response(200, {
            'message': 'Comment endorsed' if action == 'endorsed' else 'Endorsement removed',
            'endorsements': new_count,
            'endorsed_by': endorsed_by,
            'action': action
        })
    except Exception as e:
        print(e)
        return cors_response(500, {'error': 'Failed to process endorsement'})


def report_comment_handler(event, context):
    """
    Reports a comment for admin moderation.
    POST /comment/{comment_id}/report
    Body: { "reason": "..." }
    """
    try:
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        reporter_id = claims.get('sub', '')
        if not reporter_id:
            return cors_response(401, {'error': 'Authentication required'})

        comment_id = event.get('pathParameters', {}).get('comment_id')
        body = json.loads(event.get('body', '{}'))
        reason = (body.get('reason') or 'Something else').strip()
        if not comment_id:
            return cors_response(400, {'error': 'Missing comment_id'})

        report_id = str(uuid.uuid4())
        timestamp = str(int(time.time()))
        report_data = {
            'report_id': report_id,
            'target_type': 'COMMENT',
            'comment_id': comment_id,
            'reporter_id': reporter_id,
            'reason': reason,
            'timestamp': timestamp
        }

        comments_table = dynamodb.Table(COMMENTS_TABLE)
        try:
            response = comments_table.update_item(
                Key={'comment_id': comment_id},
                UpdateExpression=(
                    "SET reports = list_append(if_not_exists(reports, :empty_list), :report), "
                    "report_count = if_not_exists(report_count, :zero) + :one, "
                    "moderation_status = :reported"
                ),
                ConditionExpression="attribute_not_exists(reporter_ids) OR NOT contains(reporter_ids, :reporter_id)",
                ExpressionAttributeValues={
                    ':empty_list': [],
                    ':report': [report_data],
                    ':zero': 0,
                    ':one': 1,
                    ':reported': 'REPORTED',
                    ':reporter_id': reporter_id
                },
                ReturnValues="UPDATED_NEW"
            )
        except comments_table.meta.client.exceptions.ConditionalCheckFailedException:
            return cors_response(409, {'error': 'You have already reported this comment'})

        comments_table.update_item(
            Key={'comment_id': comment_id},
            UpdateExpression="ADD reporter_ids :reporter_set",
            ExpressionAttributeValues={':reporter_set': {reporter_id}}
        )

        return cors_response(200, {
            'message': 'Comment reported',
            'report_id': report_id,
            'report_count': int(response['Attributes'].get('report_count', 1))
        })
    except Exception as e:
        print(e)
        return cors_response(500, {'error': 'Failed to report comment'})
