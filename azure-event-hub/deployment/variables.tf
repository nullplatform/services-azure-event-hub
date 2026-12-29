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

variable "partition_count" {
  description = "Partitions of the event hub. Fixed at creation in the Standard tier"
  type        = number
  default     = 2

  validation {
    condition     = var.partition_count >= 1 && var.partition_count <= 32
    error_message = "partition_count must be between 1 and 32."
  }
}

variable "message_retention" {
  description = "Days an event is retained (Standard tier: 1 to 7)"
  type        = number
  default     = 1

  validation {
    condition     = var.message_retention >= 1 && var.message_retention <= 7
    error_message = "message_retention must be between 1 and 7 days."
  }
}
