################################################################################
# azure-event-hub service — Azure permissions of the worker
#
# The worker manages event hubs, their consumer groups and their shared access
# policies (control plane), so the data-plane roles (Azure Event Hubs Data
# Owner/Sender/Receiver) do not help. This module creates a custom role with
# exactly those rights, scoped to the one namespace, and assigns it to the
# worker's identity there (created by identity.tf for workload identity, or
# given as principal_id); plus, when the OpenTofu state lives in Azure,
# Storage Blob Data Contributor on its container. Nothing at subscription
# level: the service does not register resource providers.
#
# The caller configures the azurerm provider with an identity that can create
# role definitions and assignments on the namespace (Owner or User Access
# Administrator there).
################################################################################

locals {
  namespace_name = element(split("/", var.eventhub_namespace_id), length(split("/", var.eventhub_namespace_id)) - 1)
  role_name      = coalesce(var.role_name, "nullplatform-event-hub-${local.namespace_name}")
}

resource "azurerm_role_definition" "event_hub" {
  name        = local.role_name
  scope       = var.eventhub_namespace_id
  description = "nullplatform azure-event-hub service: manage event hubs, their consumer groups and shared access policies in namespace ${local.namespace_name}."

  permissions {
    actions = [
      "Microsoft.EventHub/namespaces/read",
      # Event hubs, their consumer groups and authorization rules, including
      # authorizationRules/listKeys/action to read a link's connection string.
      "Microsoft.EventHub/namespaces/eventhubs/*",
    ]
    not_actions = []
  }

  assignable_scopes = [var.eventhub_namespace_id]
}

resource "azurerm_role_assignment" "event_hub" {
  scope              = var.eventhub_namespace_id
  role_definition_id = azurerm_role_definition.event_hub.role_definition_resource_id
  principal_id       = local.principal_id
  principal_type     = var.principal_type

  depends_on = [terraform_data.identity_choice]
}

resource "azurerm_role_assignment" "tfstate" {
  count = var.tfstate_container_id == null ? 0 : 1

  scope                = var.tfstate_container_id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = local.principal_id
  principal_type       = var.principal_type

  depends_on = [terraform_data.identity_choice]
}

# entra_id links (with app_identities_resource_group_id set).
#
# The worker reads each managed identity a scope published (that it exists, with the
# published principal id and tags) before granting it anything.
resource "azurerm_role_assignment" "app_identities" {
  count = var.app_identities_resource_group_id == null ? 0 : 1

  scope                = var.app_identities_resource_group_id
  role_definition_name = "Reader"
  principal_id         = local.principal_id
  principal_type       = var.principal_type

  depends_on = [terraform_data.identity_choice]
}

# ...and grants those identities the Event Hubs data roles on the event hubs of the
# namespace. Role Based Access Control Administrator, under a condition: the worker can
# only create and delete assignments of Azure Event Hubs Data Sender and Data Receiver,
# to service principals (managed identities), so it can never hand out another role,
# nor grant a role to a user or a group.
locals {
  eventhub_data_role_ids = join(", ", [
    "2b629674-e913-4c01-ae53-ef4638d8f975", # Azure Event Hubs Data Sender
    "a638d3c7-ab3a-418d-83e6-5f17a39d4fde", # Azure Event Hubs Data Receiver
  ])
}

resource "azurerm_role_assignment" "data_roles" {
  count = var.app_identities_resource_group_id == null ? 0 : 1

  scope                = var.eventhub_namespace_id
  role_definition_name = "Role Based Access Control Administrator"
  principal_id         = local.principal_id
  principal_type       = var.principal_type
  description          = "nullplatform azure-event-hub: Event Hubs data roles for the identities of linked scopes"
  condition_version    = "2.0"
  condition            = <<-EOT
    (
     (
      !(ActionMatches{'Microsoft.Authorization/roleAssignments/write'})
     )
     OR
     (
      @Request[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${local.eventhub_data_role_ids}}
      AND
      @Request[Microsoft.Authorization/roleAssignments:PrincipalType] ForAnyOfAnyValues:StringEqualsIgnoreCase {'ServicePrincipal'}
     )
    )
    AND
    (
     (
      !(ActionMatches{'Microsoft.Authorization/roleAssignments/delete'})
     )
     OR
     (
      @Resource[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${local.eventhub_data_role_ids}}
      AND
      @Resource[Microsoft.Authorization/roleAssignments:PrincipalType] ForAnyOfAnyValues:StringEqualsIgnoreCase {'ServicePrincipal'}
     )
    )
  EOT

  depends_on = [terraform_data.identity_choice]
}
