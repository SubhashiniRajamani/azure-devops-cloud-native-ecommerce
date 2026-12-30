
# Day 2 - Azure Infrastructure Automation

## Implemented

- Azure Blob Storage remote state backend
- Microsoft Entra authentication
- Reusable Terraform resource group module
- Reusable Terraform ACR module
- Terraform state locking
- Terraform plan and apply
- Terraform idempotency verification
- Reusable Azure Bicep modules
- Bicep what-if preview
- Bicep subscription-level deployment

## Troubleshooting

### GitHub large file rejection

Cause:
The downloaded AzureRM provider binary was
accidentally committed to Git.

Resolution:
Removed the .terraform directory from Git tracking,
updated .gitignore and amended the unpushed commit.

### ACR 409 Conflict - AlreadyInUse

Cause:
The requested container registry name was not
globally unique.

Resolution:
Checked registry name availability, updated
Terraform variables and generated a new plan.

### Saved Terraform plan is stale

Cause:
Attempted to reuse a previously applied plan.

Resolution:
Generated a fresh Terraform plan and verified
that no infrastructure changes were required.

## Security

- ACR admin account disabled
- Private Terraform state container
- Microsoft Entra authentication
- Environment credentials excluded from Git
- Azure resources organized using tags
