import os
import json
import logging
from datetime import datetime, timezone
from decimal import Decimal
import boto3

logger = logging.getLogger()
logger.setLevel(logging.INFO)

dynamodb = boto3.resource('dynamodb')
sns = boto3.client('sns')
TABLE_NAME = os.environ.get('DYNAMO_TABLE')
SNS_TOPIC_ARN = os.environ.get('SNS_TOPIC_ARN')

class DecimalEncoder(json.JSONEncoder):
    def default(self, obj):
        if isinstance(obj, Decimal):
            if obj % 1 == 0:
                return int(obj)
            return float(obj)
        return super().default(obj)


def respond(status, body):
    return {
        'statusCode': status,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*'
        },
        'body': json.dumps(body, cls=DecimalEncoder)
    }


def lambda_handler(event, context):
    try:
        body = event.get('body')
        if isinstance(body, str):
            body = json.loads(body)
        if not isinstance(body, dict):
            raise ValueError('Invalid JSON body')

        now = datetime.now(timezone.utc)
        item = {
            'id': body.get('id', f'SOS-{int(now.timestamp())}'),
            'name': body.get('name', 'Unknown Victim'),
            'phone': body.get('phone', 'N/A'),
            'type': body.get('type', 'UNKNOWN'),
            'severity': body.get('severity', 'MODERATE'),
            'lat': Decimal(str(body.get('lat', 0))),
            'lng': Decimal(str(body.get('lng', 0))),
            'timestamp': body.get('timestamp', now.isoformat()),
            'status': body.get('status', 'ACTIVE'),
            'ttl': int(now.timestamp()) + 7 * 24 * 60 * 60
        }

        table = dynamodb.Table(TABLE_NAME)
        table.put_item(Item=item)

        sns.publish(
            TopicArn=SNS_TOPIC_ARN,
            Subject='ResQ Cloud SOS Alert',
            Message=json.dumps(item, cls=DecimalEncoder)
        )

        return respond(200, {'message': 'SOS alert received', 'alert': item})

    except Exception as exc:
        logger.exception('Failed to process SOS alert')
        return respond(500, {'error': str(exc)})
