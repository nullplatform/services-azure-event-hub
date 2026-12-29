# One shared access policy per connection_string link, on the event hub (not on the
# namespace), so a link only reaches the event hub of its service and can be revoked
# alone; an entra_id link has none (its identities get data roles: the access module).
# A link that listens also gets its own consumer group, so its offsets never collide
# with another application's.
resource "azurerm_eventhub_authorization_rule" "this" {
  count = var.shared_access_policy ? 1 : 0

  name                = var.policy_name
  namespace_name      = var.namespace_name
  eventhub_name       = var.eventhub_name
  resource_group_name = var.resource_group_name
  send                = var.send
  listen              = var.listen
  manage              = false
}

resource "azurerm_eventhub_consumer_group" "this" {
  count = var.listen ? 1 : 0

  name                = var.consumer_group_name
  namespace_name      = var.namespace_name
  eventhub_name       = var.eventhub_name
  resource_group_name = var.resource_group_name
  user_metadata       = "nullplatform link ${var.policy_name}"
}
