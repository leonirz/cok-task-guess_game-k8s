
# Install k3d
curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash

# Install kubectl (if not already installed)
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
rm kubectl

# Install Helm (if not already installed)
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# UP Test
k3d --version && kubectl version --client && helm version

Bash
# 1. Build versioned images (no :latest tag)
docker build -t guess-game-backend:1.0.0 .
docker build -t guess-game-frontend:1.0.0 ./frontend

# 2. Create the k3d cluster (if not created yet) mapping port 8080 to the load balancer
k3d cluster create guess-game-cluster -p "8080:80@loadbalancer"

# 3. Import local images directly into the k3d cluster
k3d image import guess-game-backend:1.0.0 guess-game-frontend:1.0.0 -c guess-game-cluster

# 4. Install (or upgrade) the application using Helm
helm upgrade --install guess-game ./charts/guess-game

# 5. Check pods, services, HPA and Ingress status
kubectl get all,ingress -n guess-game


# After fix the BUG settings

    # Apply updated ConfigMap and Secret via Helm
    helm upgrade guess-game ./charts/guess-game

    # Restart backend pods to load the new environment variables
    kubectl rollout restart deployment/backend -n guess-game

    # Watch until backend pods are Running and Ready (1/1)
    kubectl get pods -n guess-game -w