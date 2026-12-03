import json
import boto3
import os
from datetime import datetime, timezone
from boto3.dynamodb.conditions import Key, Attr
from handlers.utils import cors_response, require_role
from handlers.notifications import create_social_notification
from handlers.plants import get_gbif_botanical_authority, resolve_catalog_species

dynamodb = boto3.resource('dynamodb')
s3_client = boto3.client('s3')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
COMMENTS_TABLE = os.environ.get('COMMENTS_TABLE', 'PlanToxiFindComments')
UPLOAD_BUCKET = os.environ.get('UPLOAD_BUCKET', '')

def _run_autonomous_dataset_pipeline(submission_id, post, candidate_label):
    """
    Autonomous Retraining Dataset Ingestion Pipeline:
    When 5 expert approvals are reached, the system executes:
    1. GBIF Taxonomy API: Confirms official accepted binomial name and family.
    2. S3 Image Verification: Confirms candidate image exists in upload bucket.
    3. If verified -> Auto-copies image to dataset/{scientific_name}/{submission_id}.jpg in S3, marks MERGED_TO_DATASET.
    4. If failed -> Flags to DATASET_REJECTED with reason so dataset integrity is protected.
    """
    table = dynamodb.Table(SUBMISSIONS_TABLE)
    resolved = resolve_catalog_species(candidate_label)
    clean_label = resolved.get('canonical_name') or candidate_label.replace('_', ' ').strip()
    safe_name = resolved.get('target_folder') or clean_label.replace(' ', '_')
    is_existing = resolved.get('is_existing_class', False)
    c_type = resolved.get('candidate_type', 'EXPANSION')
    
    # Gate 1: GBIF Taxonomy Verification
    gbif_info = get_gbif_botanical_authority(clean_label)
    
    # Verify source image exists in S3
    source_key = None
    for candidate_key in [f"submissions/{submission_id}.jpg", f"{submission_id}.jpg", f"submissions/{submission_id}_0.jpg"]:
        try:
            s3_client.head_object(Bucket=UPLOAD_BUCKET, Key=candidate_key)
            source_key = candidate_key
            break
        except Exception:
            pass
    
    now_iso = datetime.now(timezone.utc).isoformat()
    
    is_gbif_valid = gbif_info is not None and gbif_info.get('taxonomic_status') in ('ACCEPTED', 'SYNONYM')
    
    if is_gbif_valid and source_key:
        # Taxonomy & source file verified -> Auto-merge to S3 dataset folder
        dest_key = f"dataset/{safe_name}/{submission_id}.jpg"
        try:
            s3_client.copy_object(
                Bucket=UPLOAD_BUCKET,
                CopySource={'Bucket': UPLOAD_BUCKET, 'Key': source_key},
                Key=dest_key
            )
            table.update_item(
                Key={'submission_id': submission_id},
                UpdateExpression=(
                    "SET #s = :status, is_in_training_batch = :batch, "
                    "dataset_folder = :folder, dataset_key = :key, "
                    "is_existing_class = :is_exist, candidate_type = :c_type, "
                    "canonical_scientific_name = :canon, "
                    "auto_verified = :auto_v, auto_verification_details = :details"
                ),
                ExpressionAttributeNames={'#s': 'status'},
                ExpressionAttributeValues={
                    ':status': 'MERGED_TO_DATASET',
                    ':batch': True,
                    ':folder': safe_name,
                    ':key': dest_key,
                    ':is_exist': is_existing,
                    ':c_type': c_type,
                    ':canon': clean_label,
                    ':auto_v': True,
                    ':details': {
                        'gbif': gbif_info,
                        'merged_at': now_iso,
                        'pipeline': 'AUTONOMOUS_EXPERT_GBIF_GATE'
                    }
                }
            )
            print(f"[Auto-Dataset Pipeline] Successfully merged {submission_id} into dataset/{safe_name}/")
            return 'MERGED_TO_DATASET'
        except Exception as copy_err:
            print(f"[Auto-Dataset Pipeline] S3 copy failed: {copy_err}")
    else:
        rejection_reasons = []
        if not is_gbif_valid:
            rejection_reasons.append("GBIF taxonomy unverified or low confidence")
        if not source_key:
            rejection_reasons.append("Source image could not be located in storage")
        
        full_reason = "; ".join(rejection_reasons)
        table.update_item(
            Key={'submission_id': submission_id},
            UpdateExpression="SET #s = :status, dataset_rejection_reason = :reason, is_in_training_batch = :batch",
            ExpressionAttributeNames={'#s': 'status'},
            ExpressionAttributeValues={
                ':status': 'DATASET_REJECTED',
                ':reason': full_reason,
                ':batch': False
            }
        )
        print(f"[Auto-Dataset Pipeline] Rejected {submission_id}: {full_reason}")
        return 'DATASET_REJECTED'
    return 'CANDIDATE'

