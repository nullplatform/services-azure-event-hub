{
  "name": "Azure Event Hub",
  "slug": "azure-event-hub",
  "type": "dependency",
  "unique": false,
  "assignable_to": "any",
  "use_default_actions": true,
  "available_actions": [],
  "available_links": ["connect"],
  "selectors": {
    "category": "Messaging",
    "imported": false,
    "provider": "Azure",
    "sub_category": "Event Streaming"
  },
  "attributes": {
    "schema": {
      "type": "object",
      "$schema": "http://json-schema.org/draft-07/schema#",
      "required": [],
      "properties": {
        "eventhub_name": {
          "type": "string",
          "title": "Name",
          "description": "Name of the event hub. Leave empty to derive it from the service name. Letters, digits, '.', '-' and '_', starting and ending with a letter or digit",
          "pattern": "^$|^[A-Za-z0-9]([A-Za-z0-9._-]{0,254}[A-Za-z0-9])?$",
          "maxLength": 256,
          "editableOn": ["create"],
          "visibleOn": ["create", "read"],
          "order": 1
        },
        "partition_count": {
          "type": "integer",
          "title": "Partitions",
          "description": "Parallel streams of the event hub: the most consumers of one consumer group reading at once. Fixed after creation",
          "minimum": 1,
          "maximum": 32,
          "default": 2,
          "editableOn": ["create"],
          "visibleOn": ["create", "read"],
          "order": 2
        },
        "message_retention": {
          "type": "integer",
          "title": "Retention (days)",
          "description": "Days an event stays available to read, 1 to 7",
          "minimum": 1,
          "maximum": 7,
          "default": 1,
          "editableOn": ["create", "update"],
          "visibleOn": ["create", "update", "read"],
          "order": 3
        },
        "namespace_name": {
          "type": "string",
          "title": "Event Hubs namespace",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 4
        },
        "namespace_fqdn": {
          "type": "string",
          "title": "Namespace host",
          "description": "<namespace>.servicebus.windows.net",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 5
        },
        "namespace_sku": {
          "type": "string",
          "title": "Namespace tier",
          "description": "Basic has no consumer groups besides $Default, so links that listen need Standard or higher",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 6
        }
      }
    },
    "values": {
      "partition_count": 2,
      "message_retention": 1
    }
  }
}
