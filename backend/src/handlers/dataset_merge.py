import json
import re
import boto3
import os
from boto3.dynamodb.conditions import Attr
from handlers.utils import cors_response, require_role
from handlers.admin_logs import write_log
from handlers.plants import resolve_catalog_species

dynamodb = boto3.resource('dynamodb')
s3_client = boto3.client('s3')

SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
UPLOAD_BUCKET = os.environ.get('UPLOAD_BUCKET', '')

_SAFE_NAME_RE = re.compile(r'^[A-Za-z0-9 _\-]+$')


def _require_admin(event):
    return require_role(event, ('Admin',))


def get_pending_handler(event, context):
    """
    Returns all CANDIDATE submissions (with expert votes) for admin review.
    GET /admin/dataset/pending
    """
    _, err = _require_admin(event)
    if err:
        return err
    try:
        table = dynamodb.Table(SUBMISSIONS_TABLE)
        response = table.scan(
            FilterExpression=Attr('status').eq('CANDIDATE')
        )
        items = response.get('Items', [])
        
        # Convert DynamoDB sets to lists for JSON serialization and enrich with catalog resolution
        active_pending = []
        for item in items:
            if 'verification_voters' in item:
                item['verification_voters'] = list(item['verification_voters'])
            
            # Resolve against Philippine botanical catalog baseline & model classes
            label = item.get('final_label') or item.get('candidate_label')
            if label:
                resolved = resolve_catalog_species(label)
                item['is_existing_class'] = resolved['is_existing_class']
                item['candidate_type'] = resolved['candidate_type']
                item['canonical_scientific_name'] = resolved['canonical_name']
                item['target_dataset_folder'] = resolved['target_folder']
                if not item.get('expert_review'):
                    item['expert_review'] = {}
                item['expert_review']['scientific_name'] = resolved['canonical_name']
                item['expert_review']['common_name'] = resolved.get('common_name') or label

            # Auto-sweep: If candidate reached 5 approvals, trigger autonomous GBIF pipeline
            approvals = int(item.get('verification_approvals', 0))
            if approvals >= 5 and item.get('status') == 'CANDIDATE':
                sub_id = item.get('submission_id')
                try:
                    from handlers.verification import _run_autonomous_dataset_pipeline
                    new_status = _run_autonomous_dataset_pipeline(sub_id, item, label)
                    if new_status == 'MERGED_TO_DATASET':
                        continue  # Successfully merged to dataset folder, exclude from pending
                except Exception as auto_err:
                    print(f"Auto-sweep pipeline warning for {sub_id}: {auto_err}")

            active_pending.append(item)
        
        return cors_response(200, {'items': active_pending})
    except Exception as e:
        print(f"Error fetching pending dataset items: {e}")
        return cors_response(500, {'error': 'Failed to fetch pending items'})


