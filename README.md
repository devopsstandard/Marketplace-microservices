Documentation link: https://fish-glove-229.notion.site/Zero-Trust-Automation-Architecture-Deploying-Chatwoot-n8n-on-GKE-with-Terraform-WIF-3d4045ff12d0806f865ffbc1568a6d8c?pvs=74
 
 # Online Boutique - Argo CD GitOps Multi-Environment Deployment

An enterprise-grade, cloud-native microservices platform running on **Google Kubernetes Engine (GKE)** managed via **Terraform** and continuously reconciled using **Argo CD** across separate `dev` and `prod` environments.

Modeled after the modular infrastructure and environment isolation patterns from the `QSR (chatwoot & n8n)` architecture.

---

## Architecture Overview

```
                          ┌────────────────────────┐
                          │   GitHub Repository    │
                          └───────────┬────────────┘
                                      │
            ┌─────────────────────────┴─────────────────────────┐
            ▼                                                   ▼
     [ dev branch ]                                      [ main branch ]
            │                                                   │
  GitHub Actions CI/CD                                GitHub Actions CI/CD
  (terraform-infra dev)                              (terraform-infra prod)
            │                                                   │
            ▼                                                   ▼
┌───────────────────────────────┐                   ┌───────────────────────────────┐
│       GKE DEV CLUSTER         │                   │       GKE PROD CLUSTER        │
│  (boutique-gke-cluster-dev)   │                   │  (boutique-gke-cluster-prod)  │
│                               │                   │                               │
│  ┌─────────────────────────┐  │                   │  ┌─────────────────────────┐  │
│  │   Argo CD (argocd ns)   │  │                   │  │   Argo CD (argocd ns)   │  │
│  └────────────┬────────────┘  │                   │  └────────────┬────────────┘  │
│               │ (Auto-sync)   │                   │               │ (Sync policy) │
│               ▼               │                   │               ▼               │
│  ┌─────────────────────────┐  │                   │  ┌─────────────────────────┐  │
│  │  Namespace:             │  │                   │  │  Namespace:             │  │
│  │  boutique-dev           │  │                   │  │  boutique-prod          │  │
│  │                         │  │                   │  │                         │  │
│  │  11 Microservices       │  │                   │  │  11 Microservices       │  │
│  │  (1 replica, dev limits)│  │                   │  │  (HA replicas, limits)  │  │
│  └─────────────────────────┘  │                   │  └─────────────────────────┘  │
└───────────────────────────────┘                   └───────────────────────────────┘
```

---

## Directory Structure

```
Argo cd deployment/
├── .env                          # Local CLI environment configuration (GITIGNORED)
├── .env.example                  # Template for local environment setup
├── .gitignore                    # Protects .env, tfvars, tfstate, credentials
├── .github/
│   └── workflows/
│       ├── terraform-infra.yaml  # Multi-environment infrastructure pipeline
│       └── build-and-gitops.yaml # Microservices build, validation & sync notification
├── scripts/
│   ├── local-setup.sh            # Local CLI dependency validator
│   ├── tf-local.ps1              # PowerShell runner for local Terraform with .env
│   ├── tf-local.sh               # Bash runner for local Terraform with .env
│   └── argocd-login.sh           # Retrieves initial admin password & port-forwarding
├── src/                          # Complete raw source code for all 11 microservices
│   ├── adservice/                # Java
│   ├── cartservice/              # C# .NET
│   ├── checkoutservice/          # Go
│   ├── currencyservice/          # Node.js
│   ├── emailservice/             # Python
│   ├── frontend/                 # Go (Web UI)
│   ├── loadgenerator/            # Python / Locust
│   ├── paymentservice/           # Node.js
│   ├── productcatalogservice/    # Go
│   ├── recommendationservice/    # Python
│   ├── shippingservice/          # Go
│   └── protos/                   # gRPC Protocol Buffers definitions
├── terraform/
│   ├── modules/
│   │   ├── vpc/                  # VPC, GKE Subnet, Cloud NAT & Router
│   │   ├── gke/                  # VPC-native cluster, node pools (On-demand/Spot)
│   │   ├── artifact-registry/    # Docker container registry
│   │   ├── wif/                  # GitHub Actions Workload Identity Federation
│   │   └── argocd/               # Argo CD Helm deployment & bootstrap
│   └── environments/
│       ├── dev/                  # Dev environment (Zonal, Spot nodes, single Argo CD)
│       └── prod/                 # Prod environment (Regional HA, multi-replica Argo CD)
├── k8s/
│   ├── base/                     # Base microservices manifests (11 services + Redis)
│   └── overlays/
│       ├── dev/                  # Kustomize overlay: boutique-dev namespace, 1 replica
│       └── prod/                 # Kustomize overlay: boutique-prod namespace, HA replicas
└── gitops/
    └── argocd-apps/
        ├── dev-application.yaml  # Argo CD Application pointing to k8s/overlays/dev
        ├── prod-application.yaml # Argo CD Application pointing to k8s/overlays/prod
        └── app-of-apps.yaml      # Parent App-of-Apps manifest
```

