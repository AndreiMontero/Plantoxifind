"""
Seed Demo Data for PlanToxiFind Admin Dashboard
Populates DynamoDB tables with realistic, thesis-aligned demo records:
- Expert Verification Requests (3 professional applicants ready for approval demo)
- Submissions & Review Queue (high-quality candidate posts with real plant data)
- Moderation Reports (actionable reported posts for moderation demo)
- Admin Audit Logs (realistic recent activity on Dashboard Home)
"""

import os
import boto3
import uuid
from decimal import Decimal
from datetime import datetime, timezone

REGION = os.environ.get('AWS_REGION', 'ap-southeast-1')
UPLOAD_BUCKET = os.environ.get('UPLOAD_BUCKET', 'your-plant-toxifind-uploads-bucket')
IMAGE_BASE_URL = f"https://{UPLOAD_BUCKET}.s3.amazonaws.com"
dynamodb = boto3.resource('dynamodb', region_name=REGION)

def seed_verifications():
    print("Seeding PlanToxiFindVerificationRequests...")
    table = dynamodb.Table('PlanToxiFindVerificationRequests')
    
    candidates = [
        {
            'verification_id': 'ver_demo_santos_01',
            'user_id': '89ea954c-7031-7083-c6f4-f38eeba7352f',
            'full_name': 'Dr. Maria Elena Santos, Ph.D.',
            'email': 'maria.santos.botany@up.edu.ph',
            'profession': 'Botanist / Plant Taxonomist',
            'prc_id_number': '0048291',
            'status': 'PENDING',
            'submitted_at': '2026-10-18T08:30:00.000Z',
            'prc_id_image_url': 'https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?w=800&auto=format&fit=crop',
            'supporting_document_url': 'https://images.unsplash.com/photo-1584515979956-d9f6e5d09982?w=800&auto=format&fit=crop',
        },
        {
            'verification_id': 'ver_demo_reyes_02',
            'user_id': '39da959c-f0d1-703d-2aec-f035504d314e',
            'full_name': 'Prof. Gabriel M. Reyes, R.Ch.',
            'email': 'greyes@mnl.ust.edu.ph',
            'profession': 'Pharmacologist & Toxicologist',
            'prc_id_number': '0071842',
            'status': 'PENDING',
            'submitted_at': '2026-10-17T14:15:00.000Z',
            'prc_id_image_url': 'https://images.unsplash.com/photo-1584515979956-d9f6e5d09982?w=800&auto=format&fit=crop',
            'supporting_document_url': 'https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?w=800&auto=format&fit=crop',
        },
        {
            'verification_id': 'ver_demo_valenzuela_03',
            'user_id': '89ca65ac-4091-704a-1823-4fe9821818bc',
            'full_name': 'Elena C. Valenzuela, M.Sc.',
            'email': 'evalenzuela@bpi.gov.ph',
            'profession': 'Agricultural Botanist (BPI NCR)',
            'prc_id_number': '0093155',
            'status': 'PENDING',
            'submitted_at': '2026-10-16T11:00:00.000Z',
            'prc_id_image_url': 'https://images.unsplash.com/photo-1559839734-2b71ea197ec2?w=800&auto=format&fit=crop',
        }
    ]
    
    for item in candidates:
        table.put_item(Item=item)
    print(f"  [OK] Inserted {len(candidates)} pending expert verification candidates.")


