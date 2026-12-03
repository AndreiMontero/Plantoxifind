"""
Model Version Lambda Handler
Returns current TFLite model version for mobile app updates
"""

import json
import boto3
import os
from handlers.utils import cors_response

s3 = boto3.client('s3')
bucket_name = os.environ['MODELS_BUCKET']

def lambda_handler(event, context):
    """
    Get current model version from S3 metadata
    
    Returns:
        200: Model version information
        500: Server error
    """
    
    try:
        # Read metadata.json from S3
        try:
            obj = s3.get_object(
                Bucket=bucket_name,
                Key='production/metadata.json'
            )
            
            metadata = json.loads(obj['Body'].read().decode('utf-8'))
            
        except s3.exceptions.NoSuchKey:
            # No metadata file yet - return default
            metadata = {
                'version': '1.0.0',
                'model_url': f'https://{bucket_name}.s3.amazonaws.com/production/plant_classifier_v1.0.0.tflite',
                'labels_url': f'https://{bucket_name}.s3.amazonaws.com/production/labels_v1.0.0.txt',
                'num_classes': 500,
                'input_size': [224, 224],
                'release_date': '2026-02-08',
                'required': False,
                'release_notes': 'Initial release'
            }
        
        return cors_response(200, metadata)
        
    except Exception as e:
        print(f"Error: {str(e)}")
        return cors_response(500, {'error': 'Internal server error'})
