# CloudCart | Azure DevOps portfolio

CloudCart is a containerized storefront with a React shopping cart, a FastAPI catalog API and PostgreSQL. The project follows the same two application images from local Docker Compose tests through Azure Container Registry (ACR) to two Azure deployment targets.

**GitHub Actions and Azure DevOps automate releases to Azure Container Apps.** An operator provisions Azure Kubernetes Service (AKS) with Terraform and deploys the application manually with Helm. The two paths demonstrate different approaches to release ownership, networking, identity and recovery.

This is a development and interview demonstration project. **The temporary Azure environment will be decommissioned after the demonstration.** Recorded results describe past tests. They provide no production availability guarantee.

[Run locally](#local-setup-with-docker-compose) · [Architecture](docs/architecture.md) · [Deployment evidence](docs/day-4.md) · [AKS and Helm tests](docs/day-5.md) · [Demo guide](#screenshots-and-demonstration)

## Project objectives

- Package the frontend and API once per release and trace both images to a source revision.
- Validate the database-backed request path before publishing and after deployment.
- Keep PostgreSQL private across regions and authenticate Azure workloads without long-lived client secrets.
- Separate infrastructure changes from application releases and practice recovery on both platforms.

## System architecture

```mermaid
flowchart TB
  GH["GitHub Actions"] --> CI["Compose tests and main-branch builds"]
  AD["Azure DevOps · manual start"] --> CI
  CI -->|Push image pair| ACR["Azure Container Registry"]
  CI -->|After publication| CD["Automated Container Apps rollout"]
  subgraph US["East US · Container Apps"]
    F["React and NGINX"] -->|Internal HTTP| B["FastAPI"]
    F -. Logs .-> L["Azure Monitor · Log Analytics"]
    B -. Logs .-> L
  end
  subgraph US2["East US 2"]
    subgraph AKS["AKS · Helm release"]
      KF["Frontend Service and pods"] -->|ClusterIP| KB["Backend Service and pods"]
    end
    DB["Private PostgreSQL 16 Flexible Server"]
    KB -->|Regional peering| DB
  end
  Browser["Browser"] -->|HTTPS| F
  CD --> F
  CD --> B
  Operator["Operator"] -->|Manual Helm release| AKS
  Operator -->|Local port forward| KF
  ACR -. Image pulls .-> F
  ACR -. Image pulls .-> B
  ACR -. Image pulls .-> AKS
  B -->|Global VNet peering| DB
  Vault["Key Vault"] -. Managed identity .-> B
  Vault -. Workload identity and CSI .-> KB
  DNS["Private DNS zone"] -. Resolution .-> B
  DNS -. Resolution .-> KB
```

The browser calls `/api/products` on the storefront origin. [NGINX](app/frontend/nginx.conf) forwards the request to the internal [FastAPI service](app/backend/main.py), which queries PostgreSQL through Psycopg. Both Azure deployments share a database. They have separate entry points and no automatic failover between them.

## Technology stack

| Layer | Implementation |
| --- | --- |
| Application | React, Vite, NGINX, Python, FastAPI, Psycopg, PostgreSQL 16 |
| Packaging and delivery | Docker, Compose, ACR, GitHub Actions, Azure Pipelines |
| Infrastructure | Terraform, AzureRM, Azure Blob Storage, Azure Bicep |
| Compute | Container Apps Consumption, AKS, Kubernetes, Helm 4 |
| Network and security | VNet peering, private DNS, Microsoft Entra ID, Azure RBAC, Key Vault, Secrets Store CSI driver |
| Operations | Azure Monitor, Log Analytics, HTTP probes, Bash validation, OpenAI Codex |

## Repository structure

```text
.github/workflows/ci.yml         GitHub Actions workflow
app/
  backend/                       FastAPI application and Dockerfile
  frontend/                      React storefront, NGINX and Dockerfile
azure-pipelines.yml              Azure DevOps multistage pipeline
compose.yaml                     Local three-service stack
database/init.sql                Product schema and seed data
docs/                            Architecture, deployment and review notes
infrastructure/
  bicep/                         Subscription entry point and local modules
  terraform/
    environments/                foundation, dev and aks roots
    modules/                     resource-group, acr, network and aks
kubernetes/
  manifests/                     Standalone Kubernetes resources
  helm/cloudcart/                Chart, templates and release values
scripts/validate-repo.sh         Local infrastructure checks
```

## Local setup with Docker Compose

Install Docker with Compose v2 and curl. From the repository root, copy the [environment template](.env.example) if you do not already have a local configuration.

```bash
cp -n .env.example .env
```

Set `POSTGRES_DB`, `POSTGRES_USER` and `POSTGRES_PASSWORD` in the ignored `.env` file. Choose a unique local password. Keep the file out of version control.

```bash
docker compose config --quiet
docker compose up -d --build
docker compose ps
curl -fsS --retry 20 --retry-all-errors --retry-delay 3 http://127.0.0.1:8000/ready
curl -fsS http://127.0.0.1:5173/healthz
curl -fsS http://127.0.0.1:5173/api/products
```

Open [the storefront](http://127.0.0.1:5173), add a product to the cart and compare the catalog with the API response. A fresh database contains six products. [Compose](compose.yaml) waits for PostgreSQL health before starting the API and binds both application ports to loopback.

Run `docker compose down` to stop the stack. The named volume persists. [Initialization SQL](database/init.sql) runs only on an empty data directory. Use `docker compose down -v` only when deliberately discarding local database contents.

## Azure infrastructure provisioning with Terraform

The repository captures a specific development deployment. Before reusing it, authenticate to the intended Azure subscription, confirm permissions for resource and role assignments, and prepare a private Blob backend. Review environment-specific backend settings, registry references, image tags, regional quota, cluster version and Helm values. The checked-in names and image tags depend on the original environment.

### Reusable modules and remote state

| Apply order | Terraform root | Responsibilities | Blob key |
| --- | --- | --- | --- |
| 1 | [foundation](infrastructure/terraform/environments/foundation/) | Shared and development resource groups, Basic ACR with admin access disabled | `foundation.tfstate` |
| 2 | [dev](infrastructure/terraform/environments/dev/) | Application network, database network, PostgreSQL, Key Vault, managed identity, Log Analytics and Container Apps | `dev.tfstate` |
| 3 | [aks](infrastructure/terraform/environments/aks/) | Dedicated network, cluster, peering, DNS link and backend federation | `aks.tfstate` |

The [modules](infrastructure/terraform/modules/) encapsulate resource groups, ACR, application networking and AKS. Each root uses the AzureRM backend with Entra authentication through the operator's Azure CLI session. Separate keys in the `tfstate` container isolate lifecycles. Blob leases lock state during writes. Protect state and saved plans because they can contain generated secrets.

### Operator workflow

Run the following sequence for one root at a time. Review the plan before applying it. Replace `foundation` with `dev` and then `aks` only when their dependencies are ready.

```bash
root=infrastructure/terraform/environments/foundation
terraform -chdir="$root" init
terraform -chdir="$root" validate
terraform -chdir="$root" plan -out=review.tfplan
terraform -chdir="$root" apply review.tfplan
```

After foundation, publish both images to ACR and align the development image tag before creating the apps. A first deployment needs images before the pipeline can update existing apps. The original cloud database was initialized interactively from a network with private access. Ensure the schema and seed data exist before expecting the product smoke test to pass. The AKS root looks up the existing registry, vault, database VNet and DNS zone.

## Azure Bicep implementation

[main.bicep](infrastructure/bicep/main.bicep) runs at subscription scope. It invokes a [resource group module](infrastructure/bicep/modules/resource-group.bicep) and optionally deploys a [Basic registry](infrastructure/bicep/modules/acr.bicep) at resource group scope. The registry depends on the group, disables admin access and defaults to being skipped through `deployRegistry=false`.

The [infrastructure exercise](docs/day-02-infrastructure.md) records a what-if preview and subscription deployment. Bicep demonstrates the foundation pattern. Terraform owns the wider runtime topology. Keep the two deployment scopes separate to avoid competing resource ownership.

## GitHub Actions CI/CD pipeline

[The workflow](.github/workflows/ci.yml) runs on pushes to main, pull requests targeting main and manual dispatches.

1. **Validate** builds the Compose stack, checks API liveness and database readiness, loads the frontend and asserts six products through NGINX. Failure logs and teardown run within the job.
2. **Publish** runs after successful validation on main outside pull requests. It authenticates through OIDC and pushes Linux AMD64 frontend and backend images tagged with the commit SHA.
3. **Deploy** updates the backend and then the frontend, waits for both latest revisions to become ready and tests the public frontend and product API.

## Azure DevOps multistage YAML pipeline

[Azure Pipelines](azure-pipelines.yml) has push and PR triggers disabled. An operator queues the run. On main, successful stages advance automatically through the Container Apps release.

| Stage | Gate and outcome |
| --- | --- |
| BuildAndTest | Validate Compose, start services, check health and verify six products. Clean up even on failure. |
| Publish | Require a successful main build. Push both images with `ado-<source-version>-<build-id>` tags. |
| Deploy | Update both apps and compare each latest revision with its latest ready revision. |
| SmokeTest | Discover the frontend URL and check `/healthz` and the six-item JSON response from `/api/products`. |

[Deployment verification](docs/day-4.md) records successful runs for both CI/CD systems. They update the same development apps. Coordinate releases to avoid overlapping updates. Neither workflow provisions infrastructure or deploys to AKS.

## Azure Container Apps deployment

[Terraform](infrastructure/terraform/environments/dev/container-apps.tf) defines a VNet-integrated Consumption environment. The frontend accepts external HTTPS on ingress and serves HTTP on container port 80. Internal ingress routes API traffic to port 8000. Each app uses single-revision mode, one to two replicas, 0.25 vCPU and 0.5 GiB per replica.

The pipelines change image tags after provisioning. Terraform ignores frontend image changes but still tracks the pinned backend image. **Review backend image changes before applying a development plan** to avoid unintentionally reversing a pipeline deployment.

## Azure Kubernetes Service deployment

The [AKS module](infrastructure/terraform/modules/aks/main.tf) configures Azure CNI Overlay, an Ubuntu node pool, Entra authentication, Azure RBAC and disabled local accounts. The control plane identity has network permissions on its VNet. The kubelet identity has registry pull access.

The [AKS exercise](docs/day-5.md) recorded two ready nodes, image pulls, pod distribution across both nodes, Key Vault access and a successful product request over private database connectivity.

### Kubernetes and Helm deployment strategies

The initial [standalone manifests](kubernetes/manifests/) were migrated to a [Helm chart](kubernetes/helm/cloudcart/). Use one owner for application fields. Both Deployments default to two replicas with resource requests, limits, health probes and preferred node spreading. Rolling updates allow one extra pod and zero unavailable pods. Both Services default to ClusterIP.

**Manual release example.** Confirm the Kubernetes context, registry, published image tag, database settings and workload identity values first. The release name below is an example. Use the existing release name for upgrades.

```bash
chart=kubernetes/helm/cloudcart
helm lint "$chart"
helm upgrade --install cloudcart "$chart" --namespace cloudcart --create-namespace --wait
kubectl -n cloudcart get deployments,pods,services
kubectl -n cloudcart port-forward --address 127.0.0.1 service/frontend 18080:80
```

Keep the forwarding session open. In a second terminal, run `curl -fsS http://127.0.0.1:18080/api/products`. This exercises the internal frontend and API without adding public Kubernetes ingress.

## Azure networking and cross-region VNet peering

An East US provisioning restriction prevented the original PostgreSQL deployment. Moving Flexible Server to East US 2 preserved the existing East US Container Apps environment. The restriction applied to this deployment. The notes do not establish a region-wide service outage.

| Source | Database path to East US 2 |
| --- | --- |
| Container Apps in East US | [Global VNet peering](infrastructure/terraform/environments/dev/database-network.tf) in both directions |
| AKS in East US 2 | [Regional VNet peering](infrastructure/terraform/environments/aks/main.tf) in both directions |

Each compute VNet peers directly with the database VNet. The cross-region path adds potential latency and transfer costs. The original East US database subnet remains defined but unused by Flexible Server.

### PostgreSQL private database connectivity

[PostgreSQL 16 Flexible Server](infrastructure/terraform/environments/dev/database.tf) uses a delegated subnet with public network access disabled. The private DNS zone links to all three VNets. DNS resolves the server name to a private address, and peering provides the route. Both backends require TLS on TCP 5432.

The development backend uses the database administrator account. A dedicated application role with limited grants and automated migrations are recommended improvements. Seven-day backups are configured with geo-redundancy disabled.

## Azure Key Vault and managed identities

Terraform stores the generated database credential in [Key Vault](infrastructure/terraform/environments/dev/secrets.tf). The [vault configuration](infrastructure/terraform/environments/dev/keyvault.tf) enables RBAC and permits public network access.

- **Container Apps** shares one user-assigned identity with ACR pull and Key Vault secret read permissions. Only the backend references the versionless database secret. Separate identities would narrow frontend permissions.
- **AKS** uses a dedicated backend identity. The [Secrets Store CSI configuration](kubernetes/helm/cloudcart/templates/secrets.yaml) mounts the vault value and syncs a Kubernetes Secret for the backend environment. CSI rotation is enabled. Restart pods to refresh values consumed as environment variables.

### Workload identity federation and passwordless authentication

| Caller | Trust relationship |
| --- | --- |
| GitHub Actions | Publish and deploy jobs request GitHub OIDC tokens and exchange them through Azure Login. |
| Azure DevOps | An Azure Resource Manager service connection federates with an Entra app registration. The documented roles are AcrPush on ACR and Container Apps Contributor on the development group. |
| AKS backend | The AKS OIDC issuer and the `cloudcart-backend` ServiceAccount in the `cloudcart` namespace identify the workload trusted by the managed identity. |

Passwordless authentication applies to Azure access. The application still authenticates to PostgreSQL with a password retrieved through Key Vault.

## Monitoring with Azure Monitor and Log Analytics

The [Container Apps environment](infrastructure/terraform/environments/dev/main.tf) sends logs to an Azure Monitor Log Analytics workspace with 30-day retention. During a failed rollout, correlate system events with application console logs by revision and deployment time. The repository does not configure equivalent AKS or PostgreSQL log export to this workspace.

| Signal | Diagnostic interpretation |
| --- | --- |
| Frontend `/healthz` | Checks NGINX independently of the API. |
| Backend `/health` | Confirms the API process responds. |
| Backend `/ready` | Executes `SELECT 1` to test database access. |
| Frontend `/api/products` | Tests proxy routing, API logic, schema and expected seed data together. |

## Rollback, scaling and troubleshooting

- **Container Apps, tested manually.** Earlier ACR image versions were redeployed, functionality was checked and the latest versions restored. A failed pipeline check requires operator intervention. No automatic rollback is defined.
- **AKS, tested manually.** Helm scaled the application from four to six pods, rolled out an image update and restored the original configuration. The chart uses replica counts. It does not define a HorizontalPodAutoscaler.
- **Recommended recovery procedure.** Inspect `helm history cloudcart -n cloudcart`, select a known-good revision and run `helm rollback cloudcart <revision> -n cloudcart --wait`. Recheck pod readiness and the product API. Application rollback does not undo database changes.

## AI-assisted automation with OpenAI Codex

OpenAI Codex inspected the infrastructure layout and created the local validation script. The [AI-assisted review](docs/ai-assisted-review.md) records successful macOS checks and a negative test with deliberately invalid fixtures. Linux execution remains unverified. Claude Code was installed but was not used because an eligible subscription was unavailable.

### Repository validation script

With Bash, Terraform, Helm, Azure CLI and the Bicep compiler installed, run the script from the repository root.

```bash
./scripts/validate-repo.sh
```

The [script](scripts/validate-repo.sh) checks Terraform formatting, compiles Bicep without restoring modules, lints Helm and renders the default chart locally. It reports PASS or FAIL and returns a nonzero status on failure. It requires no Azure login. It does not plan Terraform changes, validate standalone manifests or test a live cluster.

## Real-world challenges and solutions

| Incident | Resolution or diagnostic guidance |
| --- | --- |
| Azure authentication and MFA interrupted access | **Recommended check.** Complete interactive MFA in the intended tenant and verify the active subscription before retrying. The exact recovery sequence was not recorded. |
| AzureRM provider binary exceeded GitHub's file size limit | Removed the downloaded provider directory from tracking, updated ignore rules and amended the unpushed commit. |
| ACR creation returned HTTP 409 AlreadyInUse | Checked global name availability, changed the Terraform input and generated a fresh plan. |
| PostgreSQL provisioning was restricted in East US | Deployed in East US 2 and linked the private DNS zone across the peered networks. |
| Azure DevOps automatic service connection setup returned HTTP 500, followed by a missing federation error | Created a dedicated Entra registration, manually configured the connection, matched its issuer and subject and assigned scoped RBAC roles. |
| Container Apps readiness probes failed during startup | **Recommended diagnosis.** Compare revision events with backend logs. If liveness passes, check DNS, routing, TLS and secret delivery before changing probe timing. Later tests recorded healthy apps. The exact startup fix was not recorded. |
| Kubernetes port forwarding bound to IPv6 while the client used IPv4 | Bound explicitly to `127.0.0.1` on port `18080`. |
| Helm 4 server-side apply conflicted with fields previously managed by kubectl | Used `--force-conflicts` during migration to take ownership of replica and image fields, then tested updates and rollback. Review ownership before using this override. |
| AKS node family had insufficient quota | Reviewed regional and VM-family quotas and selected an available alternative size. |

## Project documentation

| Guide | Evidence and design detail |
| --- | --- |
| [Architecture](docs/architecture.md) | Request flow, deployment diagrams, trust boundaries and trade-offs |
| [Infrastructure automation](docs/day-02-infrastructure.md) | Remote state, Terraform idempotency and Bicep preview |
| [Azure application deployment](docs/day-3.md) | Regional restriction, database initialization and health checks |
| [CI/CD automation](docs/day-4.md) | Pipeline verification, federation troubleshooting and recovery |
| [AKS and Helm](docs/day-5.md) | Workload identity, scaling, rollout and rollback tests |
| [AI-assisted review](docs/ai-assisted-review.md) | Validation coverage, failure tests and limitations |

## Screenshots and demonstration

No screenshots are included. The following walkthrough can be used for a live demo or to capture redacted evidence while the environment exists.

1. Open the local storefront, add an item to the cart and show the corresponding product API response.
2. Compare a GitHub Actions commit tag with an Azure DevOps build tag and trace a selected release to its Container Apps revisions.
3. Show how frontend health differs from database readiness. Inspect revision events in Log Analytics.
4. Port-forward the AKS frontend and compare the catalog with Container Apps. Show Helm history and the recorded rollback.

Remove account identifiers, private endpoints and sensitive log content before sharing captures.

## Cost optimization and resource cleanup

The development configuration uses Basic ACR, Consumption workloads, a burstable database and the AKS Free control-plane tier. Worker nodes, minimum replicas, database storage, logs and cross-region traffic can still incur charges.

**Planned decommissioning after the demonstration**

1. Stop release activity, retain redacted evidence and back up any required data.
2. Review Terraform destroy plans in reverse dependency order, starting with `aks`, then `dev`, then `foundation`. Confirm ownership of shared resources before deletion.
3. Review the separate Bicep demonstration group, external service connections and federated credentials. Remove only project-owned resources.
4. Keep the remote state backend until teardown is verified. Review residual storage, retained resources and billing before retiring the backend.

## Key engineering achievements

- Verified the same six-product catalog through automated Container Apps releases and a manually managed AKS deployment.
- Preserved private PostgreSQL access across two Azure regions despite a provisioning restriction.
- Configured federated Azure access for two CI/CD systems and a Kubernetes workload.
- Demonstrated recovery using earlier container images and Helm release history, with documented scaling and troubleshooting exercises.
