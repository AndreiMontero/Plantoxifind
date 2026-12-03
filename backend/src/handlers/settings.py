import json
import os
import boto3
from handlers.utils import cors_response, require_role

# Initialize DynamoDB
dynamodb = boto3.resource('dynamodb')
SETTINGS_TABLE = os.environ.get('SETTINGS_TABLE', 'PlanToxiFindSystemConfig')

def get_settings_handler(event, context):
    """
    Retrieves system settings.
    GET /admin/settings
    """
    _, err = require_role(event, ('Admin',))
    if err:
        return err
    try:
        table = dynamodb.Table(SETTINGS_TABLE)
        
        # We store all moderation settings under a single config_id 'MODERATION'
        response = table.get_item(Key={'config_id': 'MODERATION'})
        item = response.get('Item', {})
        
        # Default values if not set
        settings = {
            'autoHideReportCount': int(item.get('autoHideReportCount', 5)),
            'bannedKeywords': item.get('bannedKeywords', 'scam, spam, fake, hate speech'),
            'minApprovalsToMerge': int(item.get('minApprovalsToMerge', 2)),
            'minRejectionsToFlag': int(item.get('minRejectionsToFlag', 2)),
        }
        
        return cors_response(200, settings)
    except Exception as e:
        print(f"Error getting settings: {e}")
        return cors_response(500, {'error': 'Failed to get settings'})

def update_settings_handler(event, context):
    """
    Updates system settings.
    PUT /admin/settings
    payload: { autoHideReportCount: number, bannedKeywords: string }
    """
    _, err = require_role(event, ('Admin',))
    if err:
        return err
    try:
        body = json.loads(event.get('body', '{}'))
        
        auto_hide_count = body.get('autoHideReportCount')
        banned_keywords = body.get('bannedKeywords')
        min_approvals = body.get('minApprovalsToMerge')
        min_rejections = body.get('minRejectionsToFlag')

        if all(v is None for v in [auto_hide_count, banned_keywords, min_approvals, min_rejections]):
            return cors_response(400, {'error': 'No settings provided to update'})

        table = dynamodb.Table(SETTINGS_TABLE)

        update_expression = "SET"
        expression_values = {}
        expression_names = {}

        if auto_hide_count is not None:
            update_expression += " #cnt = :cnt,"
            expression_names['#cnt'] = 'autoHideReportCount'
            expression_values[':cnt'] = int(auto_hide_count)

        if banned_keywords is not None:
            update_expression += " #kw = :kw,"
            expression_names['#kw'] = 'bannedKeywords'
            expression_values[':kw'] = str(banned_keywords)

        if min_approvals is not None:
            update_expression += " #ma = :ma,"
            expression_names['#ma'] = 'minApprovalsToMerge'
            expression_values[':ma'] = int(min_approvals)

        if min_rejections is not None:
            update_expression += " #mr = :mr,"
            expression_names['#mr'] = 'minRejectionsToFlag'
            expression_values[':mr'] = int(min_rejections)

        # Remove trailing comma
        update_expression = update_expression.rstrip(',')

        if expression_values:
            table.update_item(
                Key={'config_id': 'MODERATION'},
                UpdateExpression=update_expression,
                ExpressionAttributeNames=expression_names,
                ExpressionAttributeValues=expression_values
            )
        
        return cors_response(200, {'message': 'Settings updated successfully'})
    except Exception as e:
        print(f"Error updating settings: {e}")
        return cors_response(500, {'error': 'Failed to update settings'})
