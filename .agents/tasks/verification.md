# Verification

## Ran
- `sam validate --lint`: fails with E3002 (`JwtConfiguration` not allowed on `AWS::ApiGateway::Authorizer`) and E3030 (`JWT` not in COGNITO_USER_POOLS/REQUEST/TOKEN). Both come from the installed cfn-lint schema predating JWT authorizers. The syntax matches the blog's "Defining JWT authorizers as infrastructure as code" section (Type: JWT, IdentitySource, JwtConfiguration.DefaultAlgorithms/Issuers[].Issuer/Audiences, method AuthorizationType: JWT, AuthorizerId via GetAtt, AuthorizationScopes). No other lint errors were reported. Upgrading cfn-lint/SAM CLI should clear these.
- `bash -n scripts/test.sh`: OK. shellcheck not installed (not run).
- `python3 -m py_compile src/orders/app.py`: OK.

## Assumptions
- Plain `AWS::ApiGateway::*` resources are used because `AWS::Serverless::Api` has no JWT support.
- Lambda permission SourceArn uses `/*/*/orders` (any stage, GET/POST on /orders) to avoid a circular dependency with the stage.
- Redeploy on change: deployment Description embeds `DeploymentVersion`, issuer and audience. Other authorizer/method edits need `DeploymentVersion` bumped.
- Lambda on arm64, Python 3.12, default SAM-generated execution role (basic logging only).

## Not verified
- No deployment to AWS; real 401/403/200 behavior, Auth0 token flow and `scripts/test.sh` execution were not exercised.
- `sam build` was not run.
