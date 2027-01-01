# Day 3 – Azure Cloud-Native Application Deployment

## Implemented

- GitHub Actions CI pipeline with OIDC authentication.
- Automated Docker image builds, validation and publishing to Azure Container Registry.
- Terraform-based Azure Container Apps infrastructure.
- Azure PostgreSQL 16 Flexible Server with private networking.
- Cross-region Global VNet Peering between East US and East US 2.
- Private DNS integration.
- Azure Key Vault secret management.
- Managed Identity and Azure RBAC.
- Public React frontend and internal FastAPI backend.
- Application health and readiness probes.
- Database initialization and end-to-end API validation.

## Troubleshooting

- Resolved East US PostgreSQL regional provisioning restrictions by deploying the database in East US 2.
- Configured cross-region private networking while preserving existing infrastructure.
- Resolved Terraform configuration drift by preserving the PostgreSQL availability zone and Microsoft.Storage service endpoint.
- Resolved provider checksum differences between macOS and Linux.

## Deployment Result

- Backend: Healthy.
- Frontend: Healthy.
- PostgreSQL connectivity: Successful.
- Product API: Six products returned successfully.
- Public application URL: https://frontend.icyriver-d7e5ae78.eastus.azurecontainerapps.io

## Development Environment Limitations

- Database initialization was performed interactively.
- The backend currently uses the PostgreSQL administrator account.
- Production hardening and automated deployment are planned for subsequent phases.