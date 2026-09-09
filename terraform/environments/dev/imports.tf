# Declarative imports for pre-created dev infrastructure into GCS remote state

import {
  to = google_compute_global_address.ingress_ip
  id = "projects/${var.project_id}/global/addresses/boutique-ingress-ip-dev"
}

import {
  to = module.artifact_registry.google_artifact_registry_repository.repo
  id = "projects/${var.project_id}/locations/${var.region}/repositories/boutique-containers-dev"
}

import {
  to = module.vpc.google_compute_network.vpc
  id = "projects/${var.project_id}/global/networks/boutique-vpc-dev"
}

import {
  to = module.vpc.google_compute_subnetwork.subnet
  id = "projects/${var.project_id}/regions/${var.region}/subnetworks/boutique-gke-subnet-dev"
}

import {
  to = module.vpc.google_compute_router.router
  id = "projects/${var.project_id}/regions/${var.region}/routers/boutique-router-dev"
}

import {
  to = module.vpc.google_compute_router_nat.nat
  id = "${var.project_id}/${var.region}/boutique-router-dev/boutique-nat-dev"
}

import {
  to = module.gke.google_service_account.gke_nodes_sa
  id = "projects/${var.project_id}/serviceAccounts/boutique-gke-sa-dev@${var.project_id}.iam.gserviceaccount.com"
}

import {
  to = module.gke.google_container_cluster.primary
  id = "projects/${var.project_id}/locations/us-central1-a/clusters/boutique-gke-cluster-dev"
}

import {
  to = module.gke.google_container_node_pool.ondemand_nodes
  id = "projects/${var.project_id}/locations/us-central1-a/clusters/boutique-gke-cluster-dev/nodePools/boutique-ondemand-dev"
}

import {
  to = module.gke.google_container_node_pool.spot_nodes[0]
  id = "projects/${var.project_id}/locations/us-central1-a/clusters/boutique-gke-cluster-dev/nodePools/boutique-spot-dev"
}