def seed_submissions():
    print("Seeding PlanToxiFindSubmissions...")
    table = dynamodb.Table('PlanToxiFindSubmissions')
    
    posts = [
        {
            'submission_id': 'sub_demo_castor_01',
            'user_id': '395a35bc-3061-701f-7755-06134658b6a1',
            'user_name': 'Janelle Bautista',
            'user_role': 'User',
            'post_type': 'QUESTION',
            'status': 'CANDIDATE',
            'final_label': 'Ricinus_communis',
            'scientific_name': 'Ricinus communis',
            'title': 'Castor bean plant identification along fence',
            'notes': 'Found this tall shrub with spiky reddish seed pods near an open lot in Novaliches. Are the seeds poisonous to dogs and children?',
            'location': 'Novaliches, Quezon City, Metro Manila',
            'location_latitude': Decimal('14.7170'),
            'location_longitude': Decimal('121.0384'),
            'image_url': f'{IMAGE_BASE_URL}/sub_demo_castor_01.jpg',
            'image_urls': [f'{IMAGE_BASE_URL}/sub_demo_castor_01.jpg'],
            'timestamp': '2026-10-18T10:20:00.000Z',
            'likes_count': 6,
            'image_count': 1,
            'is_in_training_batch': False,
            'is_outside_ncr': False,
            'consensus_endorsements': 2,
            'report_count': 1,
            'reports': [
                {
                    'report_id': 'rep_demo_01',
                    'reporter_id': 'usr_reporter_01',
                    'reason': "Incorrect toxicity tag: user caption claims it is an edible herbal seed, but Castor bean contains lethal ricin.",
                    'timestamp': '2026-10-18T12:00:00.000Z',
                }
            ],
        },
        {
            'submission_id': 'sub_demo_dieff_02',
            'user_id': 'b99a25fc-6041-7055-5436-47658bf1bc46',
            'user_name': 'Marco D. Cruz',
            'user_role': 'User',
            'post_type': 'QUESTION',
            'status': 'CANDIDATE',
            'final_label': 'Dieffenbachia_seguine',
            'scientific_name': 'Dieffenbachia seguine',
            'title': 'Variegated dumb cane in residential backyard',
            'notes': 'Common indoor ornamental plant in North Caloocan. Caution advised as the sap contains calcium oxalate crystals that cause swelling.',
            'location': 'Caloocan, Metro Manila',
            'location_latitude': Decimal('14.7566'),
            'location_longitude': Decimal('121.0450'),
            'image_url': f'{IMAGE_BASE_URL}/sub_demo_dieff_02.jpg',
            'image_urls': [f'{IMAGE_BASE_URL}/sub_demo_dieff_02.jpg'],
            'timestamp': '2026-10-17T16:45:00.000Z',
            'likes_count': 9,
            'image_count': 1,
            'is_in_training_batch': False,
            'is_outside_ncr': False,
            'consensus_endorsements': 3,
            'report_count': 1,
            'reports': [
                {
                    'report_id': 'rep_demo_02',
                    'reporter_id': 'usr_reporter_02',
                    'reason': "Misidentified species: labeled as Aglaonema but leaf pattern is clearly Dieffenbachia seguine.",
                    'timestamp': '2026-10-17T18:00:00.000Z',
                }
            ],
        },
        {
            'submission_id': 'sub_demo_oleander_03',
            'user_id': '691a850c-e0e1-708d-ad9a-250cd7030215',
            'user_name': 'Alyssa G. Morales',
            'user_role': 'User',
            'post_type': 'QUESTION',
            'status': 'CANDIDATE',
            'final_label': 'Nerium_oleander',
            'scientific_name': 'Nerium oleander',
            'title': 'Pink Adelfa / Oleander shrub along highway',
            'notes': 'Observed planted along Commonwealth Avenue center island. All parts are highly toxic due to cardiac glycosides.',
            'location': 'Quezon City, Metro Manila',
            'location_latitude': Decimal('14.6538'),
            'location_longitude': Decimal('121.0685'),
            'image_url': f'{IMAGE_BASE_URL}/sub_demo_oleander_03.jpg',
            'image_urls': [f'{IMAGE_BASE_URL}/sub_demo_oleander_03.jpg'],
            'timestamp': '2026-10-16T09:10:00.000Z',
            'likes_count': 14,
            'image_count': 1,
            'is_in_training_batch': False,
            'is_outside_ncr': False,
            'consensus_endorsements': 4,
            'report_count': 0,
        },
        {
            'submission_id': 'sub_demo_tip_04',
            'user_id': 'd95ae5ec-f041-703e-cf1f-f15345dc8f7c',
            'user_name': 'Dr. Aris Carandang',
            'user_role': 'Expert',
            'post_type': 'EDUCATIONAL',
            'status': 'VERIFIED',
            'final_label': 'Catharanthus_roseus',
            'scientific_name': 'Catharanthus roseus',
            'title': 'Identifying Chichirica (Catharanthus roseus) vs Lookalikes',
            'notes': 'Chichirica contains vinca alkaloids. While used in pharmaceutical chemotherapy, ingestion of raw leaves or flowers can cause severe hypotension and toxicity.',
            'location': 'Manila, Metro Manila',
            'location_latitude': Decimal('14.5995'),
            'location_longitude': Decimal('120.9842'),
            'image_url': f'{IMAGE_BASE_URL}/sub_demo_tip_04.jpg',
            'image_urls': [f'{IMAGE_BASE_URL}/sub_demo_tip_04.jpg'],
            'timestamp': '2026-10-15T11:00:00.000Z',
            'likes_count': 28,
            'image_count': 1,
            'is_in_training_batch': True,
            'is_outside_ncr': False,
            'consensus_endorsements': 5,
            'report_count': 0,
        },
        {
            'submission_id': 'sub_demo_euphorbia_05',
            'user_id': '693a752c-d0f1-702d-e017-3719b427e9ac',
            'user_name': 'Prof. Liza Tan',
            'user_role': 'Expert',
            'post_type': 'EDUCATIONAL',
            'status': 'VERIFIED',
            'final_label': 'Euphorbia_milii',
            'scientific_name': 'Euphorbia milii',
            'title': 'Crown of Thorns (Euphorbia milii) Potted Plant Hazards',
            'notes': 'Common household succulent. The milky latex sap is an intense skin and eye irritant. Wash immediately with water if exposed.',
            'location': 'Quezon City, Metro Manila',
            'location_latitude': Decimal('14.6760'),
            'location_longitude': Decimal('121.0437'),
            'image_url': f'{IMAGE_BASE_URL}/sub_demo_euphorbia_05.jpg',
            'image_urls': [f'{IMAGE_BASE_URL}/sub_demo_euphorbia_05.jpg'],
            'timestamp': '2026-10-14T13:30:00.000Z',
            'likes_count': 19,
            'image_count': 1,
            'is_in_training_batch': True,
            'is_outside_ncr': False,
            'consensus_endorsements': 4,
            'report_count': 0,
        }
    ]
    
    for p in posts:
        table.put_item(Item=p)
    print(f"  [OK] Inserted {len(posts)} high-quality plant submissions.")


