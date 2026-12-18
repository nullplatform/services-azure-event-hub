variable "subscription_id" {
  description = "Azure subscription of the Event Hubs namespace"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group of the Event Hubs namespace"
  type        = string
}

variable "namespace_name" {
  description = "Existing Event Hubs namespace the event hub lives in"
  type        = string
}

variable "eventhub_name" {
  description = "Name of the event hub"
  type        = string
}

variable "policy_name" {
  description = "Name of the shared access policy: one per link, derived from the link id"
  type        = string
}

variable "consumer_group_name" {
  description = "Name of the link's consumer group, created only when the link can listen"
  type        = string
}

variable "shared_access_policy" {
  description = "Create the link's shared access policy (connection_string links). False for an entra_id link, whose identities get data roles instead"
  type        = bool
  default     = true
}

variable "send" {
  description = "Grant Send"
  type        = bool
  default     = true
}

variable "listen" {
  description = "Grant Listen, and create the link's consumer group"
  type        = bool
  default     = true

  validation {
    condition     = var.listen || var.send
    error_message = "a link needs at least send or listen."
  }
}
