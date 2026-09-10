# Production GitOps on Google Cloud (GCP) GKE with Argo CD & Terraform

An end-to-end, enterprise-grade cloud-native deployment journey: Provisioning a 12-microservice e-commerce application (**Online Boutique**) on **Google Kubernetes Engine (GKE)** using **Terraform**, **Workload Identity Federation (WIF)**, **GitHub Actions CI/CD**, **Argo CD GitOps**, **Google-Managed SSL Certificates**, and **Headlamp Kubernetes Dashboard**.

---

## 1. Executive Summary & Architecture

This project implements a fully automated, declarative GitOps continuous delivery pipeline on Google Cloud Platform (GCP). The architecture eliminates static credentials by utilizing GCP Workload Identity Federation (OIDC) between GitHub Actions and Google Cloud, isolates administrative control planes from public customer traffic, and automates zero-downtime microservices synchronization via Argo CD.

### High-Level Architecture Diagram

```
                                  +-----------------------+
                                  |   Software Engineer   |
                                  +-----------+-----------+
                                              | (git push dev)
                                              v
                              +-------------------------------+
                              | GitHub Actions CI/CD Pipeline |
                              +---------------+---------------+
                                              |
                     +------------------------+------------------------+
                     | (WIF Keyless OIDC Auth)|                        | (Docker Buildx)
                     v                        v                        v
            +------------------+     +------------------+    +--------------------+
            | Terraform Remote |     | GKE Dev Cluster  |    | Artifact Registry  |
            | State (GCS)      |     | (VPC-Native GKE) |    | (Container Images) |
            +------------------+     +--------+---------+    +--------------------+
                                              |
                         +--------------------+--------------------+
                         | (GitOps Sync)                           |
                         v                                         v
            +--------------------------+              +--------------------------+
            | Namespace: argocd        |              | Namespace: headlamp      |
            | - Argo CD Control Plane  |              | - Headlamp Web Dashboard |
            | - Ingress (GCE LB)       |              | - Ingress (GCE LB)       |
            | - IP: 136.68.93.73       |              | - IP: 8.233.9.144        |
            +------------+-------------+              +--------------------------+
                         |
                         | (Reconciles k8s/overlays/dev)
                         v
            +------------------------------------+
            | Namespace: boutique-dev            |
            | - 12 Microservices (100% Running)  |
            |   (frontend, cart, checkout, etc.) |
            | - Ingress (GCE LB)                 |
            | - IP: 34.110.192.158               |
            +------------------------------------+
                                 ^
                                 | (Traffic)
                     +-----------+-----------+
                     | DNS: devopsstandard   |
                     | .name.ng              |
                     +-----------------------+
```

---

## 2. Technology Stack & Tooling

