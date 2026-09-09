# Declarative imports for pre-created dev infrastructure into GCS remote state

import {
  to = google_compute_global_address.ingress_ip
  id = "projects/__PROJECT_ID__/global/addresses/boutique-ingress-ip-dev"
}

import {
  to = module.artifact_registry.google_artifact_registry_repository.repo
  id = "projects/__PROJECT_ID__/locations/__REGION__/repositories/boutique-containers-dev"
}

import {
  to = module.vpc.google_compute_network.vpc
  id = "projects/__PROJECT_ID__/global/networks/boutique-vpc-dev"
}

import {
  to = module.vpc.google_compute_subnetwork.subnet
  id = "projects/__PROJECT_ID__/regions/__REGION__/subnetworks/boutique-gke-subnet-dev"
}

import {
  to = module.vpc.google_compute_router.router
  id = "projects/__PROJECT_ID__/regions/__REGION__/routers/boutique-router-dev"
}

import {
  to = module.vpc.google_compute_router_nat.nat
  id = "__PROJECT_ID__/__REGION__/boutique-router-dev/boutique-nat-dev"
}

import {
  to = module.gke.google_service_account.gke_nodes_sa
  id = "projects/__PROJECT_ID__/serviceAccounts/boutique-gke-sa-dev@__PROJECT_ID__.iam.gserviceaccount.com"
}

import {
  to = module.gke.google_container_cluster.primary
  id = "projects/__PROJECT_ID__/locations/__REGION__-a/clusters/boutique-gke-cluster-dev"
}

import {
  to = module.gke.google_container_node_pool.ondemand_nodes
  id = "projects/__PROJECT_ID__/locations/__REGION__-a/clusters/boutique-gke-cluster-dev/nodePools/boutique-ondemand-dev"
}

import {
  to = module.gke.google_container_node_pool.spot_nodes[0]
  id = "projects/__PROJECT_ID__/locations/__REGION__-a/clusters/boutique-gke-cluster-dev/nodePools/boutique-spot-dev"
}
