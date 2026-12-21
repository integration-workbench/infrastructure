$ErrorActionPreference = 'Stop'
$kubeOptions = @('--context', 'docker-desktop', '--namespace', 'default')
$apps = @('crm-integration-service', 'record-service', 'angular-app')

function Invoke-Kubectl {
    & kubectl @kubeOptions @args
    if ($LASTEXITCODE -ne 0) {
        throw "kubectl failed while running $($args[0])."
    }
}

function Set-LocalSecret {
    $manifest = Invoke-Kubectl create secret generic @args --dry-run=client -o yaml
    $manifest | & kubectl @kubeOptions apply --server-side --force-conflicts -f -
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not apply the Kubernetes Secret.'
    }
}

Push-Location -LiteralPath $PSScriptRoot
try {
    $signingDir = Join-Path $env:USERPROFILE '.secrets\crm-integration-service'
    $keyPath = Join-Path $signingDir 'server.key'
    $certPath = Join-Path $signingDir 'server.crt'

    Get-Item -LiteralPath @('crm.env', 'record.env', 'mysql.env', $keyPath, $certPath) |
        Out-Null

    Invoke-Kubectl wait --for=condition=Ready node/docker-desktop --timeout=30s

    foreach ($app in $apps) {
        docker --context desktop-linux build -t "${app}:local" "../$app"
        if ($LASTEXITCODE -ne 0) {
            throw "Docker build failed for $app."
        }
    }

    Set-LocalSecret mysql-env --from-env-file=mysql.env
    Set-LocalSecret record-service-env --from-env-file=record.env
    Set-LocalSecret crm-integration-service-env --from-env-file=crm.env
    Set-LocalSecret crm-salesforce-signing `
        "--from-file=server.key=$keyPath" `
        "--from-file=server.crt=$certPath"

    Invoke-Kubectl apply -f k8s/mysql.yaml
    Invoke-Kubectl rollout status deployment/mysql --timeout=180s

    Invoke-Kubectl apply -f k8s/kafka.yaml
    Invoke-Kubectl rollout status deployment/kafka --timeout=180s

    foreach ($app in $apps) {
        $existing = Invoke-Kubectl get "deployment/$app" --ignore-not-found -o name
        Invoke-Kubectl apply -f "k8s/$app.yaml"

        if ($existing) {
            Invoke-Kubectl rollout restart "deployment/$app"
        }

        Invoke-Kubectl rollout status "deployment/$app" --timeout=180s
    }

    $url = 'http://localhost:14200'
    $deadline = (Get-Date).AddSeconds(90)

    do {
        try {
            $page = Invoke-RestMethod -Uri "$url/contacts?page=0&size=1" -TimeoutSec 5
            if ($page.PSObject.Properties['contacts']) {
                Write-Host "Integration Workbench is ready at $url"
                return
            }
        } catch {
            # Angular or its backend may still be starting.
        }

        Start-Sleep -Seconds 2
    } while ((Get-Date) -lt $deadline)

    throw "The deployments rolled out, but $url/contacts did not return a contact page."
} finally {
    Pop-Location
}