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
        "authentication": {
          "type": "string",
          "title": "Authentication",
          "description": "How the application signs in. connection_string: a shared access policy for this link, handed over as a secret connection string. entra_id: no secret; the managed identity of each scope the link covers gets Azure Event Hubs Data Sender (Send) and Data Receiver (Listen) on the event hub, and the application signs in with it (needs scopes with IAM.MODE azure and IAM.IDENTITY scope)",
          "enum": ["connection_string", "entra_id"],
          "default": "connection_string",
          "editableOn": ["create"],
          "visibleOn": ["create", "read"],
          "order": 0
        },
        "permissions": {
          "type": "object",
          "title": "Permissions",
          "description": "What the application can do on the event hub: the rights of its shared access policy, or the data roles of its identities with entra_id. Listen also creates a consumer group for the application",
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
          "description": "Connection string of this link's shared access policy (includes EntityPath), exported as the secret <SERVICE_SLUG>_EVENTHUB_CONNECTION_STRING. Only with connection_string",
          "export": {
            "type": "environment_variable",
            "secret": true
          },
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
          "description": "Name of the policy this link created on the event hub. Only with connection_string",
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 6
        },
        "eventhub_auth_mode": {
          "type": "string",
          "title": "Authentication mode",
          "description": "connection_string or entra_id, exported as <SERVICE_SLUG>_EVENTHUB_AUTH_MODE",
          "export": true,
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 7
        },
        "eventhub_identities": {
          "type": "array",
          "title": "Granted identities",
          "description": "Managed identities this entra_id link granted data roles to ({name, principal_id, resource_id}); not exported",
          "items": {
            "type": "object"
          },
          "visibleOn": ["read"],
          "editableOn": [],
          "order": 8
        }
      }
    },
    "values": {}
  }
}
