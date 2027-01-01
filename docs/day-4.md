
# Day 4 - CI/CD Automation with GitHub Actions and Azure DevOps

## Objective

Implement and validate continuous integration and delivery
for the CloudCart application using GitHub Actions and
Azure DevOps Pipelines.

## Tools and Technologies

- GitHub Actions
- Azure DevOps Pipelines
- Docker
- Docker Compose
- Azure Container Registry
- Azure Container Apps
- Microsoft Entra ID
- Workload Identity Federation
- Azure RBAC
- Azure CLI
- Terraform

## 1. GitHub Actions CI/CD

Implemented a multi-job CI/CD workflow consisting of:

- Application build and testing
- Database connectivity validation
- Docker image creation
- Image publishing to Azure Container Registry
- Automated deployment to Azure Container Apps
- Revision readiness verification
- End-to-end smoke testing

Pipeline configuration:

`.github/workflows/ci.yml`

Docker images are versioned using the Git commit SHA.

## 2. Azure DevOps CI/CD

Created a private Azure DevOps project named CloudCart
and connected it to the GitHub source repository.

Implemented a four-stage YAML pipeline:

1. Build and Test
2. Publish Docker Images
3. Deploy to Azure Container Apps
4. Smoke Tests

Pipeline configuration:

`azure-pipelines.yml`

The Azure DevOps pipeline is manually triggered to avoid
competing automatic deployments with GitHub Actions.

## 3. Authentication and Authorization

Configured passwordless authentication using
Microsoft Entra Workload Identity Federation.

Separate application identities:

- cloudcart-github-actions
- cloudcart-azure-devops

Azure DevOps service connection:

- Name: sc-cloudcart-dev
- Type: Azure Resource Manager
- Authentication: Workload Identity Federation

Assigned scoped Azure RBAC permissions:

| Role | Scope |
|---|---|
| AcrPush | Azure Container Registry |
| Container Apps Contributor | Development resource group |

No permanent Azure client secrets are stored in the
pipeline configuration.

## 4. Deployment Strategy

Both frontend and backend applications are deployed
using versioned Docker images.

GitHub Actions image tagging:

`<commit-sha>`

Azure DevOps image tagging:

`ado-<commit-sha>-<build-id>`

Terraform manages infrastructure configuration, while
CI/CD pipelines manage application image deployment.

Terraform lifecycle ignore_changes is configured for
container image attributes to avoid reverting
pipeline-managed application versions.

## 5. Rollback and Recovery

Performed a manual rollback by deploying previously
published Docker image versions from ACR.

Validated application functionality after rollback
and restored the latest application versions.

## 6. Troubleshooting

### Azure DevOps authentication failure

Problem:

Automatic Azure Resource Manager service connection
configuration returned HTTP 500.

Resolution:

- Created a dedicated Microsoft Entra app registration.
- Configured the service connection manually.
- Added the federated identity credential.
- Assigned scoped Azure RBAC permissions.
- Successfully executed Azure DevOps pipelines.

### AADSTS70025

Problem:

The application did not have a configured federated
identity credential.

Resolution:

Added the issuer and subject identifier generated
by Azure DevOps to the Microsoft Entra application.

## 7. Deployment Verification

Both Azure DevOps pipeline definitions executed
successfully.

Verified deployed image tag:

`ado-7a8da7e7f5c5bef518affdb63c753044e87b7c06-6`

| Component | Result |
|---|---|
| GitHub Actions CI/CD | Passed |
| Azure DevOps CI/CD | Passed |
| Backend deployment | Passed |
| Frontend deployment | Passed |
| Frontend health endpoint | Healthy |
| PostgreSQL connectivity | Passed |
| Product API | 6 products returned |
| Manual rollback and recovery | Passed |

## 8. Key Learning Outcomes

- Multi-stage YAML pipeline development
- Passwordless cloud authentication
- Least-privilege RBAC
- Container image versioning
- Automated container deployments
- Application health checks
- Smoke testing
- Rollback and recovery
- Infrastructure and application lifecycle separation
- CI/CD authentication troubleshooting

## Conclusion

Successfully implemented and validated a cloud-native
CI/CD delivery process using both GitHub Actions
and Azure DevOps Pipelines.

The CloudCart application is operational on Azure
Container Apps with PostgreSQL-backed functionality.
