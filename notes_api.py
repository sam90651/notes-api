import urllib.parse
import uuid
import boto3

table = boto3.resource("dynamodb").Table("notes")
sns = boto3.client("sns")

TOPIC_ARN = "arn:aws:sns:us-east-2:799578713154:file-uploads"

def lambda_handler(event, context):
    for record in event["Records"]:
        key = urllib.parse.unquote_plus(record["s3"]["object"]["key"])
        size = record["s3"]["object"]["size"]

        note = {"id": str(uuid.uuid4())[:8], "text": f"file uploaded: {key} ({size} bytes)"}
        table.put_item(Item=note)

        sns.publish(
            TopicArn=TOPIC_ARN,
            Subject="New file uploaded",
            Message=f"{key} was uploaded ({size} bytes). Note id: {note['id']}",
        )
        print(f"saved note and sent email for {key}")

    return "ok"
