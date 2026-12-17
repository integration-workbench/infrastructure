$ErrorActionPreference = 'Stop'
$kubeOptions = @('--context', 'docker-desktop', '--namespace', 'default')
$apps = @('angular-app', 'record-service', 'crm-integration-service', 'mysql')

# Remove only the workloads and their Services to keep the MySQL data volume.
kubectl @kubeOptions delete deployment @apps --ignore-not-found
if ($LASTEXITCODE -ne 0) {
    throw 'Failed to remove the Integration Workbench deployments.'
}

kubectl @kubeOptions delete service @apps --ignore-not-found
if ($LASTEXITCODE -ne 0) {
    throw 'Failed to remove the Integration Workbench services.'
}

Write-Host 'Integration Workbench is stopped. MySQL data is preserved.'
