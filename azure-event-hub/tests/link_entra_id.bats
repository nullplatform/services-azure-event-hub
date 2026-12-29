#!/usr/bin/env bats
# Tests of the link scripts (link_apply, link_delete) and lib/identity: which scopes an
# entra_id link covers, which roles it grants and revokes, and that connection_string links
# keep working. np and tofu are stubbed (test_helper.bash); nothing reaches nullplatform or
# Azure.

load test_helper

P1="aaaaaaaa-0000-0000-0000-000000000001"
P2="aaaaaaaa-0000-0000-0000-000000000002"
P3="aaaaaaaa-0000-0000-0000-000000000003"
P4="aaaaaaaa-0000-0000-0000-000000000004"

setup() {
  helper_setup
  fixture service-eventhub.json '{"id":"svc-1","entity_nrn":"organization=1:account=2:namespace=3:application=99","attributes":{"eventhub_name":"events-1","namespace_sku":"Standard"}}'
  # Scopes of application 10, each with an identity of its own (IAM.IDENTITY scope): two in
  # development, one in production, one deleted, and one that publishes no identity.
  fixture scopes.json "{\"results\":[
    $(scope 101 development inst-101),
    $(scope 102 Development inst-102),
    $(scope 103 production inst-103),
    $(scope 104 development inst-104 deleted),
    $(scope 105 development inst-105)]}"
  fixture service-inst-101.json "$(scope_service np-scope-101 "$P1" 101)"
  fixture service-inst-102.json "$(scope_service np-scope-102 "$P4" 102)"
  fixture service-inst-103.json "$(scope_service np-scope-103 "$P3" 103)"
  fixture service-inst-104.json "$(scope_service np-scope-104 "$P2" 104)"
  fixture service-inst-105.json '{"attributes":{}}'
  for id in 101 102 103 104 105; do
    fixture "scope-$id.json" "$(jq -c --arg id "$id" '.results[] | select((.id | tostring) == $id)' "$FIXTURES/scopes.json")"
  done
}

@test "link to dimensions: both roles to the identities of the matching scopes, case-insensitively" {
  link_fixture '{"environment":"development"}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P1 receiver,$P1 sender,$P4 receiver,$P4 sender" ]
  [ "$(patched '.eventhub_identities | map(.principal_id) | join(",")')" = "$P1,$P4" ]
  [[ "$output" == *"scope 105 publishes no Azure managed identity"* ]]
}

@test "link to dimensions: deleted scopes are left out" {
  link_fixture '{"environment":"development"}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [[ "$(granted)" != *"$P2"* ]]
}

@test "link without dimensions covers every scope of the application" {
  link_fixture '{}'
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P1 receiver,$P1 sender,$P3 receiver,$P3 sender,$P4 receiver,$P4 sender" ]
}

@test "an identity several scopes share (IAM.IDENTITY application) is refused, and nothing is granted" {
  fixture service-inst-102.json "$(scope_service np-scope-101 "$P1" 102)"
  link_fixture '{"environment":"development"}'
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"need an identity per scope"* ]]
  [ -z "$(granted)" ]
}

@test "link to a scope: only that scope" {
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P3 receiver,$P3 sender" ]
}

@test "link to a scope of another application fails" {
  fixture scope-103.json '{"id":103,"application_id":11,"nrn":"organization=1:account=2:namespace=3:application=11:scope=103","instance_id":"inst-103"}'
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"belongs to application '11', not 10"* ]]
  [ -z "$(granted)" ]
}

@test "the roles follow the permissions: send only grants Data Sender, and no consumer group" {
  LINK_PERMISSIONS='{"send":true,"listen":false}'
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P3 sender" ]
  [ "$(patched '.eventhub_consumer_group')" = "" ]
}

@test "listen only grants Data Receiver and the link's consumer group" {
  LINK_PERMISSIONS='{"send":false,"listen":true}'
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P3 receiver" ]
  [ "$(patched '.eventhub_consumer_group')" = "np-link-link-1" ]
}

@test "entra_id: no shared access policy, no connection string, and the auth mode is exported" {
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(permissions_run)" = 'apply {"shared_access_policy":false,"listen":true,"send":true}' ]
  [ "$(patched '.eventhub_connection_string // "none"')" = "none" ]
  [ "$(patched '.eventhub_auth_mode')" = "entra_id" ]
  [ "$(patched '.eventhub_namespace')" = "ns-example.servicebus.windows.net" ]
  [ "$(patched '.eventhub_name')" = "events-1" ]
}

