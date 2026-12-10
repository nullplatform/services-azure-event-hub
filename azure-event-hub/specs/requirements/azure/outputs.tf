output "role_definition_id" {
  description = "Resource id of the custom role on the namespace."
  value       = azurerm_role_definition.event_hub.role_definition_resource_id
}

output "role_name" {
  description = "Name of the custom role."
  value       = azurerm_role_definition.event_hub.name
}

output "role_assignment_ids" {
  description = "Ids of the role assignments made to the worker's identity: the namespace one, and the tfstate container one when tfstate_container_id is set."
  value = compact([
    azurerm_role_assignment.event_hub.id,
    try(azurerm_role_assignment.tfstate[0].id, ""),
  ])
}
