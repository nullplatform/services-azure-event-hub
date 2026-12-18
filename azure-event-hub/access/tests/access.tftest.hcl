mock_provider "azurerm" {}

variables {
  subscription_id = "00000000-0000-0000-0000-000000000000"
  eventhub_id     = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-example/providers/Microsoft.EventHub/namespaces/ns-example/eventhubs/events-1"
  principal_id    = "AAAAAAAA-0000-0000-0000-000000000001"
}

# lib/identity computes the same name to import the assignment (tests/link_entra_id.bats).
run "sender_on_the_event_hub" {
  command = plan
  variables {
    role = "sender"
  }
  assert {
    condition     = azurerm_role_assignment.this.name == "c765dc75-60f4-5f89-bf5f-4749310f20bc"
    error_message = "name: ${azurerm_role_assignment.this.name}"
  }
  assert {
    condition     = azurerm_role_assignment.this.scope == var.eventhub_id && endswith(azurerm_role_assignment.this.role_definition_id, "/2b629674-e913-4c01-ae53-ef4638d8f975")
    error_message = "Azure Event Hubs Data Sender on the event hub"
  }
  assert {
    condition     = azurerm_role_assignment.this.principal_type == "ServicePrincipal"
    error_message = "the worker's condition only allows service principals"
  }
}

run "receiver_has_its_own_assignment" {
  command = plan
  variables {
    role = "receiver"
  }
  assert {
    condition     = endswith(azurerm_role_assignment.this.role_definition_id, "/a638d3c7-ab3a-418d-83e6-5f17a39d4fde") && azurerm_role_assignment.this.name != "c765dc75-60f4-5f89-bf5f-4749310f20bc"
    error_message = "Azure Event Hubs Data Receiver, under another name"
  }
}

run "unknown_role_is_refused" {
  command = plan
  variables {
    role = "owner"
  }
  expect_failures = [var.role]
}
