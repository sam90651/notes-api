#!/bin/bash
# Deploys notes-api to Lambda with a CodeDeploy canary. Run by CodeBuild.
set -euo pipefail

FUNCTION=notes-api
ALIAS=live
APP=notes-api-app
GROUP=notes-api-dg

echo "== 1. Package the code"
zip -q function.zip notes_api.py

echo "== 2. Upload the code and publish a new version"
TARGET=$(aws lambda update-function-code --function-name "$FUNCTION" \
  --zip-file fileb://function.zip --publish --query Version --output text)

echo "== 3. Find the version '$ALIAS' points to right now"
CURRENT=$(aws lambda get-alias --function-name "$FUNCTION" --name "$ALIAS" \
  --query FunctionVersion --output text)
echo "   $ALIAS is on version $CURRENT, new version is $TARGET"

if [ "$CURRENT" = "$TARGET" ]; then
  echo "   Code has not changed, nothing to deploy"
  exit 0
fi

echo "== 4. Write the AppSpec"
python3 - "$FUNCTION" "$ALIAS" "$CURRENT" "$TARGET" > revision.json <<'PY'
import json, sys
fn, alias, cur, tgt = sys.argv[1:]
appspec = {"version": 0.0, "Resources": [{"notesApi": {
    "Type": "AWS::Lambda::Function",
    "Properties": {"Name": fn, "Alias": alias, "CurrentVersion": cur, "TargetVersion": tgt}}}]}
print(json.dumps({"revisionType": "AppSpecContent", "appSpecContent": {"content": json.dumps(appspec)}}))
PY
cat revision.json

echo "== 5. Start CodeDeploy and wait for the canary"
DEPLOYMENT_ID=$(aws deploy create-deployment --application-name "$APP" \
  --deployment-group-name "$GROUP" --revision file://revision.json \
  --query deploymentId --output text)
echo "   Deployment $DEPLOYMENT_ID started"
aws deploy wait deployment-successful --deployment-id "$DEPLOYMENT_ID"
echo "== Deployment succeeded: $ALIAS now points to version $TARGET"
