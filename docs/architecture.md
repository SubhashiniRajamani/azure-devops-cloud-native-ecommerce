# CloudCart architecture

CloudCart serves a React storefront through NGINX, a FastAPI product API and Azure Database for PostgreSQL Flexible Server. **Azure Container Apps is the automated deployment target.** Operators provision Azure Kubernetes Service (AKS) separately and release the application with Helm. Both platforms use the same Azure Container Registry (ACR), Key Vault and development database.

This document describes the development configuration in the repository. The two deployments share data and have separate entry points. There is no automatic traffic failover between them.

## System overview

Solid arrows show requests, image distribution and deployment actions. Dotted arrows show identity, configuration, DNS and logging dependencies.

```mermaid
flowchart TB
  subgraph Delivery["Build and release"]
    GH["GitHub Actions"] --> CI["Compose validation and image builds"]
    AD["Azure DevOps · manually queued"] --> CI
    CI -->|Push tagged images| ACR["Shared ACR"]
    CI -->|After push on main| CD["Automated Container Apps updates"]
    OP["Operator"] -->|Manual release| Helm["Helm chart"]
    GH -. OIDC .-> Entra["Microsoft Entra ID"]
    AD -. Service connection .-> Entra
  end
  subgraph East["East US · Container Apps environment"]
    FE["NGINX and React · port 80"] -->|Internal HTTP| BE["FastAPI · port 8000"]
    FE -. Logs .-> LA["Log Analytics"]
    BE -. Logs .-> LA
  end
  subgraph East2["East US 2"]
    subgraph K["AKS · cloudcart namespace"]
      KF["Frontend ClusterIP and pods"] -->|backend:8000| KB["Backend ClusterIP and pods"]
      CSI["Key Vault CSI provider"] -. Synced Secret .-> KB
    end
    subgraph DB["Database VNet"]
      PG["PostgreSQL 16 · delegated subnet"]
    end
  end
  User["Browser"] -->|HTTPS| FE
  OP -->|Port forwarding| KF
  CD --> BE
  CD --> FE
  Helm --> KF
  Helm --> KB
  ACR -->|Image pulls| East
  ACR -->|Image pulls| K
  KV["Azure Key Vault"] -. Managed identity .-> BE
  KV -. Workload identity .-> CSI
  BE -->|Global peering · TLS 5432| PG
  KB -->|Regional peering · TLS 5432| PG
  DNS["PostgreSQL private DNS zone"] -. VNet link .-> East
  DNS -. VNet link .-> K
  DNS -. VNet link .-> DB
```

### How a product request works

1. [NGINX](../app/frontend/nginx.conf) serves the React application and falls back to `index.html` for browser routes. The browser requests `/api/products` on the same origin.
2. NGINX forwards the path unchanged to `BACKEND_UPSTREAM`. Container Apps resolves `backend` through internal ingress. Kubernetes resolves `backend:8000` through its Service.
3. [FastAPI](../app/backend/main.py) uses Psycopg to query the products table. The list endpoint orders products by ID. The detail endpoint uses a parameterized query for `/api/products/{product_id}`.
4. The response returns through NGINX. Only the API needs database connectivity. The browser needs neither a database address nor a separate API endpoint.

## CI/CD and release ownership

| Workflow | Start condition | Publication and deployment | Image tag |
| --- | --- | --- | --- |
| [GitHub Actions](../.github/workflows/ci.yml) | Push to main, pull request targeting main or manual dispatch | Successful main runs publish and deploy automatically. Pull requests and dispatches on other refs stop after validation. | Git commit SHA |
| [Azure DevOps](../azure-pipelines.yml) | Manually queued. Push and PR triggers are disabled. | A successful main build proceeds through Publish, Deploy and SmokeTest automatically. Other branches only validate. | `ado-<source-version>-<build-id>` |
| [AKS and Helm](../kubernetes/helm/cloudcart/) | Operator selects an existing ACR tag and runs Helm | Operator controls installation, upgrade, verification and rollback. Neither pipeline releases to AKS. | Chart value `imageTag` for both images |

### Automated Container Apps release

