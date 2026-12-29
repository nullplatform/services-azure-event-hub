output "eventhub_id" {
  description = "Azure resource id of the event hub"
  value       = azurerm_eventhub.this.id
}

output "namespace_sku" {
  description = "SKU of the namespace (Basic has a single consumer group, $Default)"
  value       = data.azurerm_eventhub_namespace.this.sku
}

output "partition_ids" {
  description = "Partition ids of the event hub"
  value       = azurerm_eventhub.this.partition_ids
}
