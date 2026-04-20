$ErrorActionPreference = "Stop"

$OrgAlias = "agentforce360"

Write-Host "Deploying source to org alias: $OrgAlias"
sf project deploy start `
  --target-org $OrgAlias `
  --source-dir force-app `
  --test-level RunLocalTests `
  --wait 30

Write-Host "Deployment completed for $OrgAlias"