| Domain | Technology / Tool | Purpose |
| :--- | :--- | :--- |
| **Cloud Provider** | Google Cloud Platform (GCP) | Core cloud infrastructure provider |
| **Infrastructure as Code** | Terraform 1.5+ | Modular declarative infrastructure provisioning |
| **Remote State** | Google Cloud Storage (GCS) | Centralized, encrypted remote state backend |
| **Kubernetes Engine** | GKE (VPC-Native) | Managed Kubernetes cluster (`boutique-gke-cluster-dev`) |
| **Compute Scaling** | Spot & On-Demand Node Pools | Cost-optimized dynamic scaling (Spot for workers, On-Demand for core) |
| **GitOps Engine** | Argo CD (Helm v7) | Continuous reconciliation, drift correction & self-healing |
| **CI/CD Automation** | GitHub Actions | Automated linting, testing, image building, and infrastructure apply |
| **Security & Identity** | Workload Identity Federation (WIF) | Keyless, short-lived OIDC authentication (Zero static service account keys) |
| **Cluster Ingress** | Google Cloud GCE Ingress Controller | Container-native HTTP(S) Load Balancing via Network Endpoint Groups (NEGs) |
| **SSL / TLS** | GCP Managed Certificates (`networking.gke.io/v1`) | Automated SSL certificate issuance and continuous renewal |
| **Cluster Observability** | Headlamp Kubernetes Dashboard | Modern, secure cluster management interface |
| **Application** | Google Cloud Online Boutique | 12 polyglot microservices (Go, Java, Python, Node.js, C# .NET) |

---

## 3. Directory Structure

```
.
├── .github/
│   └── workflows/
│       ├── pr-checks.yaml          # Gitleaks, Hadolint, Terraform & Kustomize linting
│       ├── build-and-sign.yaml     # Docker buildx, Trivy vulnerability scans, Cosign signing
│       └── terraform-infra.yaml    # Automated Terraform apply/destroy & GitOps bootstrap
├── gitops/
│   └── argocd-apps/
│       ├── dev-application.yaml    # Argo CD Application spec targeting k8s/overlays/dev
│       ├── prod-application.yaml   # Argo CD Application spec targeting k8s/overlays/prod
│       └── app-of-apps.yaml        # Argo CD root declarative app-of-apps manifest
├── k8s/
│   ├── base/                       # 12 microservice deployments, services & service accounts
│   ├── headlamp/                   # Headlamp dashboard deployment, RBAC & Ingress
│   ├── argocd-ingress/             # Dedicated GCE Ingress & ManagedCertificate for Argo CD
│   └── overlays/
│       ├── dev/                    # Dev Kustomize overlay (boutique-dev namespace, limits, Ingress)
│       └── prod/                   # Prod Kustomize overlay (boutique-prod namespace, HA replicas)
├── src/                            # Polyglot source code for all microservices
└── terraform/
    ├── modules/
    │   ├── vpc/                    # Custom VPC, secondary IP ranges, Cloud Router, Cloud NAT
    │   ├── gke/                    # GKE cluster, On-Demand & Spot node pools
    │   ├── artifact-registry/      # Docker image repository
    │   ├── wif/                    # Workload Identity Pool and Provider for GitHub Actions
    │   └── argocd/                 # Helm chart deployment for Argo CD & repository secrets
    └── environments/
        ├── dev/                    # Dev environment configuration & dedicated static IPs
        └── prod/                   # Prod environment configuration
```

---

## 4. Architectural Deep Dive: Networking & Multi-Namespace Ingress

### The Challenge
In Google Kubernetes Engine with the GCE Ingress controller (`kubernetes.io/ingress.class: "gce"`):
1. **Kubernetes Namespace Isolation**: Standard Kubernetes Ingress objects cannot route traffic across different namespaces. Our three workloads live in separate namespaces:
   - `boutique-dev`: Storefront application
   - `argocd`: GitOps management UI
   - `headlamp`: Cluster administration UI
2. **GCP Forwarding Rule Limitation**: Each GCE Ingress creates an independent Google Cloud HTTP(S) Load Balancer with its own Forwarding Rule. Google Cloud strictly forbids multiple Forwarding Rules from sharing the same external static IP address.

Attempting to assign a single static IP across three separate Ingress resources results in:
```
googleapi: Error 400: Invalid value for field 'resource.IPAddress': 'Specified IP address is in-use'
```

### The Solution: Dedicated Static IPs & Ingress Separation
In Terraform, we provision three dedicated Global Static IP addresses. Each Ingress binds exclusively to its own IP:

| Portal | Ingress Object | Reserved Static IP | Subdomain |
| :--- | :--- | :--- | :--- |
| **Headlamp Dashboard** | `headlamp-ingress` | `8.233.9.144` (`boutique-ingress-ip-dev`) | `headlamp.devopsstandard.name.ng` |
| **Boutique Storefront** | `dev-frontend-ingress` | `34.110.192.158` (`boutique-frontend-ip-dev`) | `dev.devopsstandard.name.ng` |
| **Argo CD UI** | `argocd-server-ingress` | `136.68.93.73` (`boutique-argocd-ip-dev`) | `argocd.devopsstandard.name.ng` |

#### Benefits:
* **Blast-Radius Isolation**: If the public storefront experiences traffic spikes or DDoS attacks, administrators maintain guaranteed access to Argo CD and Headlamp on independent IPs and load balancers.
* **Cost Efficiency**: In GCP, global external static IPs are free when attached to active forwarding rules.
* **Automated SSL**: Each Ingress binds to its own `networking.gke.io/v1` `ManagedCertificate`, enabling Google's Certificate Authority to validate each domain and issue SSL certificates automatically.

---

## 5. GitOps Pipeline & Private Repository Access

Because the application manifests reside in a **private GitHub repository**, Argo CD requires secure authentication to reconcile cluster state against Git.

### Automated Repository Authentication in Terraform
We configured Terraform to declaratively manage the Argo CD repository secret:

```hcl
resource "kubernetes_secret_v1" "repo_credentials" {
  count = var.github_pat_token != "" ? 1 : 0

  metadata {
    name      = "repo-marketplace-microservices"
    namespace = "argocd"
    labels = {
      "argocd.argoproj.io/secret-type" = "repository"
    }
  }

  type = "Opaque"

  data = {
    type     = "git"
    url      = "https://github.com/devopsstandard/Marketplace-microservices.git"
    username = "devopsstandard"
    password = var.github_pat_token
  }

  depends_on = [helm_release.argocd]
}
```

In GitHub Actions, the workflow securely injects the `ARGOCD_GITHUB_TOKEN` secret during the Terraform run and validates the secret during cluster bootstrapping.

---

## 6. Verification: Microservices Health Status

All 12 microservices run continuously in the `boutique-dev` namespace:

```bash
$ kubectl get pods -n boutique-dev
NAME                                     READY   STATUS    RESTARTS   AGE
adservice-74f7bb9bd-2vl92                1/1     Running   0          18m
cartservice-66c6b87897-45bwr             1/1     Running   0          18m
checkoutservice-dcf4c5c7b-p2z9m          1/1     Running   0          18m
currencyservice-8fdf6cf9d-588kp          1/1     Running   0          18m
emailservice-588bb96b8-vzzp9             1/1     Running   0          18m
frontend-69f6964db8-tv5d6                1/1     Running   0          18m
loadgenerator-7948d79cff-6ggxn           1/1     Running   0          18m
paymentservice-6776dc5b75-5hc22          1/1     Running   0          18m
productcatalogservice-c4cfd98fb-spjqs    1/1     Running   0          18m
recommendationservice-676f957854-28nvp   1/1     Running   0          18m
redis-cart-6899b65948-98pzd              1/1     Running   0          18m
shippingservice-5dcc4d7bd-v7v5j          1/1     Running   0          18m
```

---

## 7. Operations Guide: Dashboard Access & Secret Retrieval

Run these commands in **Google Cloud Shell** or your authenticated terminal to retrieve the access credentials:

### 1. Argo CD Web UI Access

* **URL**: [https://argocd.devopsstandard.name.ng](https://argocd.devopsstandard.name.ng)
* **Username**: `admin`
* **Command to Retrieve Admin Password**:

```bash
echo -n "Argo CD Admin Password: "
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 --decode
echo ""
```

---

### 2. Headlamp Kubernetes Dashboard Access

* **URL**: [https://headlamp.devopsstandard.name.ng](https://headlamp.devopsstandard.name.ng)
* **Authentication Method**: ServiceAccount Token
* **Command to Generate Admin Access Token**:

```bash
echo "Headlamp Admin Token:"
kubectl -n headlamp create token headlamp-admin
```
*(Copy the generated JWT token and paste it directly into the Headlamp login prompt).*

---

### 3. Boutique Online Storefront

* **URL**: [https://dev.devopsstandard.name.ng](https://dev.devopsstandard.name.ng)
* Open directly in any modern browser to verify full e-commerce checkout workflows, product browsing, currency conversion, and recommendations.

---

## 8. Troubleshooting & Health Verification Commands

### Check Ingress & Static IP Binding
```bash
kubectl get ingress -A
```

### Check Google-Managed SSL Certificate Status
```bash
kubectl get managedcertificate -A
```
*(Certificates switch from `Provisioning` to `Active` within 10–15 minutes after DNS A-records are configured).*

### Force Immediate Argo CD Git Refresh & Sync
```bash
# Force hard refresh from Git repository
kubectl -n argocd patch app boutique-dev --type merge -p '{"metadata": {"annotations":{"argocd.argoproj.io/refresh":"hard"}}}'

# Trigger automated sync operation
kubectl -n argocd patch app boutique-dev --type merge -p '{"operation":{"sync":{"prune":true}}}'
```

### Check Argo CD Application Status
```bash
kubectl get application boutique-dev -n argocd
```

### Inspect Argo CD Repo Server Logs
```bash
kubectl logs -n argocd -l app.kubernetes.io/name=argocd-repo-server --tail=50
```

---

## 9. Key Engineering Lessons Learned

1. **GKE Authentication in CI/CD**: Standard Ubuntu runners lack `gke-gcloud-auth-plugin`. Using the official action `google-github-actions/get-gke-credentials@v2` avoids deprecation warnings and configures `KUBECONFIG` seamlessly.
2. **Terraform 1.5 Import Lifecycle**: Declarative `import { to = ... }` blocks are intended only for initial state population. Once resources are written to the remote GCS backend, import blocks must be removed to avoid duplicate import errors.
3. **Multi-Service GCE Ingress Design**: Because GCE Ingress allocates one Load Balancer per Ingress resource, separate namespaces require dedicated static IP reservations to prevent `Specified IP address is in-use` collisions.
4. **Transient Startup Events**: Modern microservices (especially Java and Python workloads) may take several seconds to initialize their gRPC endpoints on boot, causing transient initial liveness probe warnings. Checking the pod lifecycle state confirms overall 100% steady-state health.
