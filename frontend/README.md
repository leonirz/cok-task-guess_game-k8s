# Guess Game — Deploy no Kubernetes (`k3d` + Helm)

Este repositório contém o empacotamento e a orquestração da aplicação **Guess Game** (Frontend React/NGINX, Backend Flask e Banco de Dados PostgreSQL) utilizando **Kubernetes (`k3d`)** e **Helm Charts**, mantendo o código-fonte original da aplicação intacto.

---

## Principais Boas Práticas

- **Helm Chart (`charts/guess-game/`):** Empacotamento limpo e parametrizado via `values.yaml` para facilitar instalação, atualização e remoção.
- **Containers Não-Root (Bônus de Segurança):**
  - **Backend (Flask):** Executado com usuário dedicado `appuser` (UID `1000`).
  - **Frontend (NGINX):** Baseado na imagem oficial `nginxinc/nginx-unprivileged:1.27-alpine` (UID `101`), escutando na porta não privilegiada `8080`.
- **Sem tag `:latest`:** Todas as imagens utilizam tags de versão explícitas (`1.0.0`, `16-alpine`).
- **AutoScale (HPA):** Configurado no backend com base em `requests` de CPU e alvo médio de **`70%`** (evitando oscilações excessivas de réplicas).
- **Liveness e Readiness Probes:** Configuradas no PostgreSQL, Backend e Frontend com limiares distintos para garantir estabilidade sob carga.
- **Persistência de Dados:** Banco de dados PostgreSQL configurado com `PersistentVolumeClaim` (`postgres-data-pvc`).
- **Configuração Externalizada:** Variáveis não sensíveis em `ConfigMap` e credenciais em `Secret`.
- **Ingress:** Exposição externa da aplicação em `http://localhost:8080` com proxy reverso `/api/` no NGINX direcionando para o Service `backend:5000`.

---

## Estrutura do Projeto

```text
cok-task-guess_game-k8s/
├── charts/
│   └── guess-game/
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
│           ├── _helpers.tpl
│           ├── namespace.yaml
│           ├── secret.yaml
│           ├── configmap.yaml
│           ├── postgres-pvc.yaml
│           ├── postgres-deployment.yaml
│           ├── postgres-service.yaml
│           ├── backend-deployment.yaml
│           ├── backend-service.yaml
│           ├── backend-hpa.yaml
│           ├── frontend-deployment.yaml
│           ├── frontend-service.yaml
│           └── ingress.yaml
├── frontend/
│   ├── Dockerfile          # Multi-stage build com nginx-unprivileged (porta 8080)
│   └── default.conf        # Proxy reverso /api/ -> http://backend:5000/
├── Dockerfile              # Backend Flask rodando como appuser (UID 1000)
├── docker-compose.yml
├── requirements.txt
└── run.py
```

---

## Pré-requisitos

Certifique-se de ter as seguintes ferramentas instaladas:

- **Docker**
- **k3d**
- **kubectl**
- **Helm (v3+)**

Para verificar as versões:

```bash
docker --version && k3d --version && kubectl version --client && helm version
```
# Em caso negativo:
# Install k3d
```bash
curl -s https://raw.githubusercontent.com/k3d-io/k3d/main/install.sh | bash
```

# Install kubectl (if not already installed)
```bash
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
rm kubectl
```

# Install Helm (if not already installed)
```bash
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

# UP Test
```bash
k3d --version && kubectl version --client && helm version
```

---

## Como Executar Localmente no `k3d`

### 1. Clone o repositório

```bash
git clone https://github.com/leonirz/cok-task-guess_game-k8s.git
cd cok-task-guess_game-k8s
```

### 2. Faça o build das imagens com tags de versão

```bash
# Backend (Flask - usuário não-root)
docker build -t guess-game-backend:1.0.0 .

# Frontend (React + nginx-unprivileged)
docker build -t guess-game-frontend:1.0.0 ./frontend
```

### 3. Crie o cluster `k3d` e importe as imagens locais

```bash
# Cria o cluster mapeando a porta local 8080 para a porta 80 do LoadBalancer do k3d
k3d cluster create guess-game-cluster -p "8080:80@loadbalancer"

# Importa as imagens locais diretamente para dentro do cluster
k3d image import guess-game-backend:1.0.0 guess-game-frontend:1.0.0 -c guess-game-cluster
```

### 4. Instale a aplicação com Helm

```bash
helm upgrade --install guess-game ./charts/guess-game
```

### 5. Verifique o status dos recursos

```bash
kubectl get all,ingress,pvc -n guess-game
```

Aguarde até que os pods `db`, `backend` (2 réplicas iniciais) e `frontend` estejam com status **`1/1 Running`**.

---

## Como Acessar e Testar

Abra o navegador em:

- **Aplicação:** `http://localhost:8080`
- **Criar partida (Maker):** `http://localhost:8080/maker` — informe uma palavra/senha secreta e clique em **Create Game** para obter o **Game ID**.
- **Adivinhar (Breaker):** `http://localhost:8080/breaker` — informe o **Game ID** gerado e envie seu palpite.

### Comandos úteis de validação

```bash
# Verificar logs do backend
kubectl logs -l app=backend -n guess-game --tail=50

# Verificar logs do frontend (NGINX)
kubectl logs -l app=frontend -n guess-game --tail=30

# Verificar status do HPA
kubectl get hpa -n guess-game

# Testar persistência reiniciando o pod do banco de dados
kubectl rollout restart deployment/db -n guess-game
```

---

## Como Remover o Ambiente

```bash
# Remove a release do Helm
helm uninstall guess-game

# (Opcional) Remove o cluster k3d criado
k3d cluster delete guess-game-cluster
```

---

## Nota sobre Configuração e Variáveis de Ambiente

O backend (`guess/__init__.py`) espera as variáveis `FLASK_APP`, `FLASK_DB_TYPE=postgres`, `FLASK_DB_HOST`, `FLASK_DB_PORT`, `FLASK_DB_NAME`, `FLASK_DB_USER` e `FLASK_DB_PASSWORD`. Todas já estão configuradas nos templates `configmap.yaml` e `secret.yaml` do Helm Chart. Para customizar valores (como credenciais ou limites de CPU/memória), edite `charts/guess-game/values.yaml`.