"""
Script to set custom:role attribute for existing Cognito users
Run this once to fix users that don't have roles set
"""

import os
import boto3

# Configuration
USER_POOL_ID = os.environ.get('COGNITO_USER_POOL_ID', 'your-region_YourPoolId')
REGION = os.environ.get('AWS_REGION', 'ap-southeast-1')

# User role mappings (update these based on email)
USER_ROLES = {
    'expert@planttoxifind.com': 'Expert',
    'admin@planttoxifind.com': 'Admin',
    # Add more mappings here as needed
    # 'user@example.com': 'User',
}

def fix_user_roles():
    cognito = boto3.client('cognito-idp', region_name=REGION)
    
    # Get all users
    print("Fetching users from Cognito...")
    response = cognito.list_users(
        UserPoolId=USER_POOL_ID,
        Limit=60
    )
    
    users = response.get('Users', [])
    print(f"Found {len(users)} users\n")
    
    for user in users:
        username = user['Username']
        attributes = {attr['Name']: attr['Value'] for attr in user.get('Attributes', [])}
        email = attributes.get('email', 'N/A')
        current_role = attributes.get('custom:role', 'NOT SET')
        
        # Determine new role
        new_role = USER_ROLES.get(email, 'User')  # Default to 'User' if not in mapping
        
        if current_role == new_role:
            print(f"[OK] {email:40} - Role already set to '{new_role}' - Skipping")
            continue
        
        # Update role
        try:
            cognito.admin_update_user_attributes(
                UserPoolId=USER_POOL_ID,
                Username=username,
                UserAttributes=[
                    {
                        'Name': 'custom:role',
                        'Value': new_role
                    }
                ]
            )
            print(f"[OK] {email:40} - Updated from '{current_role}' to '{new_role}'")
        except Exception as e:
            print(f"[ERROR] {email:40} - Error: {str(e)}")

if __name__ == '__main__':
    print("=" * 80)
    print("COGNITO USER ROLE FIX SCRIPT")
    print("=" * 80)
    print()
    
    fix_user_roles()
    
    print()
    print("=" * 80)
    print("DONE! Refresh the User Management page to see updated roles.")
    print("=" * 80)