```mermaid
flowchart LR
  V["Validate Compose and run tests"] --> G{"Eligible main run?"}
  G -->|No| Stop["Validation only"]
  G -->|Yes| P["Build and push both images"]
  P --> B["Update backend"]
  B --> F["Update frontend"]
  F --> R["Wait for both revisions"]
  R --> S["Smoke test public frontend and API"]
```

- **Validate.** Both workflows create temporary test credentials and start the [Compose stack](../compose.yaml). They check backend liveness and database readiness, frontend availability and six products through the proxy. GitHub checks the frontend root and Azure DevOps checks `/healthz`. Both collect failure logs and tear down test volumes.
- **Publish.** Each pipeline builds Linux AMD64 images for `cloudcart-backend` and `cloudcart-frontend` with a common tag so an operator can trace the pair to source.
- **Deploy and verify.** Each pipeline updates the backend first and the frontend second, then polls each app until its latest revision matches its latest ready revision. Public HTTPS checks require a successful `/healthz` and a six-element JSON array from `/api/products`.
- **Recovery.** A failed check fails the run. Neither workflow automatically rolls back. Both target the same apps, so overlapping releases can overwrite each other. Check both running tags before redeploying a known-good pair.

The six-product assertion depends on seeded data. [The initialization script](../database/init.sql) supports local testing. The cloud release stages assume the schema and data already exist.

## Azure Container Apps

The [development Terraform configuration](../infrastructure/terraform/environments/dev/container-apps.tf) places both apps in a VNet-integrated Consumption environment in East US. External HTTPS terminates at frontend ingress. Only callers inside the environment can reach backend ingress over HTTP.

| App | Ingress target | Liveness | Readiness |
| --- | --- | --- | --- |
| Frontend | External, port 80 | `/healthz` | `/healthz` |
| Backend | Internal, port 8000 | `/health` | `/ready` executes `SELECT 1` |

Each app runs one to two replicas with 0.25 vCPU and 0.5 GiB per replica. Single-revision mode routes 100% of traffic to the latest active revision. A minimum of one replica keeps each service available between requests. The two updates are separate operations, so adjacent frontend and backend versions need to interoperate.

**Image ownership requires care.** Terraform pins an initial tag for both apps. Only the frontend ignores subsequent image changes. A development Terraform apply can revert the backend to the pinned image after a pipeline release. Review the backend image diff before applying infrastructure changes.

## AKS and Helm

The [AKS Terraform root](../infrastructure/terraform/environments/aks/main.tf) provisions a separate resource group, VNet and cluster in East US 2. The [cluster module](../infrastructure/terraform/modules/aks/main.tf) uses Azure CNI Overlay, an Ubuntu system node pool and a Standard load balancer for outbound traffic. Microsoft Entra ID and Azure RBAC govern cluster access. Local accounts are disabled.

```mermaid
flowchart LR
  H["Operator runs Helm"] --> Chart["Templates and values"]
  Chart --> F["Frontend Deployment"]
  Chart --> B["Backend Deployment"]
  Client["Local browser"] -->|Port forward| FS["Frontend ClusterIP :80"]
  FS --> F
  F -->|/api/| BS["Backend ClusterIP :8000"]
  BS --> B
  Config["ConfigMap"] -. Upstream .-> F
  Config -. Database settings .-> B
  Secret["CSI-synced Secret"] -. Password .-> B
  B -->|Private TLS| P["PostgreSQL"]
```

1. An operator applies the AKS Terraform configuration after the shared and development resources exist.
2. The operator selects the registry and image tag in [Helm values](../kubernetes/helm/cloudcart/values.yaml) or supplies overrides, then installs or upgrades the chart in the `cloudcart` namespace. The namespace must match the federated identity subject.
3. The chart creates two Deployments, two Services, a ConfigMap, a backend ServiceAccount and a SecretProviderClass. Each Deployment defaults to two replicas, prefers spreading pods across nodes and uses rolling updates with one extra pod and zero unavailable pods. Probes use the same paths as Container Apps.
4. Both Services default to ClusterIP. The operator can port-forward the frontend Service to verify the UI and API. The chart defines no public Ingress. Helm release history supports manual rollback, as recorded in the [AKS deployment notes](day-5.md).

