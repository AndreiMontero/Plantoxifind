"""
Ban User Handler
POST /admin/users/{username}/ban
Body: { "days": int, "reason": str (optional) }
Disables the user in Cognito and stores ban expiry in DynamoDB.
"""
import json
import os
import boto3
from datetime import datetime, timezone, timedelta
from handlers.utils import cors_response, require_role, escape_cognito_filter
from handlers.admin_logs import write_log

cognito = boto3.client('cognito-idp')
dynamodb = boto3.resource('dynamodb')

USER_POOL_ID = os.environ.get('COGNITO_USER_POOL_ID')
BANS_TABLE = os.environ.get('BANS_TABLE', 'PlanToxiFindBans')


def _require_admin(event):
    claims, err = require_role(event, ('Admin',))
    if err:
        return None, None, err
    return claims.get('sub', 'unknown'), claims.get('email', 'unknown'), None


def ban_handler(event, context):
    admin_id, admin_email, err = _require_admin(event)
    if err:
        return err

    try:
        username = event['pathParameters']['username']
        body = json.loads(event.get('body', '{}'))
        days = int(body.get('days', 7))
        reason = body.get('reason', '').strip() or 'Violation of community guidelines'

        if days < 1 or days > 3650:
            return cors_response(400, {'error': 'Ban duration must be between 1 and 3650 days'})

        ban_expires = (datetime.now(tz=timezone.utc) + timedelta(days=days)).strftime('%Y-%m-%dT%H:%M:%SZ')

        # Disable in Cognito + invalidate all existing sessions immediately
        cognito.admin_disable_user(UserPoolId=USER_POOL_ID, Username=username)
        try:
            cognito.admin_user_global_sign_out(UserPoolId=USER_POOL_ID, Username=username)
        except Exception:
            pass  # Non-fatal if they had no active session

        # Store ban record
        table = dynamodb.Table(BANS_TABLE)
        table.put_item(Item={
            'username': username,
            'ban_expires': ban_expires,
            'ban_reason': reason,
            'ban_days': days,
            'banned_at': datetime.now(tz=timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
            'banned_by': admin_email,
        })

        write_log(admin_id, admin_email, 'USER_BANNED', 'USER', username,
                  {'days': days, 'reason': reason, 'expires': ban_expires})

        return cors_response(200, {
            'message': f'User banned for {days} day(s)',
            'ban_expires': ban_expires,
        })

    except Exception as e:
        print(f"Error banning user: {e}")
        return cors_response(500, {'error': 'Failed to ban user'})


def unban_handler(event, context):
    admin_id, admin_email, err = _require_admin(event)
    if err:
        return err

    try:
        username = event['pathParameters']['username']

        # Enable in Cognito
        cognito.admin_enable_user(UserPoolId=USER_POOL_ID, Username=username)

        # Remove ban record
        table = dynamodb.Table(BANS_TABLE)
        table.delete_item(Key={'username': username})

        write_log(admin_id, admin_email, 'USER_UNBANNED', 'USER', username, {})

        return cors_response(200, {'message': 'User unbanned successfully'})

    except Exception as e:
        print(f"Error unbanning user: {e}")
        return cors_response(500, {'error': 'Failed to unban user'})


def ban_info_handler(event, context):
    """
    GET /ban-info?email={email}
    Public endpoint — no auth required. Returns ban details for a given email.
    Used by the mobile app to show ban reason/days when login is rejected.
    """
    try:
        params = event.get('queryStringParameters') or {}
        email = params.get('email', '').strip().lower()
        if not email:
            return cors_response(400, {'error': 'Missing email'})

        # Look up username from Cognito by email
        safe_email = escape_cognito_filter(email)
        resp = cognito.list_users(
            UserPoolId=USER_POOL_ID,
            Filter=f'email = "{safe_email}"',
            Limit=1,
        )
        users = resp.get('Users', [])
        if not users:
            return cors_response(404, {'error': 'User not found'})

        username = users[0]['Username']

        # Check ban record
        table = dynamodb.Table(BANS_TABLE)
        result = table.get_item(Key={'username': username})
        ban = result.get('Item')

        if not ban:
            return cors_response(200, {
                'banned': False,
                'message': 'No ban record found',
            })

        # Calculate days remaining
        from datetime import datetime, timezone
        ban_expires = datetime.fromisoformat(ban['ban_expires'].replace('Z', '+00:00'))
        now = datetime.now(tz=timezone.utc)
        days_left = max(0, (ban_expires - now).days + 1)

        return cors_response(200, {
            'banned': True,
            'ban_expires': ban['ban_expires'],
            'ban_reason': ban.get('ban_reason', 'Violation of community guidelines'),
            'ban_days': int(ban.get('ban_days', 0)),
            'days_left': days_left,
        })

    except Exception as e:
        print(f"Error fetching ban info: {e}")
        return cors_response(500, {'error': 'Failed to fetch ban info'})


def get_bans_handler(event, context):
    """Returns all active bans — used by list_users to join ban info."""
    _, _, err = _require_admin(event)
    if err:
        return err
    try:
        table = dynamodb.Table(BANS_TABLE)
        resp = table.scan()
        bans = {item['username']: item for item in resp.get('Items', [])}
        return cors_response(200, {'bans': bans})
    except Exception as e:
        print(f"Error fetching bans: {e}")
        return cors_response(500, {'error': 'Failed to fetch bans'})
