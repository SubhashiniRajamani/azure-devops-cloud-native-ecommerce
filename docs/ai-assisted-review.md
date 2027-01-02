# CloudCart AI-assisted infrastructure review

On 2 January 2027, Codex inspected the CloudCart infrastructure layout, created
[`scripts/validate-repo.sh`](../scripts/validate-repo.sh), and tested it locally
on macOS. All checks passed with exit code `0`.

## Run the checks

Install Terraform, Helm, Azure CLI and the Bicep compiler. The script looks for
`bicep` on `PATH` and then in the Azure CLI configuration directory.

Run this command from the repository root.

```bash
./scripts/validate-repo.sh
```

Each check prints `PASS` or `FAIL`. A missing prerequisite stops the run.
After discovery, the script continues through individual validation failures
and exits with code `1` if any check fails or a source category is missing.

## Results

| Check | Scope | Result |
| --- | --- | --- |
| Tool availability | Terraform, Helm, Azure CLI and Bicep | PASS |
| Terraform formatting | 29 `.tf` files under `infrastructure/terraform` | PASS |
| Bicep compilation | `infrastructure/bicep/main.bicep` and two local modules | PASS |
| Helm lint | `kubernetes/helm/cloudcart` | PASS |
| Helm rendering | Default chart values produced nonempty YAML | PASS |

Helm recommended adding a chart icon. This was informational and the chart
was left unchanged.

Bash syntax validation passed. Running the script from outside the repository
also succeeded. A separate temporary fixture with invalid Terraform formatting,
invalid Bicep and a broken Helm chart triggered all four validation failures
and returned exit code `1`. Linux execution remains unverified.

## Scope and limitations

- The script discovers sources recursively. It checks formatting with
  `terraform fmt -check` on individual `.tf` files. It skips variable files
  and does not initialize Terraform, read state or generate a plan.
- Bicep runs with `--no-restore`. External modules must already be available
  to the compiler. Compilation does not verify Azure permissions or deployment.
- Helm uses an isolated configuration and renders locally. The checks do not
  cover standalone Kubernetes manifests, cluster API compatibility or admission
  policies.
- The review required no Azure login, resource changes or edits to existing
  infrastructure configuration.
