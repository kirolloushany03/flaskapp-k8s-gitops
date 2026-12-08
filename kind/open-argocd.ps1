$secret = kubectl -n argocd get secret argocd-initial-admin-secret --ignore-not-found -o jsonpath="{.data.password}"
if ($secret) {
    $pass = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($secret))
    Write-Host "Argo CD Admin -> Username: admin | Password: $pass" -ForegroundColor Yellow
}
Write-Host "Opening Argo CD UI at https://localhost:9123 (Press Ctrl+C to stop)..." -ForegroundColor Cyan
kubectl port-forward svc/argocd-server -n argocd 9123:443