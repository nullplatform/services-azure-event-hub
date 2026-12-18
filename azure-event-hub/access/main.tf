# Entra ID access of one scope identity to the service's event hub: one Azure role
# assignment of a data role (Azure Event Hubs Data Sender for Send, Data Receiver for
# Listen) on the event hub, never on the namespace. An identity holds a role once, so
# this state is per identity and role, not per link: links that cover the same identity
# share it. The principal id is the one a scope published, checked in Azure by the
# identity module before it is granted.
#
# The assignment's name is derived from the event hub, the principal and the role, so an
# action that lost its state finds the assignment again (lib/identity computes the same
# name to import it).

locals {
  role_definition_ids = {
    sender   = "2b629674-e913-4c01-ae53-ef4638d8f975" # Azure Event Hubs Data Sender
    receiver = "a638d3c7-ab3a-418d-83e6-5f17a39d4fde" # Azure Event Hubs Data Receiver
  }
  role_definition_id = local.role_definition_ids[var.role]
  assignment_name    = uuidv5("url", "${lower(var.eventhub_id)}|${lower(var.principal_id)}|${local.role_definition_id}")
}

resource "azurerm_role_assignment" "this" {
  name               = local.assignment_name
  scope              = var.eventhub_id
  role_definition_id = "/subscriptions/${var.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/${local.role_definition_id}"
  principal_id       = var.principal_id
  # Lets Azure assign an identity created moments before, and is what the worker's
  # role assignment condition allows.
  principal_type = "ServicePrincipal"
  description    = "nullplatform azure-event-hub entra_id link"
}
