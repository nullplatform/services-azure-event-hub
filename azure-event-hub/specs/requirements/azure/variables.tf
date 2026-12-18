variable "principal_id" {
  description = "Object id of an identity managed elsewhere that the worker runs as: a service principal (its object id, not the application id) or a managed identity's principal id. Leave null and set workload_identity to have this module create the identity."
  type        = string
  default     = null

  validation {
    condition     = var.principal_id == null || can(regex("^[0-9a-fA-F-]{36}$", var.principal_id))
    error_message = "principal_id must be an object id (a UUID)."
  }
}

variable "workload_identity" {
  description = <<-EOT
    Creates the worker's identity for AKS Workload Identity: a user-assigned
    managed identity, federated with the Kubernetes ServiceAccount the worker
    runs as, and gives it the roles of this module. Null (the default) uses
    principal_id instead; set exactly one of the two.

    - resource_group_name, location: where the managed identity lives.
    - oidc_issuer_url: the AKS cluster's OIDC issuer (oidc_issuer_url of
      azurerm_kubernetes_cluster, with oidc_issuer_enabled and
      workload_identity_enabled on).
    - kubernetes_namespace: the agent's worker namespace.
    - service_account_name: the ServiceAccount of the agent's
      worker_service_accounts entry. Default np-worker-azure-event-hub.
    - name: of the managed identity. Default id-<service_account_name>.
  EOT
  type = object({
    resource_group_name  = string
    location             = string
    oidc_issuer_url      = string
    kubernetes_namespace = string
    service_account_name = optional(string)
    name                 = optional(string)
    tags                 = optional(map(string), {})
  })
  default = null

  validation {
    condition     = var.workload_identity == null || startswith(try(var.workload_identity.oidc_issuer_url, ""), "https://")
    error_message = "workload_identity.oidc_issuer_url must be the cluster's OIDC issuer URL (https://...)."
  }

  validation {
    condition     = var.workload_identity == null || can(regex("^[a-z0-9]([-a-z0-9]*[a-z0-9])?$", coalesce(try(var.workload_identity.service_account_name, null), "np-worker-azure-event-hub")))
    error_message = "workload_identity.service_account_name must be a valid Kubernetes name (lowercase letters, digits and dashes)."
  }
}

variable "principal_type" {
  description = "Type of the principal: ServicePrincipal (also for managed identities), User or Group. Knowing it lets Azure assign a principal created moments before, without waiting for replication."
  type        = string
  default     = "ServicePrincipal"

  validation {
    condition     = contains(["ServicePrincipal", "User", "Group"], var.principal_type)
    error_message = "principal_type must be ServicePrincipal, User or Group."
  }
}

variable "eventhub_namespace_id" {
  description = "Resource id of the existing Event Hubs namespace the service creates event hubs in (the worker's EVENTHUB_NAMESPACE): /subscriptions/<id>/resourceGroups/<rg>/providers/Microsoft.EventHub/namespaces/<name>."
  type        = string

  validation {
    condition     = can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\\.EventHub/namespaces/[^/]+$", var.eventhub_namespace_id))
    error_message = "eventhub_namespace_id must be the namespace's resource id: /subscriptions/<id>/resourceGroups/<rg>/providers/Microsoft.EventHub/namespaces/<name>."
  }
}

variable "tfstate_container_id" {
  description = "Resource Manager id of the blob container holding the OpenTofu state (the worker's AZURE_TFSTATE_CONTAINER): /subscriptions/<id>/resourceGroups/<rg>/providers/Microsoft.Storage/storageAccounts/<account>/blobServices/default/containers/<name>. Null when the state stays on the worker (trials only)."
  type        = string
  default     = null

  validation {
    condition     = var.tfstate_container_id == null || can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\\.Storage/storageAccounts/[^/]+/blobServices/default/containers/[^/]+$", var.tfstate_container_id))
    error_message = "tfstate_container_id must be null or the container's Resource Manager id (.../storageAccounts/<account>/blobServices/default/containers/<name>)."
  }
}

variable "role_name" {
  description = "Name of the custom role. Role names are unique in the tenant. Null uses nullplatform-event-hub-<namespace name>."
  type        = string
  default     = null
}

variable "app_identities_resource_group_id" {
  description = "Resource id of the resource group where the k8s scopes create their managed identities (the scopes' IAM.AZURE.RESOURCE_GROUP, the worker's EVENTHUB_APP_IDENTITY_RESOURCE_GROUP). Set it to offer entra_id links: the worker gets Reader there, to check each identity a link grants, and Role Based Access Control Administrator on the namespace, limited by a condition to assigning the Event Hubs data roles to service principals. Null when no link uses entra_id."
  type        = string
  default     = null

  validation {
    condition     = var.app_identities_resource_group_id == null || can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+$", var.app_identities_resource_group_id))
    error_message = "app_identities_resource_group_id must be null or a resource group id: /subscriptions/<id>/resourceGroups/<name>."
  }
}