---

## 1. Quickstart & Local Setup

### Step 1: Configure Your Local Environment
Copy `.env.example` to `.env` and fill in your GCP project details:
```bash
cp .env.example .env
```
Edit `.env`:
```ini
GCP_PROJECT_ID="your-gcp-project-id"
GCP_PROJECT_NUMBER="123456789012"
GCP_REGION="us-central1"
GITHUB_REPO="your-github-username/argo-cd-deployment"
ENV_NAME="dev"
```

> [!NOTE]
> `.env` is listed in `.gitignore` and will never be committed to Git.

### Step 2: Validate Prerequisites
Run the dependency check script:
```bash
# On Linux / macOS / Git Bash
./scripts/local-setup.sh
```

---

## 2. Infrastructure Deployment (Terraform)

### Option A: Via Local CLI (Using `.env`)

Using the included helper scripts, Terraform automatically reads `project_id` and `region` from your `.env`:

**On Windows (PowerShell):**
```powershell
# Plan Dev Infrastructure
.\scripts\tf-local.ps1 -Environment dev -Action plan

# Apply Dev Infrastructure
.\scripts\tf-local.ps1 -Environment dev -Action apply

# Apply Prod Infrastructure
.\scripts\tf-local.ps1 -Environment prod -Action apply
```

**On Linux / macOS:**
```bash
# Initialize and apply dev
./scripts/tf-local.sh dev init
./scripts/tf-local.sh dev apply

# Apply prod
./scripts/tf-local.sh prod apply
```

### Option B: Via GitHub Actions CI/CD

Configure the following secrets in your GitHub repository (**Settings > Secrets and variables > Actions**):

| Secret Name | Description | Required |
| :--- | :--- | :--- |
| `GCP_PROJECT_ID` | Your Google Cloud Project ID | **Yes** |
| `GCP_PROJECT_NUMBER` | GCP Project Number (for WIF) | Recommended |
| `GCP_SA_KEY` | Service Account JSON Key | Optional (fallback if not using WIF) |

**Deployment triggers:**
- Pushing to the `dev` branch automatically runs `terraform apply` for `dev`.
- Pushing to the `main` branch automatically runs `terraform apply` for `prod`.
- Or run manually via **GitHub Actions > Terraform Infrastructure Pipeline > Run workflow** (choose `apply` or `destroy`).

---

## 3. Accessing Argo CD

Both `dev` and `prod` clusters have Argo CD installed in the `argocd` namespace.

### Retrieve Initial Password and Connect
Run the helper script:
```bash
./scripts/argocd-login.sh dev
```
Or manually:
```bash
# 1. Get GKE credentials
gcloud container clusters get-credentials boutique-gke-cluster-dev --region=us-central1-a

# 2. Retrieve admin password
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d

# 3. Port-forward UI
kubectl port-forward svc/argo-cd-argocd-server -n argocd 8080:443
```
Open **https://localhost:8080** in your browser:
- **Username:** `admin`
- **Password:** *(output from the command above)*

---

## 4. GitOps Workflow

### Deploying the Microservices via Argo CD
1. Update `gitops/argocd-apps/dev-application.yaml` with your repository URL.
2. Apply the application manifest:
   ```bash
   kubectl apply -f gitops/argocd-apps/dev-application.yaml
   ```
3. Argo CD will immediately sync `k8s/overlays/dev` into the `boutique-dev` namespace.
4. For production, apply `gitops/argocd-apps/prod-application.yaml` on the prod cluster to deploy `k8s/overlays/prod` into `boutique-prod`.

### Continuous GitOps Delivery
Whenever developers commit code changes to `src/` or update manifest replicas/resources in `k8s/overlays/`:
- In **Dev**: Argo CD detects changes within seconds, self-heals any cluster drift, and rolls out the new version automatically.
- In **Prod**: Argo CD detects changes and provides one-click manual synchronization or staged rollout according to the sync policy.
