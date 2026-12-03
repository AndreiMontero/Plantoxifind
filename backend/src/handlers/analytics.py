import json
import os
from datetime import datetime, timedelta
from collections import defaultdict
from decimal import Decimal

import boto3
from boto3.dynamodb.conditions import Key, Attr
from handlers.utils import cors_response, require_role, escape_cognito_filter

dynamodb = boto3.resource('dynamodb')
SUBMISSIONS_TABLE = os.environ.get('SUBMISSIONS_TABLE', 'PlanToxiFindSubmissions')
COMMENTS_TABLE = os.environ.get('COMMENTS_TABLE', 'PlanToxiFindComments')
VERIFICATIONS_TABLE = os.environ.get('VERIFICATIONS_TABLE_NAME', 'PlanToxiFindVerificationRequests')
REPORT_EVENTS_TABLE = os.environ.get('REPORT_EVENTS_TABLE', 'PlanToxiFindReportEvents')
cognito = boto3.client('cognito-idp')
USER_POOL_ID = os.environ.get('COGNITO_USER_POOL_ID')


def _require_admin(event):
    claims, err = require_role(event, ('Admin',))
    return err if err else claims


def lambda_handler(event, context):
    auth = _require_admin(event)
    if isinstance(auth, dict) and auth.get('statusCode') in (401, 403):
        return auth

    try:
        now = datetime.utcnow()
        today_start = now.replace(hour=0, minute=0, second=0, microsecond=0)
        week_start = today_start - timedelta(days=today_start.weekday())
        month_start = today_start.replace(day=1)
        thirty_days_ago = today_start - timedelta(days=30)

        today_iso = today_start.isoformat() + 'Z'
        week_iso = week_start.isoformat() + 'Z'
        month_iso = month_start.isoformat() + 'Z'
        thirty_days_iso = thirty_days_ago.isoformat() + 'Z'

        submissions_table = dynamodb.Table(SUBMISSIONS_TABLE)
        comments_table = dynamodb.Table(COMMENTS_TABLE)
        report_events_table = dynamodb.Table(REPORT_EVENTS_TABLE)

        # --- Total posts (count scan) ---
        total_posts = 0
        scan_kwargs = {'Select': 'COUNT'}
        while True:
            resp = submissions_table.scan(**scan_kwargs)
            total_posts += resp.get('Count', 0)
            if 'LastEvaluatedKey' not in resp:
                break
            scan_kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']

        # --- Total comments (count scan) ---
        total_comments = 0
        scan_kwargs = {'Select': 'COUNT'}
        while True:
            resp = comments_table.scan(**scan_kwargs)
            total_comments += resp.get('Count', 0)
            if 'LastEvaluatedKey' not in resp:
                break
            scan_kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']

        # --- Posts by time period ---
        # Scan submissions with timestamp filter for today/week/month counts
        posts_today = 0
        posts_this_week = 0
        posts_this_month = 0
        signups_buckets = defaultdict(int)
        hourly_activity = defaultdict(int)
        user_submission_counts = defaultdict(int)
        reported_items = []

        scan_kwargs = {
            'ProjectionExpression': '#ts, user_id, report_count, #st, #rp',
            'ExpressionAttributeNames': {
                '#ts': 'timestamp',
                '#st': 'status',
                '#rp': 'reports',
            },
        }
        while True:
            resp = submissions_table.scan(**scan_kwargs)
            for item in resp.get('Items', []):
                ts = item.get('timestamp', '')
                if ts >= today_iso:
                    posts_today += 1
                if ts >= week_iso:
                    posts_this_week += 1
                if ts >= month_iso:
                    posts_this_month += 1

                if ts:
                    try:
                        # Extract hour in Philippine Standard Time (UTC+8)
                        dt = datetime.fromisoformat(ts.replace('Z', '+00:00'))
                        pst_hour = (dt.hour + 8) % 24
                        hourly_activity[pst_hour] += 1
                    except Exception:
                        pass

                uid = item.get('user_id')
                if uid:
                    user_submission_counts[uid] += 1

                rc = item.get('report_count', 0)
                if isinstance(rc, (int, float, Decimal)) and rc >= 1:
                    reported_items.append(item)

            if 'LastEvaluatedKey' not in resp:
                break
            scan_kwargs['ExclusiveStartKey'] = resp['LastEvaluatedKey']

        # Build 24-hour time spikes array (00:00 to 23:00 PST)
        time_spikes = []
        for h in range(24):
            time_spikes.append({
                'hour': f"{h:02d}:00",
                'label': f"{h % 12 or 12} {'AM' if h < 12 else 'PM'}",
                'count': hourly_activity.get(h, 0),
            })

        # --- Moderation: reported posts count (any post with reports) ---
        reported_pending = len(reported_items)

        flagged_awaiting_edit = 0
        resp = submissions_table.query(
            IndexName='StatusTimestampIndex',
            KeyConditionExpression=Key('status').eq('FLAGGED'),
            Select='COUNT',
        )
        flagged_awaiting_edit = resp.get('Count', 0)

        # --- Reports over time (last 30 days) ---
        reports_buckets = defaultdict(int)
        report_events = []
        try:
            event_kwargs = {
                'IndexName': 'TimelineIndex',
                'KeyConditionExpression': (
                    Key('event_type').eq('REPORT') &
                    Key('reported_at').gte(thirty_days_iso)
                ),
                'ProjectionExpression': (
                    'report_id, submission_id, reported_user_id, '
                    'reported_at, resolution_action'
                ),
            }
            while True:
                event_resp = report_events_table.query(**event_kwargs)
                report_events.extend(event_resp.get('Items', []))
                if 'LastEvaluatedKey' not in event_resp:
                    break
                event_kwargs['ExclusiveStartKey'] = event_resp['LastEvaluatedKey']
        except Exception as e:
            print(f"Error reading report events timeline: {e}")

        for event in report_events:
            ts = event.get('reported_at', '')
            if ts >= thirty_days_iso:
                reports_buckets[ts[:10]] += 1

        # Fallback for currently active reports that have not been backfilled yet.
        if not report_events:
            for item in reported_items:
                report_list = item.get('reports', [])
                if report_list:
                    for report in report_list:
                        ts = report.get('timestamp', '')
                        if ts >= thirty_days_iso:
                            reports_buckets[ts[:10]] += 1
                else:
                    ts = item.get('timestamp', '')
                    if ts >= thirty_days_iso:
                        date_key = ts[:10]
                        rc = int(item.get('report_count', 1))
                        reports_buckets[date_key] += rc

        # Fill in missing days
        reports_over_time = []
        for i in range(31):
            d = (thirty_days_ago + timedelta(days=i)).strftime('%Y-%m-%d')
            reports_over_time.append({'date': d, 'count': reports_buckets.get(d, 0)})

        # --- Top reported users ---
        user_reports = defaultdict(int)
        posts_removed_by_user = defaultdict(set)
        all_report_events = []
        try:
            event_scan_kwargs = {
                'FilterExpression': Attr('event_type').eq('REPORT'),
                'ProjectionExpression': 'submission_id, reported_user_id, resolution_action',
            }
            while True:
                event_scan_resp = report_events_table.scan(**event_scan_kwargs)
                all_report_events.extend(event_scan_resp.get('Items', []))
                if 'LastEvaluatedKey' not in event_scan_resp:
                    break
                event_scan_kwargs['ExclusiveStartKey'] = event_scan_resp['LastEvaluatedKey']
        except Exception as e:
            print(f"Error reading report events for top users: {e}")

        for event in all_report_events:
            uid = event.get('reported_user_id') or 'unknown'
            user_reports[uid] += 1
            if event.get('resolution_action') == 'PERMANENTLY_DELETED':
                submission_id = event.get('submission_id')
                if submission_id:
                    posts_removed_by_user[uid].add(submission_id)

        if not all_report_events:
            for item in reported_items:
                uid = item.get('user_id', 'unknown')
                rc = item.get('report_count', 0)
                if isinstance(rc, (int, float, Decimal)):
                    user_reports[uid] += int(rc)

        top_user_ids = [
            uid for uid, _ in sorted(user_reports.items(), key=lambda x: x[1], reverse=True)
        ][:5]

        # Resolve user info from Cognito for the top 5
        def _get_user_info(user_id):
            try:
                safe_uid = escape_cognito_filter(user_id)
                resp = cognito.list_users(
                    UserPoolId=USER_POOL_ID,
                    Filter=f'sub = "{safe_uid}"',
                    Limit=1,
                )
                users = resp.get('Users', [])
                if not users:
                    return {}
                attrs = {a['Name']: a['Value'] for a in users[0].get('Attributes', [])}
                return {
                    'username': attrs.get('name') or attrs.get('preferred_username') or users[0].get('Username'),
                    'email': attrs.get('email'),
                    'photo_url': attrs.get('picture'),
                    'cognito_username': users[0].get('Username'),
                }
            except Exception:
                return {}

        top_reported_users = []
        for uid in top_user_ids:
            info = _get_user_info(uid)
            top_reported_users.append({
                'user_id': uid,
                'username': info.get('username'),
                'email': info.get('email'),
                'photo_url': info.get('photo_url'),
                'cognito_username': info.get('cognito_username'),
                'report_count': user_reports[uid],
                'posts_removed': len(posts_removed_by_user.get(uid, set())),
            })

        # --- Total users & signups over time from Cognito ---
        total_users = 0
        role_counts = defaultdict(int)
        pagination_token = None
        while True:
            kwargs = {
                'UserPoolId': USER_POOL_ID,
                'Limit': 60,
            }
            if pagination_token:
                kwargs['PaginationToken'] = pagination_token
            try:
                resp = cognito.list_users(**kwargs)
                for user in resp.get('Users', []):
                    if user.get('UserStatus') == 'UNCONFIRMED':
                        continue
                    total_users += 1

                    # Extract role
                    user_role = 'General User'
                    for attr in user.get('Attributes', []):
                        if attr.get('Name') == 'custom:role':
                            val = (attr.get('Value') or '').strip()
                            if val:
                                user_role = val
                    role_counts[user_role] += 1

                    created = user.get('UserCreateDate')
                    if created:
                        date_key = created.strftime('%Y-%m-%d')
                        if date_key >= thirty_days_ago.strftime('%Y-%m-%d'):
                            signups_buckets[date_key] += 1
                pagination_token = resp.get('PaginationToken')
                if not pagination_token:
                    break
            except Exception:
                break

        # Format role distribution
        role_distribution = []
        for r_name, r_cnt in sorted(role_counts.items(), key=lambda x: x[1], reverse=True):
            role_distribution.append({'role': r_name, 'count': r_cnt})

        # Activity tiers from submission counts
        power_users = sum(1 for c in user_submission_counts.values() if c >= 5)
        active_users = sum(1 for c in user_submission_counts.values() if 2 <= c < 5)
        single_post_users = sum(1 for c in user_submission_counts.values() if c == 1)
        passive_users = max(0, total_users - len(user_submission_counts))

        activity_tiers = [
            {'tier': 'Power Contributors (5+ posts)', 'count': power_users},
            {'tier': 'Active Contributors (2-4 posts)', 'count': active_users},
            {'tier': 'Single-Post Users (1 post)', 'count': single_post_users},
            {'tier': 'Explorers / Observers (0 posts)', 'count': passive_users},
        ]

        # Fill in missing days for signups
        signups_over_time = []
        for i in range(31):
            d = (thirty_days_ago + timedelta(days=i)).strftime('%Y-%m-%d')
            signups_over_time.append({'date': d, 'count': signups_buckets.get(d, 0)})

        # --- Dataset composition by species ---
        dataset_by_species = defaultdict(int)
        verified_count = 0
        candidate_count = 0
        pending_count = 0
        total_review_seconds = 0
        reviewed_count = 0

        scan_kwargs2 = {
            'ProjectionExpression': '#st, dataset_folder, verified_at, #ts, verification_approvals, verification_rejections',
            'ExpressionAttributeNames': {'#st': 'status', '#ts': 'timestamp'},
        }
        while True:
            resp2 = submissions_table.scan(**scan_kwargs2)
            for item in resp2.get('Items', []):
                st = item.get('status', '')
                if st == 'MERGED_TO_DATASET':
                    folder = item.get('dataset_folder', 'Unknown')
                    dataset_by_species[folder] += 1
                if st == 'VERIFIED':
                    verified_count += 1
                    # avg review time: verified_at - timestamp
                    try:
                        submitted = item.get('timestamp', '')
                        verified_at_ts = item.get('verified_at')
                        if submitted and verified_at_ts:
                            from datetime import timezone
                            t0 = datetime.fromisoformat(submitted.replace('Z', '+00:00'))
                            if isinstance(verified_at_ts, (int, float)):
                                t1 = datetime.fromtimestamp(float(verified_at_ts), tz=timezone.utc)
                            else:
                                t1 = datetime.fromisoformat(str(verified_at_ts).replace('Z', '+00:00'))
                            diff = (t1 - t0).total_seconds()
                            if 0 < diff < 86400 * 365:
                                total_review_seconds += diff
                                reviewed_count += 1
                    except Exception:
                        pass
                if st == 'CANDIDATE':
                    candidate_count += 1
                if st == 'PENDING':
                    pending_count += 1
            if 'LastEvaluatedKey' not in resp2:
                break
            scan_kwargs2['ExclusiveStartKey'] = resp2['LastEvaluatedKey']

        dataset_composition = sorted(
            [{'species': k, 'count': v} for k, v in dataset_by_species.items()],
            key=lambda x: x['count'], reverse=True
        )
        total_dataset_samples = sum(v for v in dataset_by_species.values())
        avg_review_hours = round(total_review_seconds / max(reviewed_count, 1) / 3600, 1)

        # --- Expert consensus rate ---
        consensus_count = 0
        split_count = 0
        resp3 = submissions_table.query(
            IndexName='StatusTimestampIndex',
            KeyConditionExpression=Key('status').eq('CANDIDATE'),
            ProjectionExpression='verification_approvals, verification_rejections',
        )
        for item in resp3.get('Items', []):
            approvals = int(item.get('verification_approvals', 0))
            rejections = int(item.get('verification_rejections', 0))
            if approvals + rejections >= 2:
                if rejections == 0:
                    consensus_count += 1
                else:
                    split_count += 1

        total_voted = consensus_count + split_count
        consensus_rate = round(consensus_count / max(total_voted, 1) * 100, 1)

        # --- Pending verifications count ---
        pending_verifications = 0
        try:
            ver_table = dynamodb.Table(VERIFICATIONS_TABLE)
            ver_resp = ver_table.scan(
                FilterExpression=Attr('status').eq('PENDING'),
                Select='COUNT',
            )
            pending_verifications = ver_resp.get('Count', 0)
        except Exception:
            pass

        # --- In-Field AI Accuracy Telemetry ---
        feedback_table_name = os.environ.get('FEEDBACK_TABLE', 'PlanToxiFindScanFeedback')
        ai_accuracy_data = None
        try:
            fb_table = dynamodb.Table(feedback_table_name)
            fb_resp = fb_table.scan(Limit=1000)
            items = fb_resp.get('Items', [])
            
            if items:
                total_vals = len(items)
                correct_count = sum(1 for item in items if item.get('is_correct') is True)
                overall_acc = round((correct_count / total_vals) * 100, 1)
                
                high_conf_items = [i for i in items if float(i.get('confidence', 0)) >= 0.70]
                high_conf_acc = round(
                    (sum(1 for i in high_conf_items if i.get('is_correct') is True) / max(len(high_conf_items), 1)) * 100, 1
                )
                
                brackets = [
                    {'bracket': '80% - 100%', 'min': 0.80, 'max': 1.01},
                    {'bracket': '60% - 79%', 'min': 0.60, 'max': 0.80},
                    {'bracket': '40% - 59%', 'min': 0.40, 'max': 0.60},
                    {'bracket': '< 40%', 'min': 0.0, 'max': 0.40},
                ]
                calibration_brackets = []
                for b in brackets:
                    b_items = [i for i in items if b['min'] <= float(i.get('confidence', 0)) < b['max']]
                    b_count = len(b_items)
                    b_correct = sum(1 for i in b_items if i.get('is_correct') is True)
                    b_acc = round((b_correct / max(b_count, 1)) * 100, 1) if b_count > 0 else 0.0
                    calibration_brackets.append({
                        'bracket': b['bracket'],
                        'sample_count': b_count,
                        'accuracy_rate': b_acc,
                    })
                    
                def _canonical_species(name: str) -> str:
                    if not name:
                        return 'Unknown'
                    cleaned = name.replace('_', ' ').strip()
                    parts = cleaned.split()
                    if len(parts) >= 2:
                        return f"{parts[0].capitalize()} {' '.join(p.lower() for p in parts[1:])}"
                    elif len(parts) == 1:
                        return parts[0].capitalize()
                    return cleaned

                species_map = defaultdict(lambda: {'total': 0, 'correct': 0})
                for i in items:
                    spec = _canonical_species(i.get('predicted_species', 'Unknown'))
                    species_map[spec]['total'] += 1
                    if i.get('is_correct') is True:
                        species_map[spec]['correct'] += 1
                
                species_performance = []
                for spec, s_data in sorted(species_map.items(), key=lambda x: x[1]['total'], reverse=True)[:15]:
                    species_performance.append({
                        'species': spec,
                        'total_scans': s_data['total'],
                        'correct_count': s_data['correct'],
                        'accuracy_rate': round((s_data['correct'] / s_data['total']) * 100, 1),
                    })
                    
                recent_feedback = []
                for i in sorted(items, key=lambda x: x.get('timestamp', ''), reverse=True)[:10]:
                    recent_feedback.append({
                        'id': i.get('feedback_id', ''),
                        'timestamp': i.get('timestamp', ''),
                        'species': _canonical_species(i.get('predicted_species', '')),
                        'confidence': float(i.get('confidence', 0)),
                        'is_correct': bool(i.get('is_correct', True)),
                    })
                    
                ai_accuracy_data = {
                    'overall_accuracy': overall_acc,
                    'total_validations': total_vals,
                    'high_confidence_accuracy': high_conf_acc,
                    'mismatches_reported': total_vals - correct_count,
                    'calibration_brackets': calibration_brackets,
                    'species_performance': species_performance,
                    'recent_feedback': recent_feedback,
                }
        except Exception as e:
            print(f"Feedback table query skipped or empty: {e}")

        return cors_response(200, {
            'overview': {
                'total_users': total_users,
                'total_posts': total_posts,
                'total_comments': total_comments,
                'posts_today': posts_today,
                'posts_this_week': posts_this_week,
                'posts_this_month': posts_this_month,
                'signups_over_time': signups_over_time,
                'time_spikes': time_spikes,
                'user_demographics': {
                    'role_distribution': role_distribution,
                    'activity_tiers': activity_tiers,
                },
            },
            'moderation': {
                'reported_pending': reported_pending,
                'flagged_awaiting_edit': flagged_awaiting_edit,
                'reports_over_time': reports_over_time,
                'top_reported_users': top_reported_users,
            },
            'dataset': {
                'total_samples': total_dataset_samples,
                'species_count': len(dataset_by_species),
                'composition': dataset_composition,
                'verified_submissions': verified_count,
                'candidate_submissions': candidate_count,
                'pending_submissions': pending_count,
                'avg_review_hours': avg_review_hours,
                'consensus_rate': consensus_rate,
                'pending_verifications': pending_verifications,
            },
            'ai_accuracy': ai_accuracy_data,
        })
    except Exception as e:
        print(f"Error getting analytics: {e}")
        return cors_response(500, {'error': 'Failed to get analytics data'})
