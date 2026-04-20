$ErrorActionPreference = "Stop"

$OrgAlias = "agentforce360"

Write-Host "Running Apex tests in org alias: $OrgAlias"
sf apex run test `
  --target-org $OrgAlias `
  --tests Agentforce360OrchestratorTest `
  --code-coverage `
  --wait 30 `
  --result-format human

Write-Host "Tests completed for $OrgAlias"
