# The namespace is a prerequisite: this module only reads it. Each service instance owns
# one event hub inside it.
data "azurerm_eventhub_namespace" "this" {
  name                = var.namespace_name
  resource_group_name = var.resource_group_name
}

resource "azurerm_eventhub" "this" {
  name              = var.eventhub_name
  namespace_id      = data.azurerm_eventhub_namespace.this.id
  partition_count   = var.partition_count
  message_retention = var.message_retention
}