## Regional placement and private database access

**East US had a PostgreSQL provisioning restriction when CloudCart was deployed.** The team provisioned Flexible Server in East US 2 and retained the existing East US application environment. The [deployment notes](day-3.md) record the restriction without identifying a more specific cause. This placement introduces cross-region latency and potential transfer charges for Container Apps. AKS reaches the same database within East US 2.

```mermaid
flowchart TB
  App["East US · Container Apps VNet"] <-->|Global VNet peering| Data["East US 2 · Database VNet"]
  AKS["East US 2 · AKS VNet"] <-->|Regional VNet peering| Data
  Data --> Subnet["Delegated PostgreSQL subnet"]
  Subnet --> Server["Flexible Server · public access disabled"]
  Zone["Private DNS zone"] -. Link .-> App
  Zone -. Link .-> AKS
  Zone -. Link .-> Data
```

**Routing.** The [network module](../infrastructure/terraform/modules/network/main.tf) delegates the application subnet to Container Apps. Its original East US PostgreSQL subnet remains defined but unused by the server. The [database network](../infrastructure/terraform/environments/dev/database-network.tf) provides the active delegated subnet in East US 2. Terraform creates both directions of each peering pair. Each workload has a direct path to the database VNet without gateway transit or forwarded traffic.

**Name resolution.** The same private DNS zone links to all three VNets with automatic registration disabled. The backend resolves the server FQDN to a private address. Peering carries the resulting traffic, while the zone links make private records visible. Both deployments require TLS on TCP port 5432. Flexible Server uses delegated-subnet integration with public network access disabled.

**Recovery boundary.** The [database definition](../infrastructure/terraform/environments/dev/database.tf) configures PostgreSQL 16 with seven days of backup retention and geo-redundant backups disabled. Both runtimes depend on one server. A database outage affects both deployments.

## Infrastructure as code

### Terraform remote state and modules

Each [Terraform root](../infrastructure/terraform/environments/) uses the AzureRM backend and a separate blob key in the shared `tfstate` container. The storage backend must exist before initialization. The backend authenticates through Microsoft Entra ID using the operator's Azure CLI session. Separate keys isolate changes by lifecycle while Azure Blob leases coordinate writers to each state.

| Order | Root and state key | Resources and dependencies |
| --- | --- | --- |
| 1 | [foundation](../infrastructure/terraform/environments/foundation/main.tf) · `foundation.tfstate` | Uses the reusable `resource-group` module twice for shared and development groups and the `acr` module for the shared Basic registry. |
| 2 | [dev](../infrastructure/terraform/environments/dev/main.tf) · `dev.tfstate` | Looks up the development group and ACR. Uses `network` for the application VNet, subnets and DNS. Owns Container Apps, Log Analytics, Key Vault, PostgreSQL and the database VNet. |
| 3 | [aks](../infrastructure/terraform/environments/aks/main.tf) · `aks.tfstate` | Reuses `resource-group` and `aks`. Looks up ACR, Key Vault, database VNet and DNS zone. Owns cluster networking, database peerings for AKS, its DNS link and backend federation. |

The roots discover shared Azure resources through data sources. Independent state files still have deployment dependencies. For example, removing the development database network would break AKS connectivity. Restrict access to state and saved plans because Terraform generates and stores the database password during provisioning.

### Azure Bicep

The [Bicep entry point](../infrastructure/bicep/main.bicep) provides a narrower, subscription-scoped deployment for the foundation resources.

```mermaid
flowchart LR
  Main["Subscription deployment"] --> RG["Resource group module · East US default"]
  RG --> Gate{"deployRegistry enabled?"}
  Gate -->|Default no| Done["Resource group only"]
  Gate -->|Yes| Registry["Resource group scope · Basic ACR"]
```

The [resource group module](../infrastructure/bicep/modules/resource-group.bicep) runs at subscription scope. The optional [registry module](../infrastructure/bicep/modules/acr.bicep) depends on that group and disables the registry admin account. Bicep relies on Azure Resource Manager deployment state. Terraform defines the full application and cluster topology. Keep resource ownership separate when using both approaches to avoid conflicting changes.

