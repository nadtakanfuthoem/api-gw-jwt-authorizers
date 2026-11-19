import json


def lambda_handler(event, context):
    claims = (event.get("requestContext") or {}).get("authorizer", {}).get("claims", {})
    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(
            {
                "method": event.get("httpMethod"),
                "issuer": claims.get("iss"),
                "subject": claims.get("sub"),
            }
        ),
    }