@test "the role assignment is imported under the name the access module derives" {
  link_fixture '{"environment":"development"}' "" '{"authentication":"entra_id","permissions":{"send":true,"listen":true}}'
  run_action update link_apply
  [ "$status" -eq 0 ]
  grep -qF "import azurerm_role_assignment.this /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-example/providers/Microsoft.EventHub/namespaces/ns-example/eventhubs/events-1/providers/Microsoft.Authorization/roleAssignments/c765dc75-60f4-5f89-bf5f-4749310f20bc" "$FIXTURES/tofu.log"
}

@test "no covered scope with an identity: nothing granted, the link does not fail" {
  link_fixture '{}' 105
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ -z "$(granted)" ]
  [[ "$output" == *"covers no scope that publishes an Azure managed identity"* ]]
}

@test "a published identity missing in Azure fails the link" {
  touch "$FIXTURES/missing-np-scope-103"
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"does not exist in Azure"* ]]
  [ -z "$(granted)" ]
}

@test "a published identity with another principal id in Azure fails the link" {
  touch "$FIXTURES/mismatch-np-scope-103"
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"does not have the published principal id"* ]]
  [ -z "$(granted)" ]
}

@test "an identity not tagged as its scope's own (no scope_id, or another application or scope) is refused" {
  touch "$FIXTURES/foreign-np-scope-103"
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"is not tagged as the identity of a single scope of application 10"* ]]
  [ -z "$(granted)" ]
}

@test "a scope_identity read from a service that is not the scope's own is refused" {
  fixture service-inst-103.json "$(scope_service np-scope-103 "$P3" 999)"
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"not to the scope"* ]]
  [ -z "$(granted)" ]
}

@test "an identity outside the resource group of the scopes' identities is refused" {
  fixture service-inst-103.json "$(scope_service np-scope-103 "$P3" 103 | jq -c '.attributes.scope_identity.resource_id |= sub("rg-identities"; "rg-other")')"
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"not in the resource group of the scopes' identities"* ]]
  [ -z "$(granted)" ]
}

@test "entra_id needs the resource group of the scopes' identities" {
  unset EVENTHUB_APP_IDENTITY_RESOURCE_GROUP
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -ne 0 ]
  [[ "$output" == *"EVENTHUB_APP_IDENTITY_RESOURCE_GROUP"* ]]
}

@test "the attributes are also the action's results, so the action's parameters do not replace them" {
  link_fixture '{}' 103
  run_action create link_apply
  [ "$status" -eq 0 ]
  [ "$(cat "$FIXTURES/action-id")" = "action-1" ]
  [ "$(action_results '.eventhub_identities | map(.principal_id) | join(",")')" = "$P3" ]
}

@test "link-update revokes the roles of what the link no longer covers" {
  link_fixture '{"environment":"production"}' "" "{\"authentication\":\"entra_id\",\"permissions\":{\"send\":true,\"listen\":true},\"eventhub_identities\":[$(stored np-scope-101 "$P1")]}"
  run_action update link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P3 receiver,$P3 sender" ]
  [ "$(revoked)" = "$P1 receiver,$P1 sender" ]
}

@test "unlink revokes both roles of what the link covers and what it stored, and its consumer group" {
  link_fixture '{}' 103 "{\"authentication\":\"entra_id\",\"permissions\":{\"send\":true,\"listen\":true},\"eventhub_identities\":[$(stored np-scope-101 "$P1")]}"
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ "$(revoked)" = "$P1 receiver,$P1 sender,$P3 receiver,$P3 sender" ]
  [[ "$(permissions_run)" == "destroy "* ]]
}

@test "unlink without the resource group setting: entra_id is not offered, nothing to revoke" {
  unset EVENTHUB_APP_IDENTITY_RESOURCE_GROUP
  link_fixture '{}' 103 "{\"authentication\":\"entra_id\",\"permissions\":{\"send\":true,\"listen\":false},\"eventhub_identities\":[$(stored np-scope-103 "$P3")]}"
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ -z "$(revoked)" ]
  [[ "$(permissions_run)" == "destroy "* ]]
}