def get_candidates_handler(event, context):
    """
    Retrieves all submissions with status='CANDIDATE' for the Verification Tab.
    Returns vote counts so the UI can display them.
    GET /expert/verification/candidates
    """
    _, err = require_role(event, ('Expert', 'Admin'))
    if err:
        return err
    try:
        table = dynamodb.Table(SUBMISSIONS_TABLE)
        
        response = table.scan(
            FilterExpression=Attr('status').eq('CANDIDATE')
        )
        
        # Convert voter sets to lists for JSON serialization
        items = response.get('Items', [])
        for item in items:
            if 'verification_voters' in item:
                item['verification_voters'] = list(item['verification_voters'])
        
        return cors_response(200, {'candidates': items})
    except Exception as e:
        print(f"Error getting candidates: {e}")
        return cors_response(500, {'error': 'Failed to get candidates'})

def approve_candidate_handler(event, context):
    """
    Casts an APPROVE vote on a candidate. Post stays as CANDIDATE.
    Each expert can only vote once per submission.
    POST /expert/verification/approve
    Body: { "submission_id": "..." }
    """
    claims, err = require_role(event, ('Expert', 'Admin'))
    if err:
        return err
    try:
        expert_id = claims['sub']

        body = json.loads(event.get('body', '{}'))
        submission_id = body.get('submission_id')

        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        table = dynamodb.Table(SUBMISSIONS_TABLE)
        
        # Atomically increment approval count and add expert to voters set
        # ConditionExpression prevents double-voting
        try:
            response = table.update_item(
                Key={'submission_id': submission_id},
                UpdateExpression=(
                    "SET verification_approvals = if_not_exists(verification_approvals, :zero) + :inc "
                    "ADD verification_voters :voter_set"
                ),
                ConditionExpression=(
                    "attribute_not_exists(verification_voters) OR "
                    "NOT contains(verification_voters, :expert_id)"
                ),
                ExpressionAttributeValues={
                    ':zero': 0,
                    ':inc': 1,
                    ':voter_set': {expert_id},
                    ':expert_id': expert_id,
                },
                ReturnValues="UPDATED_NEW"
            )
            
            new_approvals = int(response['Attributes'].get('verification_approvals', 0))
            voters = list(response['Attributes'].get('verification_voters', set()))
            
            # Dispatch notification to post owner
            post = None
            try:
                post = table.get_item(Key={'submission_id': submission_id}).get('Item')
                if post and post.get('user_id'):
                    expert_name = claims.get('name') or claims.get('preferred_username') or claims.get('email', 'An Expert')
                    expert_photo = claims.get('picture')
                    user_role = claims.get('custom:role', 'Expert')
                    create_social_notification(
                        target_user_id=post.get('user_id'),
                        actor_id=expert_id,
                        actor_name=expert_name,
                        notif_type='EXPERT_VERIFIED',
                        submission_id=submission_id,
                        post_title=post.get('plant_name') or post.get('notes', 'Plant Submission'),
                        post_image_url=post.get('image_url', ''),
                        actor_photo=expert_photo,
                        expert_role=user_role,
                        verified_label=post.get('plant_name', ''),
                    )
            except Exception as notify_err:
                print(f"Expert verified notification error: {notify_err}")

            # Autonomous Trigger: Once 5 approvals are reached, run GBIF Taxonomy Gate
            auto_status = None
            if new_approvals >= 5 and post:
                candidate_label = (post.get('candidate_label') or 
                                   post.get('final_label') or 
                                   post.get('plant_name') or 
                                   post.get('proposed_label'))
                if candidate_label and candidate_label != 'Unknown':
                    auto_status = _run_autonomous_dataset_pipeline(submission_id, post, candidate_label)

            return cors_response(200, {
                'message': 'Vote recorded: Approved',
                'verification_approvals': new_approvals,
                'verification_voters': voters,
                'auto_status': auto_status
            })
        except dynamodb.meta.client.exceptions.ConditionalCheckFailedException:
            return cors_response(409, {'error': 'You have already voted on this submission'})

    except Exception as e:
        print(f"Error approving candidate: {e}")
        return cors_response(500, {'error': 'Failed to approve candidate'})