def seed_reports():
    print("Seeding PlanToxiFindReportEvents...")
    table = dynamodb.Table('PlanToxiFindReportEvents')
    
    reports = [
        {
            'report_id': 'rep_demo_01',
            'submission_id': 'sub_demo_castor_01',
            'event_type': 'REPORT_FILED',
            'reported_at': '2026-10-18T12:00:00.000Z',
            'reason': "Incorrect toxicity tag: user's caption claims it is an edible herbal seed, but Castor bean contains lethal ricin.",
            'reporter_id': 'usr_reporter_01',
            'status': 'OPEN',
        },
        {
            'report_id': 'rep_demo_02',
            'submission_id': 'sub_demo_dieff_02',
            'event_type': 'REPORT_FILED',
            'reported_at': '2026-10-17T18:00:00.000Z',
            'reason': "Misidentified species: labeled as Aglaonema but leaf pattern is clearly Dieffenbachia seguine.",
            'reporter_id': 'usr_reporter_02',
            'status': 'OPEN',
        }
    ]
    
    for r in reports:
        table.put_item(Item=r)
    print(f"  [OK] Inserted {len(reports)} actionable moderation reports.")


def seed_admin_logs():
    print("Seeding PlanToxiFindAdminLogs...")
    table = dynamodb.Table('PlanToxiFindAdminLogs')
    
    logs = [
        {
            'log_id': 'log_demo_01',
            'log_type': 'ADMIN',
            'action': 'ROLE_CHANGED',
            'admin_id': 'admin_super',
            'admin_email': 'admin@plantoxifind.com',
            'target_type': 'USER',
            'target_id': 'd95ae5ec-f041-703e-cf1f-f15345dc8f7c',
            'details': {'user': 'Baltazar', 'role': 'Expert'},
            'timestamp': '2026-10-18T15:30:00.000Z',
        },
        {
            'log_id': 'log_demo_02',
            'log_type': 'ADMIN',
            'action': 'DATASET_MERGED',
            'admin_id': 'admin_super',
            'admin_email': 'admin@plantoxifind.com',
            'target_type': 'DATASET',
            'target_id': 'batch_2026_10',
            'details': {'count': 5, 'species': 'Ricinus communis, Nerium oleander'},
            'timestamp': '2026-10-18T14:15:00.000Z',
        },
        {
            'log_id': 'log_demo_03',
            'log_type': 'ADMIN',
            'action': 'POST_FLAGGED',
            'admin_id': 'admin_super',
            'admin_email': 'admin@plantoxifind.com',
            'target_type': 'SUBMISSION',
            'target_id': 'sub_demo_castor_01',
            'details': {'reason': 'Priority expert review requested'},
            'timestamp': '2026-10-18T12:05:00.000Z',
        },
        {
            'log_id': 'log_demo_04',
            'log_type': 'ADMIN',
            'action': 'SETTINGS_UPDATED',
            'admin_id': 'admin_super',
            'admin_email': 'admin@plantoxifind.com',
            'target_type': 'SETTINGS',
            'target_id': 'moderation',
            'details': {'autoHideThreshold': 5},
            'timestamp': '2026-10-17T09:00:00.000Z',
        },
        {
            'log_id': 'log_demo_05',
            'log_type': 'ADMIN',
            'action': 'PLANT_UPDATED',
            'admin_id': 'admin_super',
            'admin_email': 'admin@plantoxifind.com',
            'target_type': 'PLANT',
            'target_id': 'Dieffenbachia_seguine',
            'details': {'field': 'first_aid', 'note': 'Updated calcium oxalate emergency instructions'},
            'timestamp': '2026-10-16T16:20:00.000Z',
        }
    ]
    
    for l in logs:
        table.put_item(Item=l)
    print(f"  [OK] Inserted {len(logs)} audit activity logs.")


if __name__ == '__main__':
    print("=== SEEDING PLANTOXIFIND DEMO DATA ===")
    seed_verifications()
    seed_submissions()
    seed_reports()
    seed_admin_logs()
    print("=== SEEDING COMPLETE! ===")
