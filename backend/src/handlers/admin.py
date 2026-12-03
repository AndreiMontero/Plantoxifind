import json
import os
import boto3
from boto3.dynamodb.conditions import Key, Attr
from handlers.utils import cors_response, require_role
from handlers.admin_logs import write_log
from handlers.report_events import mark_submission_reports_resolved

VERIFICATIONS_TABLE = os.environ.get('VERIFICATIONS_TABLE_NAME', 'PlanToxiFindVerificationRequests')

# Initialize DynamoDB
dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
COMMENTS_TABLE = os.environ.get('COMMENTS_TABLE', 'PlanToxiFindComments')
NOTIFICATIONS_TABLE = os.environ.get('NOTIFICATIONS_TABLE', 'PlanToxiFindNotifications')
cognito = boto3.client('cognito-idp')
USER_POOL_ID = os.environ.get('COGNITO_USER_POOL_ID')


def _require_admin(event):
    """
    Verify the caller has the 'Admin' role from their Cognito JWT.
    Returns the claims dict on success, or a cors_response error dict on failure.
    Call this at the top of every admin handler as a defense-in-depth guard.
    """
    claims, err = require_role(event, ('Admin',))
    if err:
        return err
    return claims
    return claims  # Return claims so handlers can use them if needed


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


def stats_handler(event, context):
    """
    Returns dashboard statistics using efficient COUNT queries.
    GET /admin/stats
    """
    auth = _require_admin(event)
    if isinstance(auth, dict) and auth.get('statusCode') in (401, 403):
        return auth

    try:
        table = dynamodb.Table(SUBMISSIONS_TABLE)

        statuses = ['PENDING', 'VERIFIED', 'CANDIDATE', 'REPORTED', 'REJECTED']
        counts = {}
        for status in statuses:
            resp = table.query(
                IndexName='StatusTimestampIndex',
                KeyConditionExpression=Key('status').eq(status),
                Select='COUNT',
            )
            counts[status] = resp.get('Count', 0)

        active_experts = 0
        pagination_token = None
        while True:
            kwargs = {
                'UserPoolId': USER_POOL_ID,
                'Limit': 60,
                'Filter': 'cognito:user_status = "CONFIRMED"',
            }
            if pagination_token:
                kwargs['PaginationToken'] = pagination_token
            try:
                resp = cognito.list_users(**kwargs)
                for user in resp.get('Users', []):
                    attrs = {a['Name']: a['Value'] for a in user.get('Attributes', [])}
                    if attrs.get('custom:role') == 'Expert':
                        active_experts += 1
                pagination_token = resp.get('PaginationToken')
                if not pagination_token:
                    break
            except Exception:
                break

        verified_count = 0
        resp_v = table.query(
            IndexName='StatusTimestampIndex',
            KeyConditionExpression=Key('status').eq('VERIFIED'),
            Select='COUNT',
        )
        verified_count = resp_v.get('Count', 0)

        merged_count = 0
        resp_m = table.query(
            IndexName='StatusTimestampIndex',
            KeyConditionExpression=Key('status').eq('MERGED_TO_DATASET'),
            Select='COUNT',
        )
        merged_count = resp_m.get('Count', 0)

        pending_verifications = 0
        try:
            ver_table = dynamodb.Table(VERIFICATIONS_TABLE)
            ver_resp = ver_table.scan(
                FilterExpression='#s = :p',
                ExpressionAttributeNames={'#s': 'status'},
                ExpressionAttributeValues={':p': 'PENDING'},
                Select='COUNT',
            )
            pending_verifications = ver_resp.get('Count', 0)
        except Exception:
            pass

        # Count Expert Tips (EDUCATIONAL posts)
        expert_tips_count = 0
        try:
            tips_resp = table.query(
                IndexName='TypeTimestampIndex',
                KeyConditionExpression=Key('post_type').eq('EDUCATIONAL'),
                Select='COUNT',
            )
            expert_tips_count = tips_resp.get('Count', 0)
        except Exception:
            pass

        # Count all posts with at least 1 report (matches what moderation page shows)
        reported_count = 0
        try:
            scan_kwargs = {'FilterExpression': Attr('report_count').gte(1), 'Select': 'COUNT'}
            while True:
                r = table.scan(**scan_kwargs)
                reported_count += r.get('Count', 0)
                if 'LastEvaluatedKey' not in r:
                    break
                scan_kwargs['ExclusiveStartKey'] = r['LastEvaluatedKey']
        except Exception:
            reported_count = counts.get('REPORTED', 0)

        return cors_response(200, {
            'trainingQueue': counts.get('CANDIDATE', 0),
            'flagged': counts.get('PENDING', 0),
            'totalIds': sum(counts.values()),
            'activeExperts': active_experts,
            'reported': reported_count,
            'verifiedSubmissions': verified_count,
            'datasetSamples': merged_count,
            'pendingVerifications': pending_verifications,
            'rejectedSubmissions': counts.get('REJECTED', 0),
            'expertTips': expert_tips_count,
        })
    except Exception as e:
        print(f"Error getting stats: {e}")
        return cors_response(500, {'error': 'Failed to get stats'})


