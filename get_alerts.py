import json
import os
import logging
from decimal import Decimal
import boto3
from boto3.dynamodb.conditions import Attr

logger = logging.getLogger()
logger.setLevel(logging.INFO)

dynamodb = boto3.resource('dynamodb')
TABLE_NAME = os.environ.get('DYNAMO_TABLE')

def respond(status, body):
    return {
        'statusCode': status,
        'headers': {
            'Content-Type': 'application/json',
            'Access-Control-Allow-Origin': '*'
        },
        'body': json.dumps(body, default=_decimal_default)
    }


def _decimal_default(obj):
    if isinstance(obj, Decimal):
        if obj % 1 == 0:
            return int(obj)
        return float(obj)
    raise TypeError


def lambda_handler(event, context):
    try:
        table = dynamodb.Table(TABLE_NAME)
        params = event.get('queryStringParameters') or {}
        status = params.get('status')

        if status:
            result = table.scan(FilterExpression=Attr('status').eq(status.upper()))
        else:
            result = table.scan()

        items = result.get('Items', [])
        items.sort(key=lambda x: x.get('timestamp', ''), reverse=True)
        return respond(200, items)
    except Exception as exc:
        logger.exception('Failed to fetch alerts')
        return respond(500, {'error': str(exc)})
