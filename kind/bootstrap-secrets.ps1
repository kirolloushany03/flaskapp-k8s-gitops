$NS = "flaskapp-lab"

Write-Host "1. Ensuring Namespace '$NS' exists..." -ForegroundColor Cyan
kubectl create namespace $NS --dry-run=client -o yaml | kubectl apply -f -
if ($LASTEXITCODE -ne 0) { exit 1 }

Write-Host "2. Checking Docker Registry Secret (regcred)..." -ForegroundColor Cyan
$regcredExists = kubectl get secret regcred -n $NS --ignore-not-found
if (-not $regcredExists) {
    $dockerUser = $env:DOCKERHUB_USER
    if (-not $dockerUser) { $dockerUser = Read-Host "Docker Hub username" }

    $plainPat = $env:DOCKERHUB_TOKEN
    if (-not $plainPat) {
        $secure = Read-Host "Docker Hub access token (read-only)" -AsSecureString
        $BSTR = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try { $plainPat = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($BSTR) }
        finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR) }
    }

    kubectl create secret docker-registry regcred `
      --docker-server=https://index.docker.io/v1/ `
      --docker-username=$dockerUser `
      --docker-password=$plainPat `
      --namespace=$NS

    $plainPat = $null
    if ($LASTEXITCODE -ne 0) { Write-Host "regcred FAILED" -ForegroundColor Red; exit 1 }
    Write-Host "regcred created securely in memory!" -ForegroundColor Green
} else {
    Write-Host "regcred already exists. Skipping." -ForegroundColor Green
}

Write-Host "3. Checking MySQL Secret (mysql-secret)..." -ForegroundColor Cyan
$mysqlSecretExists = kubectl get secret mysql-secret -n $NS --ignore-not-found
if (-not $mysqlSecretExists) {
    $plainDbPass = $env:MYSQL_PASSWORD
    if (-not $plainDbPass) {
        $secureDb = Read-Host "Enter MySQL password (for lab use: root)" -AsSecureString
        $BSTR = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureDb)
        try { $plainDbPass = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($BSTR) }
        finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($BSTR) }
    }

    kubectl create secret generic mysql-secret `
      --from-literal=MYSQL_ROOT_PASSWORD="$plainDbPass" `
      --from-literal=MYSQL_PASSWORD="$plainDbPass" `
      --namespace=$NS

    $plainDbPass = $null
    if ($LASTEXITCODE -ne 0) { Write-Host "mysql-secret FAILED" -ForegroundColor Red; exit 1 }
    Write-Host "mysql-secret created securely in memory!" -ForegroundColor Green
} else {
    Write-Host "mysql-secret already exists. Skipping." -ForegroundColor Green
}

Write-Host "4. Setting up TLS Certificate & Secret (flask-tls-secret)..." -ForegroundColor Cyan
$crtPath = Join-Path $PSScriptRoot "tls.crt"
$keyPath = Join-Path $PSScriptRoot "tls.key"
if (-not (Test-Path $crtPath) -or -not (Test-Path $keyPath)) {
    openssl req -x509 -nodes -days 365 -newkey rsa:2048 `
      -keyout $keyPath -out $crtPath `
      -subj "/CN=flask-app.com"
}
kubectl create secret tls flask-tls-secret `
  --cert=$crtPath `
  --key=$keyPath `
  --namespace=$NS `
  --dry-run=client -o yaml | kubectl apply -f -

Write-Host "Bootstrap Completed! Secrets in '$NS':" -ForegroundColor Green
kubectl get secrets -n $NS