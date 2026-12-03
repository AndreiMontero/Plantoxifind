import boto3

dynamodb = boto3.resource('dynamodb', region_name='ap-southeast-1')
table = dynamodb.Table('PlanToxiFindUsers')

users = [
    {
        'user_id': '092a35ec-b031-70fc-f178-322241006b30',
        'email': 'admin@planttoxifind.com',
        'name': 'Admin User',
        'role': 'Admin'
    },
    {
        'user_id': '59ca759c-f071-7037-23d0-d06189bb5289',
        'email': 'expert@planttoxifind.com',
        'name': 'Dr. Expert',
        'role': 'Expert'
    },
    {
        'user_id': 'e95a857c-10a1-70a3-070b-60a1f4c32c63',
        'email': 'user@planttoxifind.com',
        'name': 'Regular User',
        'role': 'User'
    }
]

for user in users:
    try:
        table.put_item(Item=user)
        print(f"Inserted {user['email']}")
    except Exception as e:
        print(f"Error inserting {user['email']}: {e}")
