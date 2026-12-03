"""
Public Users Lambda Handler
Provides endpoints for searching public users and viewing public profiles.
Merges data from both DynamoDB UsersTable and Cognito to handle users who
haven't set up a DynamoDB profile yet.
"""

import json
import re
import boto3
import os
from boto3.dynamodb.conditions import Key
from handlers.utils import decimal_to_number, cors_response, escape_cognito_filter, sanitize_public_submission

_SAFE_QUERY_RE = re.compile(r'^[A-Za-z0-9 ._\-]+$')

dynamodb = boto3.resource('dynamodb')
cognito = boto3.client('cognito-idp')

USERS_TABLE = os.environ.get('USERS_TABLE', 'PlanToxiFindUsers')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
INTERACTIONS_TABLE = os.environ.get('INTERACTIONS_TABLE', 'PlanToxiFindInteractions')
USER_POOL_ID = os.environ.get('COGNITO_USER_POOL_ID', '')

users_table = dynamodb.Table(USERS_TABLE)
submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)
interactions_table = dynamodb.Table(INTERACTIONS_TABLE)


def _get_cognito_role(user_id):
    """Look up a user's role from Cognito by their sub (user_id)."""
    try:
        safe_uid = escape_cognito_filter(user_id)
        response = cognito.list_users(
            UserPoolId=USER_POOL_ID,
            Filter=f'sub = "{safe_uid}"',
            Limit=1
        )
        users = response.get('Users', [])
        if users:
            attrs = {a['Name']: a['Value'] for a in users[0].get('Attributes', [])}
            return attrs.get('custom:role', 'User')
    except Exception as e:
        print(f"Cognito role lookup failed for {user_id}: {e}")
    return 'User'


def search_users_handler(event, context):
    """
    GET /api/users/search?q={query}
    Searches users by name or username.
    Merges results from DynamoDB UsersTable and Cognito to catch users
    who haven't set up a DynamoDB profile.
    Returns safe public profile data only (no email).
    """
    try:
        params = event.get('queryStringParameters', {}) or {}
        query = params.get('q', '').strip().lower()
        limit = min(int(params.get('limit', 20)), 50)

        if not query or len(query) < 2:
            return cors_response(400, {'error': 'Query must be at least 2 characters'})
        if len(query) > 64 or not _SAFE_QUERY_RE.match(query):
            return cors_response(400, {'error': 'Invalid search query'})

        seen_ids = set()
        results = []

        # 1. Search DynamoDB UsersTable (users who have edited their profile)
        db_items = []
        scan_kwargs = {}
        while True:
            response = users_table.scan(**scan_kwargs)
            db_items.extend(response.get('Items', []))
            if 'LastEvaluatedKey' not in response:
                break
            scan_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

        for item in db_items:
            name = str(item.get('name', '')).lower()
            username = str(item.get('username', '')).lower()
            uid = item.get('user_id', '')

            relevance = 0
            if query == username:
                relevance += 10
            elif query in username:
                relevance += 8
            if query == name:
                relevance += 9
            elif query in name:
                relevance += 7

            if relevance > 0:
                seen_ids.add(uid)
                results.append({
                    'user_id': uid,
                    'name': item.get('name', 'Unknown User'),
                    'username': item.get('username', ''),
                    'profile_picture_url': item.get('profile_picture_url'),
                    'bio': item.get('bio', ''),
                    'is_expert': False,  # resolved accurately on the full profile page
                    'relevance_score': relevance,
                })

        # 2. Also search Cognito for users NOT in DynamoDB
        # Cognito ListUsers supports filtering by name attribute
        try:
            safe_query = escape_cognito_filter(query)
            cognito_response = cognito.list_users(
                UserPoolId=USER_POOL_ID,
                Filter=f'name ^= "{safe_query}"',
                Limit=20
            )
            for cog_user in cognito_response.get('Users', []):
                attrs = {a['Name']: a['Value'] for a in cog_user.get('Attributes', [])}
                uid = attrs.get('sub', '')
                if uid in seen_ids:
                    continue
                seen_ids.add(uid)
                name = attrs.get('name', 'Plant Lover')
                role = attrs.get('custom:role', 'User')
                results.append({
                    'user_id': uid,
                    'name': name,
                    'username': '',
                    'profile_picture_url': attrs.get('picture'),
                    'bio': '',
                    'is_expert': role in ('Expert', 'Admin'),
                    'relevance_score': 5,
                })
        except Exception as e:
            print(f"Cognito search fallback failed: {e}")

        results.sort(key=lambda x: x['relevance_score'], reverse=True)
        results = results[:limit]

        return cors_response(200, {
            'users': results,
            'total': len(results),
            'query': query
        })

    except Exception as e:
        print(f"Error searching users: {e}")
        return cors_response(500, {'error': 'Failed to search users'})


