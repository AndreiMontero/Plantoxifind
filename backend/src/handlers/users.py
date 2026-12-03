import json
import boto3
import os
from handlers.utils import cors_response, require_role
from handlers.admin_logs import write_log

cognito = boto3.client('cognito-idp')
dynamodb = boto3.resource('dynamodb')
USER_POOL_ID = os.environ.get('COGNITO_USER_POOL_ID')
BANS_TABLE = os.environ.get('BANS_TABLE', 'PlanToxiFindBans')
ALLOWED_ROLES = {'User', 'Expert', 'Admin'}


def list_users_handler(event, context):
    """List all users from Cognito User Pool"""
    _, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        all_cognito_users = []
        pagination_token = None

        while True:
            kwargs = {
                'UserPoolId': USER_POOL_ID,
                'Limit': 60,
            }
            if pagination_token:
                kwargs['PaginationToken'] = pagination_token

            response = cognito.list_users(**kwargs)
            all_cognito_users.extend(response.get('Users', []))

            pagination_token = response.get('PaginationToken')
            if not pagination_token:
                break

        bans = {}
        try:
            bans_table = dynamodb.Table(BANS_TABLE)
            bans_resp = bans_table.scan()
            bans = {item['username']: item for item in bans_resp.get('Items', [])}
        except Exception as ban_err:
            print(f"Warning: failed to load bans table: {ban_err}")

        users = []
        for user in all_cognito_users:
            attributes = {attr['Name']: attr['Value'] for attr in user.get('Attributes', [])}
            ban = bans.get(user['Username'], {})

            user_data = {
                'username': user['Username'],
                'email': attributes.get('email', ''),
                'email_verified': attributes.get('email_verified', 'false') == 'true',
                'role': attributes.get('custom:role', 'User'),
                'status': user['UserStatus'],
                'enabled': user['Enabled'],
                'created_date': user['UserCreateDate'].isoformat(),
                'modified_date': user['UserLastModifiedDate'].isoformat(),
                'ban_expires': ban.get('ban_expires'),
                'ban_reason': ban.get('ban_reason'),
                'ban_days': int(ban.get('ban_days', 0)) if ban.get('ban_days') else None,
            }
            users.append(user_data)

        return cors_response(200, {'users': users})

    except Exception as e:
        print(f"Error listing users: {str(e)}")
        return cors_response(500, {'error': 'Failed to list users'})


def update_user_role_handler(event, context):
    """Update user's role attribute"""
    claims, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        body = json.loads(event.get('body') or '{}')
        username = str(body.get('username') or '').strip()
        new_role = str(body.get('role') or '').strip()
        if not username or new_role not in ALLOWED_ROLES:
            return cors_response(400, {'error': 'Invalid username or role'})

        admin_id = claims.get('sub', 'unknown')
        admin_email = claims.get('email', 'unknown')

        cognito.admin_update_user_attributes(
            UserPoolId=USER_POOL_ID,
            Username=username,
            UserAttributes=[{'Name': 'custom:role', 'Value': new_role}]
        )

        write_log(admin_id, admin_email, 'ROLE_CHANGED', 'USER', username,
                  {'new_role': new_role})

        return cors_response(200, {'message': 'Role updated successfully'})

    except Exception as e:
        print(f"Error updating user role: {str(e)}")
        return cors_response(500, {'error': 'Failed to update user role'})


def disable_user_handler(event, context):
    """Disable/archive a user"""
    claims, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        username = event['pathParameters']['username']
        admin_id = claims.get('sub', 'unknown')
        admin_email = claims.get('email', 'unknown')

        cognito.admin_disable_user(UserPoolId=USER_POOL_ID, Username=username)
        write_log(admin_id, admin_email, 'USER_DISABLED', 'USER', username, {})

        return cors_response(200, {'message': 'User disabled successfully'})

    except Exception as e:
        print(f"Error disabling user: {str(e)}")
        return cors_response(500, {'error': 'Failed to disable user'})


def enable_user_handler(event, context):
    """Enable a disabled user"""
    claims, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        username = event['pathParameters']['username']
        admin_id = claims.get('sub', 'unknown')
        admin_email = claims.get('email', 'unknown')

        cognito.admin_enable_user(UserPoolId=USER_POOL_ID, Username=username)
        write_log(admin_id, admin_email, 'USER_ENABLED', 'USER', username, {})

        return cors_response(200, {'message': 'User enabled successfully'})

    except Exception as e:
        print(f"Error enabling user: {str(e)}")
        return cors_response(500, {'error': 'Failed to enable user'})


def delete_user_handler(event, context):
    """Permanently delete a user"""
    claims, err = require_role(event, ('Admin',))
    if err:
        return err

    try:
        username = event['pathParameters']['username']
        admin_id = claims.get('sub', 'unknown')
        admin_email = claims.get('email', 'unknown')

        cognito.admin_delete_user(UserPoolId=USER_POOL_ID, Username=username)
        write_log(admin_id, admin_email, 'USER_DELETED', 'USER', username, {})

        return cors_response(200, {'message': 'User deleted successfully'})

    except Exception as e:
        print(f"Error deleting user: {str(e)}")
        return cors_response(500, {'error': 'Failed to delete user'})
