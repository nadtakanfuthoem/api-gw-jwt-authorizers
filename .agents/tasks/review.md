# SAM template for a REST API secured by an Auth0 JWT authorizer

Plain `AWS::ApiGateway::*` resources define a JWT authorizer (RS256, Auth0 issuer and audience as parameters). `GET /orders` requires `orders:read` and `POST /orders` requires `orders:write`. Both methods use Lambda proxy integration to a small Python function, and a test script checks the 401/403/200 matrix. The template matches the blog's IaC section. Nothing was deployed, so runtime behavior is unexercised.

Watch for: (1) the Deployment refreshes only on parameter or `DeploymentVersion` changes, not on arbitrary template edits (confirmed, documented, non-blocking). (2) `sam validate --lint` fails with E3002/E3030 from an outdated cfn-lint schema (confirmed in verification.md, non-blocking). (3) Runtime behavior is unverified (confirmed).

**Verdict**: APPROVED

## High-level view

The template uses RestApi, Resource, Authorizer (Type JWT, `method.request.header.Authorization`, RS256, one issuer, one audience), two methods with `AuthorizationType: JWT` and per-method scopes, and an AWS_PROXY integration. The invoke permission is scoped to this API's ARN. `Stage` defaults to `test` and the `ApiUrl` output is present. Issuer and audience are required parameters with no defaults, so no tenant or secret is committed. The issuer parameter enforces a trailing slash via `AllowedPattern`, and the README explains the Auth0 trailing slash and regional-domain quirk.

Redeploys are driven by a Deployment description that embeds `DeploymentVersion`, issuer and audience, with `DependsOn` on both methods. Edits to scopes or authorizer settings need a manual version bump, which the README states.

`scripts/test.sh` validates env vars, fetches two tokens, runs the four checks with PASS/FAIL output, and exits 1 on failure (2 on setup errors). Secrets come from env only.

<details>
<summary>Issues (3)</summary>

1. **Deployment refresh is partial** (confirmed, non-blocking) — scope or authorizer edits without a parameter change do not redeploy. Bump `DeploymentVersion`, as the README already says.
2. **Lint failures on JWT schema** (confirmed, non-blocking) — `sam validate --lint` reports E3002/E3030 on older cfn-lint. `samconfig.toml` sets `lint = true`, so `sam validate` fails until cfn-lint is upgraded. Consider a README note on the minimum version.
3. **Client secret on curl command line** (possible, non-blocking) — `curl -u id:secret` is visible in the process list during the run. Acceptable for a local test script.

</details>

<details>
<summary>Details</summary>

## Deployment refresh and the manual version bump

The Deployment has `DependsOn: [GetOrders, PostOrders]`, so it is created after the methods. Its only changing inputs are the Description string (version, issuer, audience). Changing the authorizer or method properties alone leaves the Deployment unchanged, so the stage keeps serving the old config. The `DeploymentVersion` parameter plus README guidance covers this. A stricter alternative is a hash-based logical ID, which CloudFormation can't do natively.

## Lint failure on the JWT type

verification.md shows the only lint errors are the schema not knowing `Type: JWT` and `JwtConfiguration`. The syntax follows the blog. Because `samconfig.toml` enables lint on validate, users on older tooling will see the failure. The README mentions this briefly in Considerations.

## Test script coverage

The four checks map exactly to the requested matrix. Not tested: the script itself was never run, and shellcheck was not available. Reader POST relies on Auth0 granting the reader app only `orders:read`, which the README setup describes.

</details>

<details>
<summary>File map</summary>

- template.yaml: REST API, JWT authorizer, methods, Lambda, permission, deployment, stage, outputs
- src/orders/app.py: echoes method, iss, sub
- samconfig.toml: stack name and deploy defaults
- scripts/test.sh: 4-check test with env-only secrets
- README.md: Auth0 setup, deploy, test, cleanup
- .gitignore: `.aws-sam/`, `.env`

</details>
