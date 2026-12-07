$startTime = Get-Date
$clusterName = "k8s-fawry"
$existingClusters = @(kind get clusters 2>$null)

if ($existingClusters -notcontains $clusterName) {
    Write-Host "1. Creating KinD cluster '$clusterName'..." -ForegroundColor Cyan
    kind create cluster --name $clusterName --config KindCluster.yaml
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Cluster creation FAILED" -ForegroundColor Red
        exit 1
    }

    # Install network plugin that supports NetworkPolicy (Calico)
    Write-Host "2. Installing Calico CNI..." -ForegroundColor Cyan
    kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/tigera-operator.yaml
    kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.27.0/manifests/custom-resources.yaml

    # Install Nginx Ingress Controller
    Write-Host "3. Installing NGINX Ingress Controller..." -ForegroundColor Cyan
    kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

    # Pin Ingress controller to the control-plane node that holds ports 80/443
    kubectl patch deployment ingress-nginx-controller -n ingress-nginx --type='merge' -p '{"spec":{"template":{"spec":{"nodeSelector":{"ingress-ready":"true"}}}}}'

    Write-Output "Waiting for Nginx Ingress controller to be ready..."
    kubectl rollout status deployment/ingress-nginx-controller -n ingress-nginx --timeout=300s
} else {
    Write-Host "KinD cluster '$clusterName' already exists. Skipping cluster, Calico, and Ingress setup." -ForegroundColor Green
}

# Install Argo CD if not already present
$argoNs = kubectl get namespace argocd --ignore-not-found
if (-not $argoNs) {
    Write-Host "4. Installing Argo CD..." -ForegroundColor Cyan
    kubectl create namespace argocd
    kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Argo CD installation FAILED" -ForegroundColor Red
        exit 1
    }

    Write-Host "Waiting for Argo CD pods to be ready..." -ForegroundColor Cyan
    kubectl wait --for=condition=Ready pods --all -n argocd --timeout=300s
} else {
    Write-Host "Namespace 'argocd' already exists. Skipping Argo CD install." -ForegroundColor Green
}

$endTime = Get-Date
$duration = $endTime - $startTime

Write-Output "Cluster and Argo CD are ready! ($($duration.TotalSeconds) seconds)"