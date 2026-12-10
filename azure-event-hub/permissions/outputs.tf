output "connection_string" {
  description = "Primary connection string of the link's policy (carries EntityPath=<event hub>)"
  value       = azurerm_eventhub_authorization_rule.this.primary_connection_string
  sensitive   = true
}

output "consumer_group" {
  description = "The link's consumer group; empty when the link only sends"
  value       = try(azurerm_eventhub_consumer_group.this[0].name, "")
}