def delete_submission_handler(event, context):
    """
    Deletes a submission (admin or post owner).
    DELETE /submit/{submission_id}
    """
    claims, err = require_role(event, ('Admin',))
    caller_role = claims.get('custom:role', '')
    caller_sub = claims.get('sub')

    if not caller_sub:
        return cors_response(401, {'error': 'Authentication required'})

    try:
        submission_id = event.get('pathParameters', {}).get('submission_id')

        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)

        # Fetch the submission to check ownership
        item_response = submissions_table.get_item(Key={'submission_id': submission_id})
        item = item_response.get('Item')

        if not item:
            return cors_response(404, {'error': 'Submission not found'})

        # Allow deletion if caller is Admin or the post owner
        is_admin = caller_role == 'Admin'
        is_owner = item.get('user_id') == caller_sub

        if not is_admin and not is_owner:
            return cors_response(403, {'error': 'Only the post owner or an admin can delete this submission'})

        _delete_flagged_notifications_for_submission(submission_id)

        submissions_table.delete_item(Key={'submission_id': submission_id})

        # Also delete all associated comments
        comments_table = dynamodb.Table(COMMENTS_TABLE)
        response = comments_table.query(
            IndexName='SubmissionCommentsIndex',
            KeyConditionExpression=Key('submission_id').eq(submission_id)
        )

        for comment in response.get('Items', []):
            comments_table.delete_item(Key={'comment_id': comment['comment_id']})

        return cors_response(200, {
            'message': 'Submission and associated comments deleted',
            'submission_id': submission_id
        })
    except Exception as e:
        print(f"Error deleting submission: {e}")
        return cors_response(500, {'error': 'Failed to delete submission'})


def dismiss_submission_handler(event, context):
    """
    Dismisses all reports for a submission and restores its status to VERIFIED.
    POST /admin/reports/dismiss/{submission_id}
    """
    auth = _require_admin(event)
    if isinstance(auth, dict) and auth.get('statusCode') in (401, 403):
        return auth

    try:
        submission_id = event.get('pathParameters', {}).get('submission_id')

        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)
        admin_id = auth.get('sub', 'unknown') if isinstance(auth, dict) else 'unknown'
        mark_submission_reports_resolved(
            submission_id=submission_id,
            resolution_action='DISMISSED',
            resolved_by=admin_id,
        )

        submissions_table.update_item(
            Key={'submission_id': submission_id},
            UpdateExpression="SET #status = :v REMOVE reports, report_count, reporter_ids",
            ExpressionAttributeNames={'#status': 'status'},
            ExpressionAttributeValues={':v': 'VERIFIED'}
        )

        write_log(admin_id, auth.get('email', '') if isinstance(auth, dict) else '',
                  'REPORT_DISMISSED', 'SUBMISSION', submission_id, {})

        return cors_response(200, {
            'message': 'Reports dismissed and submission status restored',
            'submission_id': submission_id
        })
    except Exception as e:
        print(f"Error dismissing reports: {e}")
        return cors_response(500, {'error': 'Failed to dismiss reports'})


def delete_comment_handler(event, context):
    """
    Deletes a comment (admin only).
    DELETE /admin/comments/{comment_id}
    """
    auth = _require_admin(event)
    if isinstance(auth, dict) and auth.get('statusCode') in (401, 403):
        return auth

    try:
        comment_id = event.get('pathParameters', {}).get('comment_id')

        if not comment_id:
            return cors_response(400, {'error': 'Missing comment_id'})

        comments_table = dynamodb.Table(COMMENTS_TABLE)
        comments_table.delete_item(Key={'comment_id': comment_id})

        return cors_response(200, {
            'message': 'Comment deleted',
            'comment_id': comment_id
        })
    except Exception as e:
        print(f"Error deleting comment: {e}")
        return cors_response(500, {'error': 'Failed to delete comment'})


def dismiss_comment_reports_handler(event, context):
    """
    Clears report metadata from a comment without deleting the comment.
    POST /admin/comments/{comment_id}/reports/dismiss
    """
    auth = _require_admin(event)
    if isinstance(auth, dict) and auth.get('statusCode') in (401, 403):
        return auth

    try:
        comment_id = event.get('pathParameters', {}).get('comment_id')
        if not comment_id:
            return cors_response(400, {'error': 'Missing comment_id'})

        comments_table = dynamodb.Table(COMMENTS_TABLE)
        comments_table.update_item(
            Key={'comment_id': comment_id},
            UpdateExpression="REMOVE reports, report_count, reporter_ids, moderation_status"
        )

        return cors_response(200, {
            'message': 'Comment reports dismissed',
            'comment_id': comment_id
        })
    except Exception as e:
        print(f"Error dismissing comment reports: {e}")
        return cors_response(500, {'error': 'Failed to dismiss comment reports'})