def get_public_profile_handler(event, context):
    """
    GET /api/users/{user_id}
    Returns public profile info, user's posts, and posts the user has liked.
    """
    try:
        user_id = event['pathParameters']['user_id']

        # Validate user_id is a UUID-like string (alphanumeric + hyphens, max 128 chars)
        if not user_id or len(user_id) > 128 or not re.match(r'^[A-Za-z0-9\-]+$', user_id):
            return cors_response(400, {'error': 'Invalid user_id'})

        # 1. Fetch User Profile from DynamoDB
        user_response = users_table.get_item(Key={'user_id': user_id})
        user_item = user_response.get('Item')

        # If not in DynamoDB, try Cognito as fallback
        if not user_item:
            try:
                safe_uid = escape_cognito_filter(user_id)
                cog_resp = cognito.list_users(
                    UserPoolId=USER_POOL_ID,
                    Filter=f'sub = "{safe_uid}"',
                    Limit=1
                )
                cog_users = cog_resp.get('Users', [])
                if cog_users:
                    attrs = {a['Name']: a['Value'] for a in cog_users[0].get('Attributes', [])}
                    user_item = {
                        'name': attrs.get('name', 'Plant Lover'),
                        'username': '',
                        'bio': '',
                        'profile_picture_url': attrs.get('picture'),
                    }
                else:
                    return cors_response(404, {'error': 'User not found'})
            except Exception:
                return cors_response(404, {'error': 'User not found'})

        # Get role from Cognito for expert badge
        role = _get_cognito_role(user_id)

        profile = {
            'user_id': user_id,
            'name': user_item.get('name', 'Unknown User'),
            'username': user_item.get('username', ''),
            'bio': user_item.get('bio', ''),
            'profile_picture_url': user_item.get('profile_picture_url'),
            'is_expert': role in ('Expert', 'Admin'),
        }

        # 2. Fetch User's Created Posts using UserTimestampIndex GSI
        all_submissions = []
        query_kwargs = {
            'IndexName': 'UserTimestampIndex',
            'KeyConditionExpression': Key('user_id').eq(user_id),
            'ScanIndexForward': False,
        }
        while True:
            response = submissions_table.query(**query_kwargs)
            all_submissions.extend(response.get('Items', []))
            if 'LastEvaluatedKey' not in response:
                break
            query_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

        created_posts = [
            sanitize_public_submission(post) for post in all_submissions
            if post.get('status') in ['PENDING', 'VERIFIED', 'CANDIDATE'] or post.get('post_type') == 'EDUCATIONAL'
        ]

        # 3. Fetch Liked Posts
        likes_response = interactions_table.query(
            KeyConditionExpression=Key('user_id').eq(user_id) & Key('target_id').begins_with('LIKE#')
        )
        liked_ids = [item['target_id'][5:] for item in likes_response.get('Items', [])]

        liked_posts = []
        if liked_ids:
            for i in range(0, len(liked_ids), 100):
                batch = liked_ids[i:i+100]
                keys = [{'submission_id': sid} for sid in batch]
                batch_response = dynamodb.batch_get_item(
                    RequestItems={SUBMISSIONS_TABLE: {'Keys': keys}}
                )
                liked_posts.extend(batch_response.get('Responses', {}).get(SUBMISSIONS_TABLE, []))

        liked_posts = [
            sanitize_public_submission(post) for post in liked_posts
            if post.get('status') in ['PENDING', 'VERIFIED', 'CANDIDATE'] or post.get('post_type') == 'EDUCATIONAL'
        ]
        liked_posts.sort(key=lambda x: x.get('timestamp', ''), reverse=True)

        # Compute stats
        total_likes_received = sum(p.get('likes_count', 0) for p in created_posts)

        return cors_response(200, {
            'profile': profile,
            'posts': decimal_to_number(created_posts),
            'liked_posts': decimal_to_number(liked_posts),
            'stats': {
                'posts_count': len(created_posts),
                'likes_received': total_likes_received,
            }
        })

    except Exception as e:
        print(f"Error fetching public profile: {e}")
        return cors_response(500, {'error': 'Failed to fetch public profile'})
