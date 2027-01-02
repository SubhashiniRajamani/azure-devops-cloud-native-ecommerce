# CloudCart | Azure DevOps engineering portfolio

> **A hands-on, end-to-end Azure deployment of a containerized e-commerce application.**  
> Built with Terraform, Bicep, Docker, GitHub Actions, Azure DevOps Pipelines, Azure Container Apps, AKS, Helm and OpenAI Codex.

**Project type:** Development / interview demonstration. The Azure environment is temporary; results below refer to recorded exercises, not a production SLA. Check the cleanup section for the latest recorded lifecycle status.

[Architecture](#1-system-architecture) · [Daily roadmap](#2-build-roadmap) · [CI/CD](#6-cicd-pipelines) · [Security](#9-identity-and-security) · [Troubleshooting](#11-troubleshooting) · [Evidence](#13-demonstration-and-screenshot-evidence) · [Interview revision](#14-interview-revision)

## At a glance

| Demonstration | Recorded outcome |
|---|---|
| Local Docker Compose | Frontend, backend and PostgreSQL; 6 seeded products |
| Terraform foundation | Reusable modules, remote state and private blob container |
| Azure Bicep | Subscription-level what-if and resource-group deployment |
| GitHub Actions and Azure Pipelines | Successful application validation, image publish, deploy and smoke tests |
| Container Apps | Public frontend, private/internal backend, successful API and image rollback |
| AKS | Two ready worker nodes, internal services, private database access |
| Helm | 2 → 3 → 2 replicas per application; release rollback |
| Monitoring | KQL console and system logs, rollout investigation |
| OpenAI Codex | Reusable validation script, positive and negative tests |
| Claude Code | Installed; not executed because eligible account access was unavailable |

**30-second introduction:** I built CloudCart to practice the full Azure DevOps delivery lifecycle. I automated infrastructure using Terraform and Bicep, built and tested Docker images, published them to ACR and deployed to Container Apps with two CI/CD systems. I also created an AKS environment and deployed the same application using Helm. I secured the database through private networking, used workload identities for Azure access, verified releases through smoke tests and practiced troubleshooting, scaling and rollback.

## 1. System architecture

### Application request flow

```mermaid
flowchart LR
    U[Browser] -->|HTTPS GET /api/products| F[React UI / NGINX]
    F -->|Internal API request| B[FastAPI / Psycopg]
    B -->|TLS TCP 5432| P[(PostgreSQL 16)]
    P -->|Product records| B
    B -->|JSON| F
    F -->|Product catalog| U
```

| Layer | Why it exists | What I implemented |
|---|---|---|
| React | User interface | Product catalog and shopping cart |
| NGINX | Web server and reverse proxy | Static frontend and same-origin API routing |
| FastAPI | Application logic | Product API, liveness and database readiness |
| PostgreSQL | Persistent relational data | Product schema and six seeded records |

### Azure deployment topology

```mermaid
flowchart TB
    U[Internet user] --> FE
    O[Operator / port forward] --> KF
    G[GitHub Actions] --> ACR
    A[Azure Pipelines] --> ACR
    G -->|Automated image updates| ACA
    A -->|Manual queue then automated stages| ACA
    H[Operator / Helm] --> AKS
    subgraph east[East US]
      ACR[(Azure Container Registry)]
      KV[Key Vault]
      LOG[Log Analytics]
      subgraph APP[Application VNet]
        ACA[Container Apps environment]
        FE[External frontend] --> BE[Internal backend]
        ACA --- FE
        ACA --- BE
      end
      ACA --> LOG
      KV -->|Managed identity / secret| BE
    end
    subgraph east2[East US 2]
      subgraph AKSV[AKS VNet]
        AKS[AKS cluster]
        KF[Frontend pods] --> KB[Backend pods]
        AKS --- KF
        AKS --- KB
      end
      subgraph DBV[Database VNet]
        DB[(Private PostgreSQL)]
      end
    end
    ACR -->|AcrPull| ACA
    ACR -->|Kubelet AcrPull| AKS
    KV -->|Workload identity and CSI| KB
    BE -->|Global VNet peering| DB
    KB -->|Regional VNet peering| DB
```

**Read the diagram:** Azure Container Apps and AKS are separate deployment targets, not a failover pair. Both use the shared PostgreSQL database. Private DNS resolves the database hostname from the peered VNets. ACR stores application images; Key Vault stores the database credential. Log Analytics collected Container Apps telemetry.

## 2. Build roadmap

| Day | Built / practiced | Outcome |
|---|---|---|
| 1 | React/FastAPI/PostgreSQL, Docker and Git | Local three-tier stack |
| 2 | Terraform foundation and Bicep | Remote state, resource groups and ACR |
| 3 | GitHub CI, network, DB, Key Vault and ACA | Cloud application reachable |
| 4 | GitHub CD, rollback, Azure DevOps | Two successful delivery paths |
| 5 | AKS, manifests, Helm | Deployment, scaling and rollback |
| 6 | KQL, Codex, documentation and planned teardown | Operations and portfolio evidence |

## 3. Repository map

| Path | Purpose |
|---|---|
| `app/frontend/` | React, NGINX configuration, Dockerfile |
| `app/backend/` | FastAPI, dependencies, Dockerfile |
| `compose.yaml` | Local application and database stack |
| `database/init.sql` | Schema and seed data |
| `.github/workflows/ci.yml` | GitHub Actions CI/CD |
| `azure-pipelines.yml` | Azure DevOps pipeline |
| `infrastructure/terraform/environments/{foundation,dev,aks}/` | Three Terraform roots |
| `infrastructure/terraform/modules/` | Resource group, ACR, networking, AKS |
| `infrastructure/bicep/` | Bicep subscription entry point and modules |
| `kubernetes/manifests/` | Standalone Kubernetes resources |
| `kubernetes/helm/cloudcart/` | Reusable Helm chart |
| `scripts/validate-repo.sh` | Codex-assisted validation |
| [docs/](docs/) | Architecture, implementation and review notes |

## 4. Docker and local testing

**What:** Docker images package application code and runtime dependencies. Compose coordinates the three containers and the database volume.

**Why:** The same container build process is usable locally and in CI, without relying on a developer's installed Node or Python version.

**How:**

```bash
cp -n .env.example .env
# Fill in the local database name, username and unique password.
docker compose config --quiet
docker compose up -d --build
docker compose ps
curl -fsS http://127.0.0.1:8000/health
curl -fsS http://127.0.0.1:8000/ready
curl -fsS http://127.0.0.1:5173/healthz
curl -fsS http://127.0.0.1:5173/api/products
```

Wait until services are ready before calling endpoints. Open `http://localhost:5173`. Six products are expected after fresh database initialization. `docker compose down` stops the stack; adding `-v` deletes the local database volume. Never commit `.env`.

<details>
<summary>Interview: image vs container vs registry?</summary>

- Image: packaged, versioned application filesystem and metadata.
- Container: running instance of an image.
- Registry: central storage for images; ACR hosts our tagged frontend and backend images.
- Compose: coordinates the services on one Docker environment; Kubernetes is a cluster orchestrator.

</details>

## 5. Infrastructure as code: Terraform and Bicep

### Terraform implementation

```mermaid
flowchart LR
    T[HCL configuration] --> I[terraform init]
    I --> V[terraform validate]
    V --> P[terraform plan]
    P --> R{Review changes}
    R -->|Approved| A[terraform apply]
    A --> Z[Azure resources]
    A <-->|Read / write / lease| S[(Private Azure Blob state)]
```

| Root / state key | Responsibilities |
|---|---|
| foundation / foundation.tfstate | Shared/dev resource groups and Basic ACR |
| dev / dev.tfstate | VNet, private PostgreSQL, Key Vault, identity, Log Analytics, Container Apps |
| aks / aks.tfstate | AKS resource group, VNet, cluster, peering, DNS and workload federation |

The remote state backend was bootstrapped separately. Entra authentication accesses the blob container; locking uses blob leases. Keep state and saved plans private because generated database passwords may be present, even if outputs are marked sensitive. Commit the provider lock file, not downloaded providers.

```bash
# Run from the repository root with authenticated Azure access.
root=infrastructure/terraform/environments/foundation
terraform -chdir="$root" init
terraform -chdir="$root" validate
terraform -chdir="$root" plan -out=review.tfplan
# Apply only after confirming subscription, state and intended changes:
terraform -chdir="$root" apply review.tfplan
```

Repeat for dev then aks only after their dependencies are ready. Existing names, image references, backend settings, quotas and cluster versions require review before reuse. Publish the images before first app deployment; initialize database schema and product records before smoke tests. The cloud database was initialized interactively.

### Bicep implementation

| | Terraform | Azure Bicep |
|---|---|---|
| Language | HCL | Azure-native declarative DSL |
| Scope | Multiple providers and clouds | Azure Resource Manager |
| State | Explicit state backend | ARM tracks deployed resources |
| Preview | plan | what-if |
| CloudCart use | Full infrastructure lifecycle | Separate foundation demonstration |

The subscription-scoped Bicep entry point invokes a resource-group module and optionally an ACR module. The recorded deployment used `deployRegistry=false` to avoid creating another registry.

```bash
az bicep build --file infrastructure/bicep/main.bicep --stdout >/dev/null
az deployment sub what-if --location eastus \
  --template-file infrastructure/bicep/main.bicep \
  --parameters deployRegistry=false
```

<details>
<summary>Interview: why remote state, modules and a fresh plan?</summary>

Remote state enables coordination and protects lifecycle information. A blob lease prevents simultaneous writers. Modules reuse and standardize provisioning. A saved plan is tied to the state it was generated against: after an apply changes state, the older plan becomes stale. Generate a fresh plan rather than force-unlocking or reusing it. A validate success alone does not prove Azure can provision a resource.

</details>

## 6. CI/CD pipelines

```mermaid
flowchart LR
    C[Git commit or manual queue] --> T[Build & test with Compose]
    T -->|Healthy and 6 products| P[Publish both images to ACR]
    P --> B[Update backend]
    B --> F[Update frontend]
    F --> R[Wait for latest ready revisions]
    R --> S[Live smoke tests]
    S -->|Pass| X[Release verified]
    S -->|Fail| Y[Inspect logs / operator rollback]
```

| Capability | GitHub Actions | Azure DevOps |
|---|---|---|
| File | .github/workflows/ci.yml | azure-pipelines.yml |
| Trigger | Main pushes, PR validation, manual | Manual; push/PR disabled |
| Publish gate | Successful main build, not PR | Successful main build |
| Azure login | GitHub OIDC federation | ARM service connection with federation |
| Image version | Commit SHA | ado-sourceSHA-buildID |
| Deploy target | Existing Container Apps | Same existing Container Apps |
| Verification | Ready revisions, health and API | Ready revisions, health and API |

Azure Pipelines stages: **BuildAndTest → Publish → Deploy → SmokeTest**. CI validates the local database-backed application; CD deploys traceable image versions. These pipelines do not provision infrastructure or deploy AKS. Coordinate runs to avoid competing updates. Check Terraform image drift before applying; the supplied README notes that backend and frontend image lifecycle handling differs.

<details>
<summary>Interview: CI vs CD, smoke tests and rollback?</summary>

CI integrates changes and validates builds and tests. CD delivers verified artifacts to the target platform. CloudCart checks both frontend health and six products, testing more than process startup. I manually redeployed a known-good previous image and restored the current one. Automatic rollback was not implemented. Image rollback does not roll back database schema.

</details>

## 7. Azure Container Apps

| Setting | Implementation |
|---|---|
| Environment | East US, VNet-integrated Consumption |
| Frontend | External HTTPS ingress, container port 80 |
| Backend | Internal ingress, container port 8000 |
| Revision mode | Single revision |
| Scale | 1–2 replicas; configured 0.25 vCPU / 0.5 GiB per replica |
| Image pull | User-assigned managed identity with AcrPull |
| Secret | Backend Key Vault reference |

```bash
az containerapp list -g rg-cloudcart-dev -o table
az containerapp revision list -n backend -g rg-cloudcart-dev -o table
az containerapp revision list -n frontend -g rg-cloudcart-dev -o table
```

**Tested:** both apps healthy, product API returned six records, earlier image tags restored and verified.

## 8. AKS, Kubernetes and Helm

```mermaid
flowchart TD
    H[Helm chart + values] --> D[Deployments: frontend and backend]
    D --> R[ReplicaSets]
    R --> P[Pods across two nodes]
    S[ClusterIP Services] --> P
    O[Operator port forward] --> S
    W[Backend ServiceAccount] --> C[CSI secret mount / sync]
    C --> K[Key Vault]
```

| Concept | In CloudCart | Why |
|---|---|---|
| Namespace | cloudcart | Logical separation |
| Deployment | Frontend and backend | Desired replicas and rolling updates |
| Service | ClusterIP | Stable internal service discovery |
| ConfigMap | Non-secret application settings | Separate configuration from image |
| Secret / CSI | Key Vault password synced for backend | Avoid hardcoding credentials |
| ServiceAccount | cloudcart-backend | Federated workload identity |
| Helm chart | Reusable templates and values | Versioned release, upgrade, rollback |
| Probes | Liveness and readiness | Restart unhealthy process / control traffic |

AKS used Azure CNI Overlay, Entra authentication, Azure RBAC, disabled local accounts, two ready worker nodes and kubelet registry access. The frontend was accessed using port forwarding, not public Kubernetes ingress.

```bash
helm lint kubernetes/helm/cloudcart
# Verify the correct cluster context and values before any deployment.
kubectl -n cloudcart get deployments,pods,services
helm history cloudcart -n cloudcart
kubectl -n cloudcart port-forward --address 127.0.0.1 svc/frontend 18080:80
# In a separate terminal:
curl --noproxy '*' -fsS http://127.0.0.1:18080/api/products
```

| Exercise | Recorded result |
|---|---|
| Standalone manifests → Helm | Ownership migration succeeded after conflict handling |
| Scale | 2 → 3 replicas per app (4 → 6 pods total) |
| Image upgrade | Tested alternate image |
| Rollback | Returned to the 2-replica configuration |
| Final node operation | AKS stopped to reduce compute usage |

<details>
<summary>Interview: AKS vs Container Apps?</summary>

Container Apps abstracts much of cluster operations and suits managed container application delivery. AKS offers direct Kubernetes APIs, Helm and more operational control, but requires managing cluster configuration, node capacity and workload resources. CloudCart demonstrates both with the same application and database. The Helm examples use manual replica counts; no HPA was configured.

</details>

## 9. Identity and security

```mermaid
flowchart LR
    GH[GitHub OIDC] --> EN[Microsoft Entra ID]
    AD[Azure DevOps federated service connection] --> EN
    SA[AKS OIDC / ServiceAccount] --> EN
    EN --> RB[Azure RBAC authorization]
    RB --> ACR[Registry: scoped push/pull]
    RB --> CA[Container Apps contributor]
    RB --> KV[Key Vault secret access]
```

| Identity / mechanism | Purpose |
|---|---|
| GitHub federated identity | Publish images and update apps without a stored Azure client secret |
| Azure DevOps federated service connection | Same scoped Azure access for Azure Pipelines |
| ACA user-assigned identity | AcrPull and Key Vault Secrets User |
| AKS kubelet identity | Pull ACR images |
| AKS backend workload identity | Access Key Vault via trusted namespace and ServiceAccount |

**Authentication** answers who the caller is; **authorization** determines what it can do. Federation uses a matching issuer, subject and audience. Azure RBAC defines permissions.

Backend database authentication still uses a password stored in Key Vault. PostgreSQL is private; the vault itself permits public network access with RBAC. The shared ACA identity and database administrator usage are opportunities for further least-privilege hardening. CSI rotation does not automatically refresh secrets already loaded into environment variables; restart affected pods to refresh.

### Why cross-region networking?

East US rejected PostgreSQL Flexible Server provisioning for this subscription. East US 2 accepted a test deployment. I deleted the public test server, provisioned the private database in East US 2 through Terraform, and connected application networks with VNet peering and private DNS links.

| Route | Connectivity |
|---|---|
| ACA East US → DB East US 2 | Global VNet peering |
| AKS East US 2 → DB East US 2 | Regional VNet peering |

Each compute network peers directly with the database network. DNS resolves a private address; peering supplies the route; TLS protects the connection on TCP 5432. Cross-region latency and transfer charges are trade-offs.

## 10. Observability and health

| Endpoint or signal | What it verifies |
|---|---|
| Frontend /healthz | NGINX is responding |
| Backend /health | API process is alive |
| Backend /ready | Database can execute SELECT 1 |
| Frontend /api/products | End-to-end proxy, API, DB schema and data |
| Console logs | Application requests, errors |
| System logs | Revision rollout, image pulls, secrets, probes |

```kusto
ContainerAppConsoleLogs_CL
| where TimeGenerated > ago(24h)
| project TimeGenerated, ContainerAppName_s, RevisionName_s, Log_s
| order by TimeGenerated desc
| take 50
```

```kusto
ContainerAppSystemLogs_CL
| where TimeGenerated > ago(24h)
| where Log_s contains "readiness"
| project TimeGenerated, ContainerAppName_s, RevisionName_s, Log_s
| order by TimeGenerated desc
```

**Recorded investigation:** 23 readiness-related entries across multiple revisions, including one 1-second timeout. Image pulls and Key Vault secret sync succeeded. A sample of 30 console rows around rollout showed 200 health-check responses. The error-keyword query found no matches. This is evidence of recovery, not proof that there was no user impact. No startup-probe tuning was implemented. AKS and PostgreSQL log export to the workspace was not configured.

## 11. Troubleshooting

| Symptom | Diagnosis / action | Lesson |
|---|---|---|
| Azure CLI MFA error | Used authenticated Azure Cloud Shell and verified subscription | Check tenant, MFA and scope |
| GitHub rejected provider binary (241.71 MB) | Removed downloaded .terraform artifacts, amended unpushed commit, fixed .gitignore | Commit code + lock file, not plugins |
| Terraform plan stale | Generated fresh plan; no changes after apply | Plan depends on current state |
| Terraform no configuration files | Navigated to correct environment or used -chdir | Check pwd and .tf files |
| ACR HTTP 409 | Checked globally unique name and replanned | Name availability is external |
| PostgreSQL version list empty / 400 | Portal showed East US restriction; moved private DB to East US 2 | Validation alone does not guarantee regional capacity |
| Azure DevOps HTTP 500 and AADSTS70025 | Manual WIF service connection with matching trust claims and scoped RBAC | Inspect issuer, subject, audience and roles |
| AKS family quota unavailable | Reviewed regional and VM-family quota; selected alternative size | Check SKU restrictions before provisioning |
| Port-forward got 401 | IPv6 binding did not match IPv4 client; used 127.0.0.1:18080 and no proxy | Inspect listening address and proxy |
| Helm 4 field conflicts | Reviewed kubectl ownership and used force-conflicts during migration; tested rollback | One owner for application fields |
| ACA readiness failures | Correlated startup system events and console health checks | Separate startup, liveness and readiness; investigate before tuning |

## 12. AI-assisted automation

Codex created `scripts/validate-repo.sh` for repeatable local checks. Claude Code was installed but not used.

```bash
./scripts/validate-repo.sh
echo $?
```

| Check | Recorded result |
|---|---|
| Terraform formatting | PASS, 29 files |
| Bicep compilation | PASS, 3 files |
| Helm lint and template rendering | PASS, 1 chart |
| Successful run | Exit 0 |
| Deliberately invalid fixtures | Exit 1 |
| Portability | macOS tested; Linux designed for but not verified |

The script does not plan Terraform, deploy infrastructure, validate all standalone manifests or test a live Kubernetes cluster. AI output was reviewed and tested; credentials, state and .env were excluded.

## 13. Demonstration and screenshot evidence

**Capture real evidence before deleting Azure resources.** Screenshot filenames below are a checklist; no screenshots are embedded yet. Add redacted captures under `docs/screenshots/` and replace the checklist entries with linked images. Do not restart the stopped AKS cluster solely for screenshots; use previously captured evidence or label recorded results as such.

| Capture | Screen / command | Suggested filename |
|---|---|---|
| CloudCart UI | Browser storefront and cart | 01-storefront.png |
| Compose | docker compose ps and product API | 02-local-docker.png |
| Terraform | plan/apply results and no-change plan | 03-terraform.png |
| Bicep | Deployment history and succeeded status | 04-bicep.png |
| GitHub Actions | Successful workflow stage graph | 05-github-actions.png |
| Azure Pipelines | Successful four-stage run | 06-azure-pipelines.png |
| ACR | Repositories and image tags | 07-acr.png |
| Container Apps | Both healthy revisions | 08-container-apps.png |
| Network | VNet peering and private DNS links | 09-network.png |
| PostgreSQL | Ready state, private networking | 10-postgres.png |
| Key Vault | Secret names only and access roles | 11-keyvault.png |
| AKS | Cluster overview, previous nodes/pods evidence | 12-aks.png |
| Helm | Previously captured history and rollback | 13-helm.png |
| Logs | KQL results and timechart | 14-monitoring.png |
| Codex | Validation output | 15-codex.png |
| Cleanup | No remaining project resource groups | 16-cleanup.png |

Example embedding syntax (use only after the real capture exists):

```markdown
<details>
<summary>View actual pipeline execution evidence</summary>

![Successful four-stage Azure DevOps run](docs/screenshots/06-azure-pipelines.png)

</details>
```

Redact email addresses, subscription/tenant/object IDs, tokens, passwords, secret values, and sensitive log content. Do not upload Terraform plans or state files. Keep screenshot captions specific: what was tested and what the screen proves.

## 14. Interview revision

<details>
<summary><b>1. Explain CloudCart end to end.</b></summary>

Developer pushes code, CI builds and tests the Compose stack, images go to ACR, a federated identity updates Container Apps, revision readiness and public smoke tests verify the release. Terraform independently provisions infrastructure. AKS is a separate manual Helm deployment demonstrating Kubernetes concepts. Both access the private PostgreSQL server.

</details>

<details>
<summary><b>2. Why Terraform and Bicep? Why not both manage the same resources?</b></summary>

Terraform provides modules and state-based lifecycle control across providers; Bicep provides native ARM declarative deployments. I used Terraform for the full environment and Bicep for a separate demo. Two independent controllers managing the same resource can cause drift or ownership conflicts.

</details>

<details>
<summary><b>3. How did you authenticate without secrets?</b></summary>

GitHub and Azure DevOps exchange federated OIDC tokens for Azure access; scoped RBAC grants registry publish and deployment permissions. ACA uses a managed identity, and the AKS backend uses ServiceAccount federation. The database password is still required but is delivered through Key Vault.

</details>

<details>
<summary><b>4. What happens when a readiness probe fails?</b></summary>

Readiness determines whether a replica should receive traffic; liveness checks whether the process should restart. Examine system and console logs, image pulls, secret synchronization, DNS, network routes and database health. Startup probes can be useful for slow applications, but I did not claim to implement or test them.

</details>

<details>
<summary><b>5. How did you overcome a regional deployment failure?</b></summary>

East US was blocked for PostgreSQL Flexible Server in my subscription. I verified alternative SKUs/regions, tested East US 2, removed the test server and deployed a private database using Terraform. Both app networks connect directly through peering and private DNS links.

</details>

<details>
<summary><b>6. What is the difference between Helm upgrade and rollback?</b></summary>

Upgrade renders new values/templates and creates a release revision. Rollback applies a known earlier release configuration as a new revision. I scaled and changed image versions, then restored the prior replica settings and tested the product API.

</details>

<details>
<summary><b>7. How did you use AI responsibly?</b></summary>

I gave Codex a bounded task, prohibited credential and state access and infrastructure mutations, reviewed its script, ran checks and simulated invalid input to confirm failure handling. I documented the actual macOS verification and did not claim Linux tests or Claude Code execution.

</details>

<details>
<summary><b>8. What would you improve for production?</b></summary>

Separate app identities and least-privilege database roles; private Key Vault access; automated migrations; immutable image digests; staged approvals and automated rollback; richer metrics/alerts; production backup and HA design; HPA or suitable autoscaling; test disaster recovery; add AKS/DB telemetry; coordinate the two delivery systems. These are recommendations, not implemented features.

</details>

## 15. Cost optimization and teardown

Basic ACR, Consumption Container Apps, burstable PostgreSQL and the AKS Free control-plane tier reduce demo overhead, but running replicas, node compute/disks, storage, logs and network traffic may incur charges. AKS was stopped; stopping is not deletion.

**Cleanup status:** Planned; update only after verification.

```mermaid
flowchart LR
    E[Capture evidence / required backups] --> D[Disable release pipelines]
    D --> A[Destroy AKS root]
    A --> V[Destroy dev root]
    V --> F[Destroy foundation root]
    F --> B[Remove Bicep demo and project-only identities]
    B --> S[Verify teardown, retire state storage last]
```

Review destroy plans and project ownership, preserve unrelated Azure resources, and retain GitHub documentation and pipeline history. Do not remove the state backend before verifying infrastructure destruction.

## Further reading

- [Architecture design](docs/architecture.md)
- [AI-assisted validation review](docs/ai-assisted-review.md)
- [Day 5 AKS and Helm notes](docs/day-5.md)
- [All project documentation](docs/)
- [GitHub Actions execution history](../../actions)

**Key achievement:** demonstrated the same database-backed catalog through an automated Container Apps release and a manually managed AKS release, with traceable artifacts, private networking, federated identity, documented troubleshooting and repeatable validation.