def reject_candidate_handler(event, context):
    """
    Casts a REJECT vote on a candidate. Post stays as CANDIDATE.
    Each expert can only vote once per submission.
    POST /expert/verification/reject
    Body: { "submission_id": "..." }
    """
    claims, err = require_role(event, ('Expert', 'Admin'))
    if err:
        return err
    try:
        expert_id = claims['sub']

        body = json.loads(event.get('body', '{}'))
        submission_id = body.get('submission_id')

        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        table = dynamodb.Table(SUBMISSIONS_TABLE)
        
        # Atomically increment rejection count and add expert to voters set
        try:
            response = table.update_item(
                Key={'submission_id': submission_id},
                UpdateExpression=(
                    "SET verification_rejections = if_not_exists(verification_rejections, :zero) + :inc "
                    "ADD verification_voters :voter_set"
                ),
                ConditionExpression=(
                    "attribute_not_exists(verification_voters) OR "
                    "NOT contains(verification_voters, :expert_id)"
                ),
                ExpressionAttributeValues={
                    ':zero': 0,
                    ':inc': 1,
                    ':voter_set': {expert_id},
                    ':expert_id': expert_id,
                },
                ReturnValues="UPDATED_NEW"
            )
            
            new_rejections = int(response['Attributes'].get('verification_rejections', 0))
            voters = list(response['Attributes'].get('verification_voters', set()))

            # Autonomous Trigger: Once 5 rejections are reached, auto-trash the candidate
            auto_status = None
            if new_rejections >= 5:
                table.update_item(
                    Key={'submission_id': submission_id},
                    UpdateExpression="SET #s = :status, dataset_rejection_reason = :reason, is_in_training_batch = :batch",
                    ExpressionAttributeNames={'#s': 'status'},
                    ExpressionAttributeValues={
                        ':status': 'DATASET_REJECTED',
                        ':reason': 'Expert consensus reached 5 rejection votes.',
                        ':batch': False
                    }
                )
                auto_status = 'DATASET_REJECTED'
                print(f"[Auto-Dataset Pipeline] Candidate {submission_id} trashed after reaching 5 rejections.")

            return cors_response(200, {
                'message': 'Vote recorded: Rejected',
                'verification_rejections': new_rejections,
                'verification_voters': voters,
                'auto_status': auto_status
            })
        except dynamodb.meta.client.exceptions.ConditionalCheckFailedException:
            return cors_response(409, {'error': 'You have already voted on this submission'})

    except Exception as e:
        print(f"Error rejecting candidate: {e}")
        return cors_response(500, {'error': 'Failed to reject candidate'})