@test "connection_string links keep their policy and grant no role" {
  link_fixture '{}' 103
  run_action create link_apply connection_string
  [ "$status" -eq 0 ]
  [ -z "$(granted)" ]
  [ "$(permissions_run)" = 'apply {"shared_access_policy":true,"listen":true,"send":true}' ]
  [[ "$(patched '.eventhub_connection_string')" == Endpoint=sb://* ]]
  [ "$(patched '.eventhub_auth_mode')" = "connection_string" ]
  [ "$(patched '.policy_name')" = "np-link-link-1" ]
}

@test "unlink revokes the roles of what the link covers whatever authentication its attributes say" {
  link_fixture '{}' 103 '{"authentication":"connection_string","permissions":{"send":true,"listen":false}}'
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ "$(revoked)" = "$P3 receiver,$P3 sender" ]
  [[ "$(permissions_run)" == "destroy "* ]]
}

@test "unlink does not revoke a stored identity of another application" {
  touch "$FIXTURES/foreign-np-other"
  link_fixture '{}' 105 "{\"authentication\":\"entra_id\",\"permissions\":{\"send\":true,\"listen\":true},\"eventhub_identities\":[$(stored np-other "$P2")]}"
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ -z "$(revoked)" ]
  [[ "$output" == *"is not an identity of application 10"* ]]
}

@test "unlink does not revoke a stored identity outside the resource group of the scopes' identities" {
  local mine
  mine=$(jq -nc --argjson id "$(stored np-other "$P2" | jq -c '.resource_id |= sub("rg-identities"; "rg-other")')" '{authentication: "entra_id", eventhub_identities: [$id]}')
  link_fixture '{}' 105 "$mine"
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ -z "$(revoked)" ]
  [[ "$output" == *"is not a managed identity of the scopes' resource group"* ]]
}

@test "unlink leaves an identity that no longer exists in Azure: its principal cannot be verified" {
  touch "$FIXTURES/missing-np-scope-103"
  link_fixture '{}' 103 '{"authentication":"entra_id","permissions":{"send":true,"listen":true}}'
  run_action delete link_delete
  [ "$status" -eq 0 ]
  [ -z "$(revoked)" ]
  [[ "$output" == *"no longer exists"* ]]
}

@test "link-update does not revoke a stored identity of another application" {
  touch "$FIXTURES/foreign-np-other"
  local mine
  mine=$(jq -nc --argjson id "$(stored np-other "$P2")" '{authentication: "entra_id", permissions: {send: true, listen: true}, eventhub_identities: [$id]}')
  link_fixture '{}' 103 "$mine"
  run_action update link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P3 receiver,$P3 sender" ]
  [ -z "$(revoked)" ]
  [[ "$output" == *"is not an identity of application 10"* ]]
}

@test "a link made before the setting is a connection_string link" {
  link_fixture '{}' 103 '{"permissions":{"send":true,"listen":true},"policy_name":"np-link-link-1"}'
  run_action update link_apply
  [ "$status" -eq 0 ]
  [ -z "$(granted)" ]
  [ "$(patched '.eventhub_auth_mode')" = "connection_string" ]
}

@test "an unknown authentication is refused" {
  link_fixture '{}' 103
  run_action create link_apply basic
  [ "$status" -ne 0 ]
  [[ "$output" == *"authentication must be connection_string or entra_id"* ]]
}

@test "link-update keeps the permissions of the create: a parameter cannot drop a role unrevoked" {
  local mine
  mine=$(jq -nc --argjson id "$(stored np-scope-103 "$P3")" '{authentication: "entra_id", permissions: {send: true, listen: true}, eventhub_identities: [$id]}')
  link_fixture '{}' 103 "$mine"
  LINK_PERMISSIONS='{"send":true,"listen":false}'
  run_action update link_apply
  [ "$status" -eq 0 ]
  [ "$(granted)" = "$P3 receiver,$P3 sender" ]
  [ -z "$(revoked)" ]
  [ "$(patched '.permissions.listen')" = "true" ]
}

@test "connection_string: the results keep the authentication and no identity, and never carry the connection string" {
  link_fixture '{}' 103
  run_action create link_apply connection_string
  [ "$status" -eq 0 ]
  [ "$(action_results '.authentication')" = "connection_string" ]
  [ "$(action_results '.eventhub_identities | length')" = "0" ]
  [ "$(action_results '.eventhub_connection_string // "none"')" = "none" ]
  [[ "$(patched '.eventhub_connection_string')" == Endpoint=sb://* ]]
}