def merge_handler(event, context):
    """
    Merges an expert-approved submission into the S3 dataset folder.
    Copies the image to dataset/{scientific_name}/{submission_id}.jpg
    POST /admin/dataset/merge
    Body: { "submission_id": "...", "scientific_name": "..." }
    """
    claims, err = _require_admin(event)
    if err:
        return err
    try:
        body = json.loads(event.get('body', '{}'))
        submission_id = body.get('submission_id')
        scientific_name = body.get('scientific_name', '').strip()

        if not submission_id or not scientific_name:
            return cors_response(400, {'error': 'Missing submission_id or scientific_name'})

        # Validate scientific_name — only letters, digits, spaces, underscores, hyphens
        if not _SAFE_NAME_RE.match(scientific_name) or len(scientific_name) > 128:
            return cors_response(400, {'error': 'Invalid scientific_name format'})

        safe_name = scientific_name.replace(' ', '_')

        table = dynamodb.Table(SUBMISSIONS_TABLE)

        # Fetch the submission to get the image URL/key
        response = table.get_item(Key={'submission_id': submission_id})
        item = response.get('Item')

        if not item:
            return cors_response(404, {'error': 'Submission not found'})

        if item.get('status') not in ('CANDIDATE', 'EXPERT_APPROVED'):
            return cors_response(400, {'error': f"Submission status is '{item.get('status')}', expected 'CANDIDATE' or 'EXPERT_APPROVED'"})

        # Determine the source S3 key (images stored under submissions/ or root)
        source_key = f"submissions/{submission_id}.jpg"
        for candidate_key in [f"submissions/{submission_id}.jpg", f"{submission_id}.jpg", f"submissions/{submission_id}_0.jpg"]:
            try:
                s3_client.head_object(Bucket=UPLOAD_BUCKET, Key=candidate_key)
                source_key = candidate_key
                break
            except Exception:
                pass

        dest_key = f"dataset/{safe_name}/{submission_id}.jpg"

        # Copy image to dataset folder
        try:
            s3_client.copy_object(
                Bucket=UPLOAD_BUCKET,
                CopySource={'Bucket': UPLOAD_BUCKET, 'Key': source_key},
                Key=dest_key
            )
        except Exception as s3_err:
            print(f"S3 copy error: {s3_err}")
            return cors_response(500, {'error': 'Failed to copy image to dataset folder'})

        # Update DynamoDB record
        table.update_item(
            Key={'submission_id': submission_id},
            UpdateExpression="set #s = :status, is_in_training_batch = :batch, dataset_folder = :folder, dataset_key = :key",
            ExpressionAttributeNames={'#s': 'status'},
            ExpressionAttributeValues={
                ':status': 'MERGED_TO_DATASET',
                ':batch': True,
                ':folder': safe_name,
                ':key': dest_key
            }
        )

        admin_id = claims.get('sub', 'unknown')
        admin_email = claims.get('email', '')
        write_log(admin_id, admin_email, 'DATASET_MERGED', 'SUBMISSION', submission_id,
                  {'scientific_name': scientific_name, 'dataset_key': dest_key})

        return cors_response(200, {
            'message': f'Image merged to dataset/{safe_name}/',
            'dataset_key': dest_key
        })
    except Exception as e:
        print(f"Error merging to dataset: {e}")
        return cors_response(500, {'error': 'Failed to merge to dataset'})


def reject_handler(event, context):
    """
    Rejects an expert-approved submission from being added to the dataset.
    POST /admin/dataset/reject
    Body: { "submission_id": "..." }
    """
    _, err = _require_admin(event)
    if err:
        return err
    try:
        body = json.loads(event.get('body', '{}'))
        submission_id = body.get('submission_id')

        if not submission_id:
            return cors_response(400, {'error': 'Missing submission_id'})

        table = dynamodb.Table(SUBMISSIONS_TABLE)

        table.update_item(
            Key={'submission_id': submission_id},
            UpdateExpression="set #s = :status",
            ExpressionAttributeNames={'#s': 'status'},
            ExpressionAttributeValues={
                ':status': 'DATASET_REJECTED'
            }
        )

        claims, _ = _require_admin(event)
        write_log(claims.get('sub', 'unknown'), claims.get('email', ''),
                  'DATASET_REJECTED', 'SUBMISSION', submission_id, {})

        return cors_response(200, {'message': 'Submission rejected from dataset'})
    except Exception as e:
        print(f"Error rejecting from dataset: {e}")
        return cors_response(500, {'error': 'Failed to reject from dataset'})


def get_merged_handler(event, context):
    """
    Returns all submissions with status='MERGED_TO_DATASET'.
    GET /admin/dataset/merged
    """
    _, err = _require_admin(event)
    if err:
        return err
    try:
        table = dynamodb.Table(SUBMISSIONS_TABLE)
        response = table.scan(
            FilterExpression=Attr('status').eq('MERGED_TO_DATASET')
        )
        items = response.get('Items', [])

        # Group by dataset_folder for the admin UI
        folders = {}
        for item in items:
            folder = item.get('dataset_folder', 'Unknown')
            if folder not in folders:
                folders[folder] = []
            folders[folder].append(item)

        return cors_response(200, {
            'items': items,
            'folders': folders,
            'total_images': len(items),
            'total_folders': len(folders)
        })
    except Exception as e:
        print(f"Error fetching merged dataset items: {e}")
        return cors_response(500, {'error': 'Failed to fetch merged items'})


