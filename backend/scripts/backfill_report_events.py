import argparse
import hashlib
import os

import boto3
from botocore.exceptions import ClientError


def stable_report_id(submission_id, report):
    existing = report.get('report_id')
    if existing:
        return str(existing)

    raw = '|'.join([
        str(submission_id or ''),
        str(report.get('reporter_id') or ''),
        str(report.get('timestamp') or ''),
        str(report.get('reason') or ''),
    ])
    digest = hashlib.sha1(raw.encode('utf-8')).hexdigest()[:24]
    return f'backfill-{digest}'


def main():
    parser = argparse.ArgumentParser(
        description='Backfill durable report events from active submission reports.'
    )
    parser.add_argument('--region', default=os.environ.get('AWS_REGION', 'ap-southeast-1'))
    parser.add_argument('--submissions-table', default='PlanToxiFindSubmissions')
    parser.add_argument('--report-events-table', default='PlanToxiFindReportEvents')
    parser.add_argument('--dry-run', action='store_true')
    args = parser.parse_args()

    dynamodb = boto3.resource('dynamodb', region_name=args.region)
    submissions = dynamodb.Table(args.submissions_table)
    report_events = dynamodb.Table(args.report_events_table)

    scanned = 0
    reports_seen = 0
    inserted = 0
    skipped = 0

    scan_kwargs = {
        'ProjectionExpression': 'submission_id, user_id, reports, #ts',
        'ExpressionAttributeNames': {'#ts': 'timestamp'},
    }

    while True:
        response = submissions.scan(**scan_kwargs)
        for item in response.get('Items', []):
            scanned += 1
            submission_id = item.get('submission_id')
            reported_user_id = item.get('user_id') or 'unknown'

            for report in item.get('reports') or []:
                reports_seen += 1
                report_id = stable_report_id(submission_id, report)
                event = {
                    'report_id': report_id,
                    'event_type': 'REPORT',
                    'submission_id': submission_id,
                    'reported_user_id': reported_user_id,
                    'reporter_id': report.get('reporter_id') or 'unknown',
                    'reason': report.get('reason') or '',
                    'reported_at': report.get('timestamp') or item.get('timestamp') or '1970-01-01T00:00:00Z',
                }

                if args.dry_run:
                    inserted += 1
                    continue

                try:
                    report_events.put_item(
                        Item=event,
                        ConditionExpression='attribute_not_exists(report_id)',
                    )
                    inserted += 1
                except ClientError as e:
                    if e.response.get('Error', {}).get('Code') == 'ConditionalCheckFailedException':
                        skipped += 1
                    else:
                        raise

        if 'LastEvaluatedKey' not in response:
            break
        scan_kwargs['ExclusiveStartKey'] = response['LastEvaluatedKey']

    mode = 'dry-run' if args.dry_run else 'write'
    print(
        f'Backfill complete ({mode}): '
        f'{scanned} submissions scanned, {reports_seen} reports seen, '
        f'{inserted} inserted, {skipped} skipped.'
    )


if __name__ == '__main__':
    main()
