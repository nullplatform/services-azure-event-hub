{
  "name": "Connect",
  "slug": "connect",
  "unique": true,
  "assignable_to": "any",
  "use_default_actions": true,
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
        "permissions": {
          "type": "object",
          "title": "Permissions",
          "description": "Rights of this application's shared access policy on the event hub. Listen also creates a consumer group for the application",
          "properties": {
            "send": {
              "type": "boolean",
              "title": "Send",
              "description": "Publish events",
              "default": true
            },
            "listen": {
              "type": "boolean",
              "title": "Listen",
              "description": "Read events, through the application's own consumer group",
              "default": true
            }
          },
          "editableOn": ["create"],
          "visibleOn": ["create", "read"],
          "order": 1
        },
        "eventhub_connection_string": {
          "type": "string",
          "title": "Connection string",
          "description": "Connection string of this link's shared access policy (includes EntityPath), exported as the secret <SERVICE_SLUG>_EVENTHUB_CONNECTION_STRING",
          "export": {"type": "environment_variable", "secret": true},
          "secret": true,
          "visibleOn": [],
          "editableOn": [],
          "order": 2
        },
        "eventhub_namespace": {
          "type": "string",
          "title": "Namespace",
          "description": "Fully qualified namespace (<namespace>.servicebus.windows.net), exported as <SERVICE_SLUG>_EVENTHUB_NAMESPACE",
          "export": true,
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 3
        },
        "eventhub_name": {
          "type": "string",
          "title": "Event hub",
          "description": "Name of the event hub, exported as <SERVICE_SLUG>_EVENTHUB_NAME",
          "export": true,
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 4
        },
        "eventhub_consumer_group": {
          "type": "string",
          "title": "Consumer group",
          "description": "This application's consumer group, exported as <SERVICE_SLUG>_EVENTHUB_CONSUMER_GROUP. Empty when the link only sends",
          "export": true,
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 5
        },
        "policy_name": {
          "type": "string",
          "title": "Shared access policy",
          "description": "Name of the policy this link created on the event hub",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 6
        }
      }
    },
    "values": {}
  }
}
