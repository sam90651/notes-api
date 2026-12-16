import json
import uuid
import boto3

table = boto3.resource("dynamodb").Table("notes")

def lambda_handler(event, context):
    if event["routeKey"] == "POST /notes":
        body = json.loads(event["body"])
        note = {"id": str(uuid.uuid4())[:8], "text": body["text"]}
        table.put_item(Item=note)
        return {"statusCode": 201, "body": json.dumps(note)}

    items = table.scan()["Items"]
    return {"statusCode": 200, "body": json.dumps({"version": "v3", "notes": items})}
