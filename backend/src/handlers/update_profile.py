"""
Update User Profile Lambda Handler
Handles profile updates including name, username, bio, and profile picture.
user_id is ALWAYS read from Cognito JWT claims — never from the request body or query params.
"""

import json
import boto3
import os
from datetime import datetime
from handlers.utils import decimal_to_number, cors_response, escape_cognito_filter

cognito = boto3.client('cognito-idp')
dynamodb = boto3.resource('dynamodb')
s3 = boto3.client('s3')

USER_POOL_ID = os.environ.get('COGNITO_USER_POOL_ID')
USERS_TABLE = os.environ.get('USERS_TABLE', 'PlanToxiFindUsers')
PROFILE_BUCKET = os.environ.get('PROFILE_BUCKET')

table = dynamodb.Table(USERS_TABLE)

def lambda_handler(event, context):
    """
    Update user profile for the authenticated user.
    user_id is resolved from the JWT — the client cannot impersonate another user.
    """
    try:
        # Always get user identity from Cognito claims
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})

        body = json.loads(event.get('body', '{}'))

        name = body.get('name', '').strip()
        username = body.get('username', '').strip()
        bio = body.get('bio', '').strip()
        profile_picture_url = body.get('profile_picture_url', '')

        # Validate name
        if name and len(name) < 2:
            return cors_response(400, {'error': 'Name must be at least 2 characters'})

        # Validate username
        if username and len(username) < 3:
            return cors_response(400, {'error': 'Username must be at least 3 characters'})

        # Resolve Cognito Username from Sub (user_id)
        cognito_username = user_id
        try:
            safe_uid = escape_cognito_filter(user_id)
            response = cognito.list_users(
                UserPoolId=USER_POOL_ID,
                Filter=f'sub = "{safe_uid}"',
                Limit=1
            )
            users = response.get('Users', [])
            if users:
                cognito_username = users[0]['Username']
        except Exception as e:
            print(f"Error listing users to match sub: {e}")
            # Fallback to using user_id as username

        # Update Cognito attributes
        cognito_updates = []
        if name:
            cognito_updates.append({'Name': 'name', 'Value': name})
        if username:
            cognito_updates.append({'Name': 'preferred_username', 'Value': username})
        if profile_picture_url:
            cognito_updates.append({'Name': 'picture', 'Value': profile_picture_url})

        if cognito_updates:
            cognito.admin_update_user_attributes(
                UserPoolId=USER_POOL_ID,
                Username=cognito_username,
                UserAttributes=cognito_updates
            )

        # Update DynamoDB profile
        update_at_iso = datetime.utcnow().isoformat() + 'Z'
        update_expression = "SET updated_at = :updated_at"
        expression_values = {':updated_at': update_at_iso}

        if name:
            update_expression += ", #name = :name"
            expression_values[':name'] = name

        if username:
            update_expression += ", username = :username"
            expression_values[':username'] = username

        if bio is not None:
            update_expression += ", bio = :bio"
            expression_values[':bio'] = bio

        if profile_picture_url:
            update_expression += ", profile_picture_url = :profile_picture_url"
            expression_values[':profile_picture_url'] = profile_picture_url

        expression_attribute_names = {}
        if name:
            expression_attribute_names['#name'] = 'name'

        table.update_item(
            Key={'user_id': user_id},  # user_id comes from verified JWT claims
            UpdateExpression=update_expression,
            ExpressionAttributeValues=expression_values,
            ExpressionAttributeNames=expression_attribute_names if expression_attribute_names else None
        )

        # Return updated profile
        response = table.get_item(Key={'user_id': user_id})
        profile = response.get('Item', {})

        return cors_response(200, {
            'message': 'Profile updated successfully',
            'profile': profile
        })

    except Exception as e:
        print(f"Error updating profile: {str(e)}")
        return cors_response(500, {'error': 'Failed to update profile'})

def get_upload_url_handler(event, context):
    """
    Generate presigned URL for profile picture upload.
    The S3 key is scoped to the authenticated user's ID — no IDOR possible.
    """
    try:
        # Resolve user_id from JWT claims, not query params
        claims = event.get('requestContext', {}).get('authorizer', {}).get('claims', {})
        user_id = claims.get('sub')
        if not user_id:
            return cors_response(401, {'error': 'Authentication required'})

        params = event.get('queryStringParameters', {}) or {}
        file_type = params.get('file_type', 'jpg')

        # Validate file type
        allowed_types = ['jpg', 'jpeg', 'png', 'webp']
        if file_type.lower() not in allowed_types:
            return cors_response(400, {'error': f'File type must be one of: {", ".join(allowed_types)}'})

        # S3 key is locked to the authenticated user's own ID
        s3_key = f"profile-pictures/{user_id}.{file_type}"

        # Generate presigned URL (15 minutes expiry)
        presigned_url = s3.generate_presigned_url(
            'put_object',
            Params={
                'Bucket': PROFILE_BUCKET,
                'Key': s3_key,
                'ContentType': f'image/{file_type}'
            },
            ExpiresIn=900  # 15 minutes
        )

        public_url = f"https://{PROFILE_BUCKET}.s3.amazonaws.com/{s3_key}"

        return cors_response(200, {
            'upload_url': presigned_url,
            'public_url': public_url,
            's3_key': s3_key
        })

    except Exception as e:
        print(f"Error generating upload URL: {str(e)}")
        return cors_response(500, {'error': 'Failed to generate upload URL'})
