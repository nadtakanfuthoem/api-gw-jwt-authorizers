# Books API with an API Gateway JWT authorizer (Auth0)

SAM project based on the AWS blog
[Securing REST APIs with JWT authorizers in Amazon API Gateway](https://aws.amazon.com/blogs/compute/securing-rest-apis-with-jwt-authorizers-in-amazon-api-gateway/).
`GET /books` requires scope `books:read`, `POST /books` requires `books:write`. A Python Lambda (proxy integration) echoes the HTTP method and the token's `iss` and `sub` claims.

Auth0's free plan works as the issuer. It needs no credit card and supports machine-to-machine (M2M) client credentials.

## 1. Auth0 setup (free plan)

1. Sign up at <https://auth0.com> and create a tenant.
2. **Applications > APIs > Create API**. Set an **Identifier** (for example `https://books.example.com`). This is the audience. Signing algorithm: RS256.
3. Open the API > **Permissions** > **Add Permissions**: add `books:read` and `books:write`.
4. **Applications > Create Application > Machine to Machine**, twice:
   - `books-reader`: authorize it for the API and grant only `books:read`.
   - `books-writer`: authorize it for the API and grant `books:read` and `books:write`.
   (You can change these under the API's **Machine to Machine Applications** tab.)
5. Note each app's Client ID and Client Secret (Settings tab).

The free plan allows about 1,000 M2M tokens per month. Cache tokens until they expire instead of requesting one per call.

### Find the exact issuer

The issuer must equal the token's `iss` claim exactly, including the trailing slash. It is `https://<tenant>.auth0.com/`, and may include a region code (`https://<tenant>.us.auth0.com/`). To confirm, request a token and paste it into <https://jwt.io>, then copy `iss`. Token URL: `https://<tenant>.<region>.auth0.com/oauth/token`.

Request a token (Auth0 requires `audience`):

```bash
curl -s -X POST "$TOKEN_URL" -H "Content-Type: application/x-www-form-urlencoded" \
  --data-urlencode client_id="$READER_ID" --data-urlencode client_secret="$READER_SECRET" \
  --data-urlencode grant_type=client_credentials \
  --data-urlencode audience="$AUDIENCE" --data-urlencode scope=books:read | jq -r .access_token
```

## 2. Deploy

Requires the AWS SAM CLI and AWS credentials.

```bash
sam build
sam deploy --guided \
  --parameter-overrides Auth0Issuer=https://YOUR_TENANT.us.auth0.com/ Auth0Audience=https://books.example.com
```

Later deploys: `sam deploy --parameter-overrides Auth0Issuer=... Auth0Audience=...`.

Optional parameters: `StageName` (default `test`) and `DeploymentVersion` (default `1`). API Gateway authorizer and method changes only take effect in a new deployment. The deployment description includes the issuer and audience, so changing those redeploys. For other authorizer or method edits, bump `DeploymentVersion`.

The `ApiUrl` stack output is the URL to call.

## 3. Test

```bash
export API_URL=<ApiUrl output>
export TOKEN_URL=https://YOUR_TENANT.us.auth0.com/oauth/token
export AUDIENCE=https://books.example.com
export READER_ID=... READER_SECRET=... WRITER_ID=... WRITER_SECRET=...
./scripts/test.sh
```

Checks: no token returns 401, reader POST returns 403, reader GET returns 200, writer POST returns 200. Put secrets in your shell or an untracked `.env`, never in the repo.

## 4. Clean up

```bash
sam delete --stack-name books-jwt-auth0
```

Then delete the API and the two applications in Auth0 if you no longer need them.

## Migrating from the earlier orders version
The stack name changed to `books-jwt-auth0`, so deploying creates a new stack. Remove an existing `orders-jwt-auth0` stack separately with `sam delete --stack-name orders-jwt-auth0`.

Auth0 identifiers cannot be renamed. Create a NEW API with identifier `https://books.example.com` and permissions `books:read` and `books:write`. Authorize the reader app with `books:read` and the writer app with both permissions.

## Troubleshooting
- `Client has not been granted scopes: X` means the app is not authorized for the API with permission X ticked. Fix it under Applications > APIs > your API > Machine to Machine Applications tab.
- curl `sslv3 alert handshake failure` usually means a wrong or malformed `TOKEN_URL` hostname. Check it with `printf '%q\n' "$TOKEN_URL"` and use the Domain from the app's Settings tab.
- Credentials are sent in the form body (Auth0's default `Post` token endpoint auth method), not with HTTP Basic (`-u`).

## Considerations

- JWT authorizers do not check revocation. A token is valid until it expires, so use short lifetimes.
- The token header must carry a `kid`. Auth0 RS256 tokens do.
- Scopes are read from the `scope` or `scp` claim. Auth0 M2M access tokens put granted permissions in `scope`. If `scope` is missing, check that the app is authorized for the API with the scopes.
- API Gateway caches signing keys for about 60 minutes and allows 60 seconds of clock skew.
- The issuer URL must be publicly reachable. JWT authorizers are available in all commercial AWS Regions, GovCloud, and China Regions. Check that your `cfn-lint`/SAM CLI versions know the `JWT` authorizer type if linting complains.
- HMAC and `alg: none` tokens are rejected. Only RS256 is configured here.
