output "connection_string" {
  description = "Primary connection string of the link's policy (carries EntityPath=<event hub>); empty for an entra_id link"
  value       = try(azurerm_eventhub_authorization_rule.this[0].primary_connection_string, "")
  sensitive   = true
}

output "consumer_group" {
  description = "The link's consumer group; empty when the link only sends"
  value       = try(azurerm_eventhub_consumer_group.this[0].name, "")
}
