
# Day 5 - Azure Kubernetes Service and Helm

## Objective

Deploy CloudCart to Azure Kubernetes Service using
Terraform, Kubernetes manifests and Helm.

## Technologies Used

- Azure Kubernetes Service
- Terraform
- Kubernetes
- Helm 4
- Azure Container Registry
- Azure Key Vault
- Microsoft Entra Workload Identity
- Secrets Store CSI Driver
- Azure CNI Overlay
- Azure RBAC
- Azure PostgreSQL Flexible Server

## AKS Infrastructure

| Component | Configuration |
|---|---|
| AKS cluster | aks-cloudcart-dev |
| Resource group | rg-cloudcart-aks |
| Region | East US 2 |
| Kubernetes version | 1.37.2 |
| Management pricing tier | Free |
| Node pool | System |
| Node count | 2 |
| VM size | Standard_D4ds_v6 |
| Networking | Azure CNI Overlay |
| Authentication | Microsoft Entra ID |
| Terraform state | aks.tfstate |

## Infrastructure as Code

Created reusable Terraform AKS module:

infrastructure/terraform/modules/aks/

Created independent AKS environment:

infrastructure/terraform/environments/aks/

Provisioned 15 Terraform-managed resources.

Reused existing ACR, PostgreSQL, Private DNS and Key Vault
resources without replacing the Azure Container Apps deployment.

## Networking

- Container Apps VNet: 10.20.0.0/16
- Database VNet: 10.21.0.0/16
- AKS VNet: 10.22.0.0/16
- AKS node subnet: 10.22.0.0/24
- Kubernetes pod CIDR: 10.244.0.0/16
- Kubernetes service CIDR: 10.240.0.0/16

Configured bidirectional VNet peering and private DNS
resolution for PostgreSQL connectivity.

## Security

Implemented:

- User-assigned managed identities
- Azure RBAC
- ACR pull permissions
- Microsoft Entra authentication for Kubernetes
- Kubernetes Workload Identity
- OIDC federation
- Azure Key Vault Secrets Store CSI Driver
- Kubernetes ServiceAccount authentication

Database credentials are retrieved from Azure Key Vault
and synchronized into a Kubernetes Secret at runtime.

No database passwords are committed to GitHub.

## Kubernetes Deployment

Native Kubernetes manifests:

kubernetes/manifests/

Created:

- Namespace
- ConfigMap
- ServiceAccount
- SecretProviderClass
- Frontend Deployment
- Backend Deployment
- ClusterIP Services

Configured resource requests, limits, liveness probes,
readiness probes and rolling update strategies.

## Helm Chart

Reusable application chart:

kubernetes/helm/cloudcart/

Configured parameterized image tags, replica counts,
database configuration and workload identity settings.

Migrated existing Kubernetes resources to Helm management.

Added pod topology spread constraints.

Verified frontend and backend replicas were distributed
across both worker nodes.

## Scaling and Rollback

Successfully performed:

- Initial deployment with four application pods
- Horizontal scaling to six application pods
- Rolling Docker image update
- Helm rollback to the original application configuration

Final successful Helm release: Revision 7.

## Troubleshooting

### Azure VM quota restrictions

The initially selected VM family had insufficient quota.

Reviewed regional and VM-family quotas and selected an
available alternative VM size.

### Port forwarding failure

The original forwarding command bound to IPv6 while
the HTTP request targeted IPv4.

Resolved by explicitly binding to 127.0.0.1 and
using port 18080.

### Helm field ownership conflict

The existing Kubernetes deployment fields were managed
by kubectl-client-side-apply.

Helm 4 server-side apply reported conflicts when changing
replicas and container images.

Resolved the conflicts using:

helm upgrade --force-conflicts

Successfully completed scaling, image updates and rollback.

## Validation Results

| Test | Result |
|---|---|
| AKS cluster provisioning | Passed |
| Worker nodes | 2 Ready |
| ACR image pull | Passed |
| Kubernetes deployments | Passed |
| Key Vault secret retrieval | Passed |
| Private PostgreSQL connectivity | Passed |
| Product API | 6 products returned |
| Helm installation | Passed |
| Pod distribution | Verified across both nodes |
| Horizontal scaling | Passed |
| Rolling image update | Passed |
| Helm rollback | Passed |

## Conclusion

Successfully deployed CloudCart to Azure Kubernetes
Service using Infrastructure as Code, Kubernetes,
Helm and passwordless workload authentication.