## Identity and secret delivery

### Pipeline authentication

GitHub grants OIDC token issuance to the publish and deploy jobs. Azure Login exchanges the GitHub token through Microsoft Entra workload identity federation. Azure DevOps uses a federated service connection for its Azure CLI tasks. The [Azure DevOps configuration notes](day-4.md) document `AcrPush` on the registry and `Container Apps Contributor` on the development resource group. The service connection and its trust configuration live outside the pipeline YAML.

### Runtime access

| Principal | Access and purpose |
| --- | --- |
| Terraform operator | Key Vault Secrets Officer to manage secrets. The AKS module also grants the operator cluster user and Azure RBAC cluster admin roles. |
| Container Apps user-assigned identity | Both apps share `AcrPull` and Key Vault Secrets User. Only the backend references the database secret, although the shared identity gives both apps vault read permissions. |
| AKS control plane and kubelet | The control plane identity has Network Contributor on the AKS VNet. The kubelet identity has `AcrPull` on the shared registry. |
| AKS backend user-assigned identity | Key Vault Secrets User. A federated credential trusts the AKS OIDC issuer and the `cloudcart-backend` ServiceAccount in the `cloudcart` namespace. |

Terraform writes the generated database password to an [RBAC-enabled Key Vault](../infrastructure/terraform/environments/dev/keyvault.tf). The vault permits public network access and enforces authorization through RBAC. Both backends use password authentication to PostgreSQL. Managed identities authorize retrieval of that password.

- **Container Apps** resolves a versionless Key Vault reference using the shared identity and injects the result into the backend environment.
- **AKS** labels backend pods for workload identity and annotates the [ServiceAccount](../kubernetes/helm/cloudcart/templates/secrets.yaml) with the managed identity client ID. Entra exchanges the projected ServiceAccount token for Azure access. The Secrets Store CSI driver mounts the vault value read-only and synchronizes a Kubernetes Secret consumed by the backend environment. CSI rotation is enabled. Running processes need a pod restart to pick up changes delivered through environment variables.

## Monitoring and troubleshooting

The Container Apps environment sends logs to an [Azure Log Analytics workspace](../infrastructure/terraform/environments/dev/main.tf) with 30-day retention. Use system logs to investigate revision activation and replica events, then correlate application console logs by app, revision and deployment time. The AKS module and PostgreSQL resources do not configure log export to this workspace.

| Signal | What it establishes | Where to investigate next |
| --- | --- | --- |
| Frontend `/healthz` succeeds but products fail | NGINX responds independently of the API. | Check upstream service resolution, backend readiness and API logs. |
| Backend `/health` succeeds but `/ready` fails | The process responds but its database check fails. | Check private DNS, peering, TLS and secret delivery. |
| Readiness passes but the six-product test fails | A simple SQL query succeeds. The product query or expected dataset may still be wrong. | Inspect the API response, schema and seed data. |
| A new revision never becomes ready | The platform has not activated the requested release. | Review revision events, image pull permissions, vault access and probe failures. |

## Architecture decisions

| Decision | Reason and trade-off |
| --- | --- |
| Expose one frontend per deployment | Same-origin API calls simplify browser configuration and keep FastAPI internal. NGINX becomes part of every API request. |
| Automate Container Apps and operate Helm separately | Routine releases get repeatable checks. Operators can test Kubernetes scheduling, upgrades and rollback independently, but must track version differences. |
| Share ACR and PostgreSQL | Both platforms can run the same image pair against the same catalog. Schema changes must remain compatible with both versions. |
| Peer directly to East US 2 | The provisioning restriction required a different database region. Direct peering preserved private access while keeping the existing Container Apps environment in place. |
| Separate liveness from database readiness | A database interruption can remove a replica from service without treating the application process as dead. |
| Federate deployment and workload identities | Short-lived tokens avoid storing long-lived Azure client secrets. Trust depends on correctly configured issuers and subjects. |
| Split Terraform state by lifecycle | Cluster changes can be reviewed independently of shared infrastructure. Operators must still respect cross-root dependencies. |