def delete_handler(event, context):
    """
    Deletes an image or an entire folder from the S3 dataset and updates DynamoDB.
    POST /admin/dataset/delete
    Body: { "submission_id": "..." } OR { "folder_name": "..." }
    """
    claims, err = _require_admin(event)
    if err:
        return err
    try:
        body = json.loads(event.get('body', '{}'))
        submission_id = body.get('submission_id')
        folder_name = body.get('folder_name')

        if not submission_id and not folder_name:
            return cors_response(400, {'error': 'Missing submission_id or folder_name'})

        table = dynamodb.Table(SUBMISSIONS_TABLE)
        admin_id = claims.get('sub', 'unknown')
        admin_email = claims.get('email') or claims.get('cognito:username') or 'unknown'

        if folder_name:
            # Delete entire folder: scan for all items merged into this folder
            response = table.scan(
                FilterExpression=Attr('status').eq('MERGED_TO_DATASET') & Attr('dataset_folder').eq(folder_name)
            )
            items = response.get('Items', [])
            deleted_count = 0

            for item in items:
                sid = item.get('submission_id')
                dataset_key = item.get('dataset_key')
                if dataset_key and UPLOAD_BUCKET:
                    try:
                        s3_client.delete_object(Bucket=UPLOAD_BUCKET, Key=dataset_key)
                    except Exception as s3_err:
                        print(f"S3 delete error for {dataset_key}: {s3_err}")
                if sid:
                    table.update_item(
                        Key={'submission_id': sid},
                        UpdateExpression="set #s = :status, is_in_training_batch = :batch REMOVE dataset_folder, dataset_key",
                        ExpressionAttributeNames={'#s': 'status'},
                        ExpressionAttributeValues={
                            ':status': 'DATASET_REMOVED',
                            ':batch': False
                        }
                    )
                    deleted_count += 1

            write_log(admin_id, admin_email, 'DATASET_FOLDER_DELETED', 'DATASET',
                      folder_name, {'deleted_count': deleted_count})

            return cors_response(200, {
                'message': f'Deleted {deleted_count} images from dataset/{folder_name}/',
                'deleted_count': deleted_count
            })

        # Single image delete
        response = table.get_item(Key={'submission_id': submission_id})
        item = response.get('Item')

        if not item:
            return cors_response(404, {'error': 'Submission not found'})

        dataset_key = item.get('dataset_key')
        folder = item.get('dataset_folder', 'unknown')

        # Delete from S3 if key exists
        if dataset_key and UPLOAD_BUCKET:
            try:
                s3_client.delete_object(Bucket=UPLOAD_BUCKET, Key=dataset_key)
            except Exception as s3_err:
                print(f"S3 delete error: {s3_err}")

        # Update DynamoDB — mark as removed
        table.update_item(
            Key={'submission_id': submission_id},
            UpdateExpression="set #s = :status, is_in_training_batch = :batch REMOVE dataset_folder, dataset_key",
            ExpressionAttributeNames={'#s': 'status'},
            ExpressionAttributeValues={
                ':status': 'DATASET_REMOVED',
                ':batch': False
            }
        )

        write_log(admin_id, admin_email, 'DATASET_IMAGE_DELETED', 'SUBMISSION',
                  submission_id, {'folder': folder})

        return cors_response(200, {'message': 'Image removed from dataset'})
    except Exception as e:
        print(f"Error deleting from dataset: {e}")
        return cors_response(500, {'error': 'Failed to delete from dataset'})

