$ErrorActionPreference = 'Stop'
$kubeOptions = @('--context', 'docker-desktop', '--namespace', 'default')
$apps = @('angular-app', 'record-service', 'crm-integration-service', 'kafka', 'mysql')

# Remove only the workloads and their Services to keep the MySQL and Kafka data volumes.
kubectl @kubeOptions delete deployment @apps --ignore-not-found
if ($LASTEXITCODE -ne 0) {
    throw 'Failed to remove the Integration Workbench deployments.'
}

kubectl @kubeOptions delete service @apps --ignore-not-found
if ($LASTEXITCODE -ne 0) {
    throw 'Failed to remove the Integration Workbench services.'
}

Write-Host 'Integration Workbench is stopped. MySQL and Kafka data are preserved.'
