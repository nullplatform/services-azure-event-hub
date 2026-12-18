variable "subscription_id" {
  description = "Azure subscription of the Event Hubs namespace"
  type        = string
}

variable "eventhub_id" {
  description = "Resource id of the service's event hub"
  type        = string

  validation {
    condition     = can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\\.EventHub/namespaces/[^/]+/eventhubs/[^/]+$", var.eventhub_id))
    error_message = "eventhub_id must be an event hub resource id (.../providers/Microsoft.EventHub/namespaces/<namespace>/eventhubs/<name>)."
  }
}

variable "principal_id" {
  description = "Object id of the managed identity, as its scope published it"
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.principal_id))
    error_message = "principal_id must be an object id (a UUID)."
  }
}

variable "role" {
  description = "sender (Send) or receiver (Listen)"
  type        = string

  validation {
    condition     = contains(["sender", "receiver"], var.role)
    error_message = "role must be sender or receiver."
  }
}
