# services-azure-event-hub

Nullplatform **dependency service** that creates an **Azure Event Hub** inside an existing Event Hubs
namespace. Each application link gets its own shared access policy on that event hub and, when it reads,
its own consumer group, and receives its connection string as a secret environment variable. Variables are
named `<SLUG>_EVENTHUB_*`, where `<SLUG>` is the service's slug in upper case.

## What it does

| Capability | Notes |
| :---- | :---- |
| Event hub | One per service, inside the configured namespace |
| Name | Given at creation, or derived as `<service slug>-<first 8 characters of the service id>`, so services sharing a namespace never collide. Fixed after creation |
| Partitions | 1 to 32 (default 2): the most consumers of one consumer group reading at once. Fixed after creation (the Standard tier cannot change them) |
| Retention | 1 to 7 days (default 1). Editable |
| Namespace | A prerequisite, set by the organization on the worker. The service never creates or deletes namespaces |
| Delete | Refused while applications are still linked; then deletes the event hub, **with its retained events, policies and consumer groups** |
| State | OpenTofu, in an Azure Storage container when configured (key `azure-event-hub/<service id>/...`), on the worker's disk otherwise. Update, delete and unlink re-import their resources when the local state was lost |

## Links

**Connect** (`unique`: one per application) chooses, when linking, how the application signs in
(**Authentication**, fixed afterwards):

- `connection_string` (default): a shared access policy for the link, handed over as a secret.
- `entra_id`: no secret. The managed identity of each scope the link covers gets data roles on the event hub,
  and the application signs in with it. See [Entra ID](#entra-id).

On the event hub (not on the namespace), the link creates:

- with `connection_string`, a shared access policy named `np-link-<link id>`, with the rights chosen when
  linking (with `entra_id`, the same rights become roles):

  | Permission | Default | Grants |
  | :---- | :---- | :---- |
  | Send | on | publishing events |
  | Listen | on | reading events |

- when the link has **Listen**, a consumer group with the same name, so every reading application keeps its
  own offsets and never competes with another one for the same events.

The application receives these variables. nullplatform names each one `<service slug>_<attribute>` in upper
case, so a service `orders-stream` delivers `ORDERS_STREAM_EVENTHUB_CONNECTION_STRING`:

| Variable | Value |
| :---- | :---- |
| `<SLUG>_EVENTHUB_AUTH_MODE` | `connection_string` or `entra_id` |
| `<SLUG>_EVENTHUB_CONNECTION_STRING` | With `connection_string`: the policy's connection string (it carries `EntityPath=<event hub>`), as a secret variable |
| `<SLUG>_EVENTHUB_NAMESPACE` | `<namespace>.servicebus.windows.net` |
| `<SLUG>_EVENTHUB_NAME` | The event hub name |
| `<SLUG>_EVENTHUB_CONSUMER_GROUP` | The application's consumer group. Empty when the link only sends |

Unlinking deletes the policy, which revokes the connection string at once, and the consumer group with its
offsets. An `entra_id` link's roles are revoked as described below.

### Entra ID

An `entra_id` link grants, **on the event hub**, Azure Event Hubs Data Sender (Send) and Data Receiver (Listen)
to the managed identities of the scopes it covers:

- a link to a scope covers that scope; a link to dimensions covers the application's scopes whose dimensions
  include the link's (all of them without dimensions).
- each scope publishes the identity it runs as in the `scope_identity` attribute of its service: the k8s scopes
  of [nullplatform/scopes](https://github.com/nullplatform/scopes) do it with `IAM.MODE azure`. A scope
  created before that publishes nothing until it is updated; update the link afterwards. The link never builds
  identity names.
- **each scope needs an identity of its own** (`IAM.IDENTITY: scope`). An identity several scopes share
  (`IAM.IDENTITY: application`) is refused and the link grants nothing.
- before granting, the worker checks that the value comes from the scope's own service, that the identity is in
  the resource group of the scopes' identities (`EVENTHUB_APP_IDENTITY_RESOURCE_GROUP`), and that in Azure it
  exists with the published principal id and carries the tags `application_id` of the link's application and
  `scope_id` of the scope that published it.
- the application signs in with its identity (with AKS workload identity, `DefaultAzureCredential` and the
  namespace and event hub of the link); there is no connection string.
- a link-update grants what the link covers now and revokes what it no longer covers. An unlink revokes both
  roles of the identities the link covers or stored, whatever authentication its attributes say. Either one
  revokes only identities verified in Azure as the own identity of a scope of its application (the
  `application_id` and `scope_id` tags, with the stored principal id); an identity that no longer exists cannot
  sign in, and its leftover assignment is not touched. The link is unique per application and each identity
  belongs to one scope, so no other link holds these roles.

**Azure limits per event hub** (Standard tier): **12 shared access policies**, so up to 12 linked
applications, and **20 consumer groups**. A **Basic** namespace has no consumer groups besides `$Default`, so
links with Listen are refused there: use Standard or higher.

## Layout

```
azure-event-hub/
  entrypoint/   entrypoint (agent calls it), service and link (route an action to its workflow)
  workflows/    one YAML per action: create, update, delete, read, link, link-update, unlink
  scripts/      one script per action; lib/context (configuration, the service's event hub), lib/link and lib/tofu
  deployment/   OpenTofu: the event hub
  permissions/  OpenTofu: the shared access policy and consumer group of a link
  specs/        service-spec.json.tpl, links/connect.json.tpl and requirements/azure (the worker's Azure role)
  publish/      publishes the service as the package np-azure-event-hub (release workflow only)
  values.yaml   static configuration, optional
Dockerfile      worker image: worker-bridge + OpenTofu + this service
mise.toml       run it on your machine as a package (`np package run`)
```

## Configuration

The worker's environment, set by the organization when installing (see below):

| Variable | Required | Purpose |
| :---- | :---- | :---- |
| `EVENTHUB_NAMESPACE` | yes | The existing Event Hubs namespace the event hubs are created in |
| `EVENTHUB_RESOURCE_GROUP` | yes, or `RESOURCE_GROUP` | Its resource group |
| `AZURE_SUBSCRIPTION_ID` | yes, or `ARM_SUBSCRIPTION_ID` | The subscription. The workload identity webhook does not set it |
| `AZURE_FEDERATED_TOKEN_FILE`, `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` | workload identity (recommended) | Set by the AKS workload identity webhook when the worker runs with a federated ServiceAccount; nothing to configure by hand. See [Azure identity](#azure-identity) |
| `ARM_CLIENT_ID`, `ARM_CLIENT_SECRET`, `ARM_TENANT_ID` | client secret, instead | A service principal (`AZURE_*` names work too). Used only when there is no federated token |
| `AZURE_TFSTATE_STORAGE_ACCOUNT`, `AZURE_TFSTATE_CONTAINER` | no, but set them beyond a trial | Where the OpenTofu state lives. Without them it stays on the worker's disk and is lost with the pod |
| `AZURE_TFSTATE_RESOURCE_GROUP` | no | Resource group of that storage account; defaults to the namespace's |
| `EVENTHUB_APP_IDENTITY_RESOURCE_GROUP` | for `entra_id` links | The resource group where the scopes create their managed identities (their `IAM.AZURE.RESOURCE_GROUP`) |

[`values.yaml`](./azure-event-hub/values.yaml) can pin the namespace and resource group; a value there wins
over the environment.

## Install in your organization

The service is published as the package `np-azure-event-hub` (specification "Azure Event Hub"), visible to
every organization. How installing a package works, how to upgrade and when to fork instead are in the
[package installation guide](https://docs.nullplatform.com/docs/packages/install).

Installing it touches two layers:

| Layer | What | Module |
| :---- | :---- | :---- |
| infrastructure (Azure credentials) | The worker's role on the namespace and the tfstate container | [`azure-event-hub/specs/requirements/azure`](./azure-event-hub/specs/requirements/azure) |
| nullplatform (nullplatform API key) | The installation of the package and the agent channel | tofu-modules' `service_package_installation` |

Pick ONE release of this repository (the latest is on its
[releases page](https://github.com/nullplatform/services-azure-event-hub/releases)) and use its version in
every `ref` and `package_version` below: the role is the one the worker of that same release needs.

```hcl
# ── infrastructure layer ─────────────────────────────────────────────
# Run with an identity that can create role definitions and role assignments on the namespace (Owner
# or User Access Administrator there) and, with workload_identity, managed identities in the
# identity's resource group (Managed Identity Contributor there).
module "event_hub_requirements" {
  source = "git::https://github.com/nullplatform/services-azure-event-hub.git//azure-event-hub/specs/requirements/azure?ref=vX.Y.Z"

  # The worker's identity for AKS Workload Identity, created here (see "Azure identity").
  # For an identity managed elsewhere, set principal_id = "<its object id>" instead.
  workload_identity = {
    resource_group_name  = "<resource group of the identity>"
    location             = "<region>"
    oidc_issuer_url      = "<the AKS cluster's oidc_issuer_url>"
    kubernetes_namespace = "<the agent's worker namespace>"
  }

  eventhub_namespace_id = "<the namespace's resource id>"
  tfstate_container_id  = "<the tfstate container's Resource Manager id>" # null without Azure state
}

# ── agent ────────────────────────────────────────────────────────────
# In tofu-modules' nullplatform/agent (v9.28.0 or later): the worker runs with its own
# ServiceAccount, federated with the managed identity; the module labels the pod for
# workload identity. The package must NOT also be in worker_orchestrated_packages.
  worker_service_accounts = [module.event_hub_requirements.worker_service_account]

  worker = {
    patches = [{
      target = { package = "np-azure-event-hub" }
      merge = {
        spec = {
          containers = [{
            name = "worker"
            env = [
              { name = "AZURE_SUBSCRIPTION_ID",         value = "<subscription id>" },
              { name = "EVENTHUB_NAMESPACE",            value = "<namespace>" },
              { name = "EVENTHUB_RESOURCE_GROUP",       value = "<its resource group>" },
              { name = "AZURE_TFSTATE_STORAGE_ACCOUNT", value = "<tfstate account>" },
              { name = "AZURE_TFSTATE_CONTAINER",       value = "<tfstate container>" },
            ]
          }]
        }
      }
    }]
  }

# ── nullplatform layer ───────────────────────────────────────────────
module "azure_event_hub" {
  source = "git::https://github.com/nullplatform/tofu-modules.git//nullplatform/service_package_installation?ref=v9.16.0"

  nrn                  = var.nrn
  package_slug         = "np-azure-event-hub"
  package_version      = "X.Y.Z" # a release of this repository, without the v
  agent_tags_selectors = { cluster = "runtime" } # must match the agent's TAGS
}
```

No secret reaches the worker: the workload identity webhook projects a token for the ServiceAccount, and
the service signs in with it (OpenTofu's `use_oidc`), for the Azure resources and for the state alike. To
use a client secret instead, keep the package in `worker_orchestrated_packages` and add
`envFrom = [{ secretRef = { name = "<secret with ARM_CLIENT_ID, ARM_CLIENT_SECRET, ARM_TENANT_ID>" } }]`
to the `worker` container of the patch.

Prerequisites: an agent whose `TAGS` match the channel's `tags_selectors`, with
`public.ecr.aws/nullplatform/*` in `worker.allowedRegistries`, and an existing Event Hubs namespace
(Standard or higher for links that listen).

### Azure identity

The worker authenticates with **AKS Workload Identity**: no client secret exists to store or rotate. With
`workload_identity` set, the [requirements module](./azure-event-hub/specs/requirements/azure) creates:

- a user-assigned managed identity (`id-np-worker-azure-event-hub` by default), which gets the roles below;
- its federated credential for `system:serviceaccount:<kubernetes_namespace>:np-worker-azure-event-hub`, the ServiceAccount the
  worker runs as;
- the output `worker_service_account`, the `worker_service_accounts` entry of the agent: the agent module
  creates that ServiceAccount, annotated with the identity's client id, and labels the worker pod with
  `azure.workload.identity/use: "true"`.

The cluster needs its OIDC issuer and workload identity on (`oidc_issuer_enabled` and
`workload_identity_enabled` of `azurerm_kubernetes_cluster`). If the namespace or the ServiceAccount name
do not match the pod's, the sign-in fails with `AADSTS70021` (no matching federated identity record): the
module and the agent take the name from the same output, so only `kubernetes_namespace` must be right.

How the service picks the identity, in `scripts/lib/context`: when `AZURE_FEDERATED_TOKEN_FILE` is set it
uses workload identity, with the webhook's `AZURE_CLIENT_ID` and `AZURE_TENANT_ID`, and ignores any client
secret in the environment; otherwise it needs `ARM_CLIENT_SECRET` (or `AZURE_CLIENT_SECRET`). The OpenTofu
state is read through Entra ID too (`use_azuread_auth`), so the identity needs no storage account keys.

### Azure permissions

The identity of the worker manages event hubs, consumer groups and policies (control plane), so the
data-plane roles (Azure Event Hubs Data Owner/Sender/Receiver) do not help. The
[requirements module](./azure-event-hub/specs/requirements/azure) grants it, **on the namespace**, a custom
role with exactly these (granting **Contributor** there by hand works too):

- `Microsoft.EventHub/namespaces/read`
- `Microsoft.EventHub/namespaces/eventhubs/*` (event hubs, their consumer groups and authorization rules,
  including `.../authorizationRules/listKeys/action` to read the link's connection string)

And `Storage Blob Data Contributor` on the tfstate container, when used. Nothing at subscription level:
the provider does not register resource providers.

For `entra_id` links, set `app_identities_resource_group_id` in the requirements module. The worker then also
gets:

- `Reader` on the resource group of the scopes' identities, to check each identity before granting it;
- `Role Based Access Control Administrator` on the namespace, under a condition: it can only create and delete
  assignments of Azure Event Hubs Data Sender and Data Receiver, and only to service principals (managed
  identities). It cannot grant any other role, nor grant to users or groups.

## Local testing

The steps only need Azure credentials, so the service runs on your machine against a test namespace:
export `ARM_*` (or `AZURE_*`), `EVENTHUB_NAMESPACE` and `EVENTHUB_RESOURCE_GROUP` in your shell and use
`np package run` (below), which forwards them to the worker. Each push to a pull request also publishes
`beta/agent-plugins/services/azure-event-hub:test-<branch>-<sha>` (see [Image tags](#image-tags)) to try the
change on an agent behind a channel no production workload selects.

## Run locally as a package

`np package run` runs this service on your machine the way production does: a
local controlplane-agent that registers with the platform, spawns the worker
image built from this repo, and hands it every action routed to it. No cluster,
no publish. The two tasks in `mise.toml` are the whole contract with the CLI:

| Command | Runs | Does |
|---|---|---|
| `np package build --image` | `mise run build:image` | Builds `azure-event-hub-worker:dev` |
| `np package run` | `mise run run` | Builds the image, then starts the local agent |

Prerequisites: **Docker** with host networking (Linux as is; on Docker Desktop
enable *host networking*), **[mise](https://mise.jdx.dev)** (`mise trust` once
here), an **`NP_API_KEY`** for the agent to register with, and `np` from the
**alpha** channel, which carries `np package run`:

```bash
curl -fsSL https://cli.nullplatform.com/install.sh | VERSION=alpha sh   # ~/.local/bin/np
np package run --help                                                   # must list --no-forward-env
```

```bash
export NP_API_KEY=...
export ARM_CLIENT_ID=... ARM_CLIENT_SECRET=... ARM_TENANT_ID=... ARM_SUBSCRIPTION_ID=... EVENTHUB_NAMESPACE=... EVENTHUB_RESOURCE_GROUP=...
np package run --log-level DEBUG                          # Ctrl+C to stop
```

The agent is tagged `package:azure-event-hub` and `local:<your user>`. It receives an
action only when the service's notification channel selects those tags, so
point a channel at `local:<your user>` to route work to your machine.

> **Tags decide who gets the work.** Never start a local agent with tags a
> production channel selects: it would receive production actions.

`np package run` forwards your shell's environment to the agent container,
minus what describes your machine (`PATH`, `HOME`, `DOCKER_*`, `KUBECONFIG`,
`AWS_PROFILE` and the other file-pointing AWS variables), and the `run` task
passes the same variables to the worker through an `NP_WORKER_RULES` entry.
Every secret in your shell crosses too, and is readable with `docker inspect`;
pass `--no-forward-env` to forward nothing.

| Variable | Default | Purpose |
|---|---|---|
| `NP_API_KEY` | required | The key the agent registers with (`--api-key` also sets it) |
| `NP_LOG_LEVEL` | `INFO` | Agent log level (`--log-level` also sets it) |
| `NP_PACKAGE_SLUG` | `azure-event-hub` | The slug in the `package:<slug>` tag, when published under another slug |
| `NP_LOCAL_USER` | `$USER` | The value of the `local:<user>` tag |
| `NP_AGENT_IMAGE` | `controlplane-agent:latest` | The agent image; needs worker rules (0.11.1+) |

The local run never changes what the platform runs. To ship the change, merge
it: the release publishes the image and registers the artifact.

## CI

| Workflow | When | What |
|---|---|---|
| branch-validation | PR | branch named `feat/…`, `fix/…`, `chore/…` |
| conventional-commit | PR | commit messages (release-please reads them) |
| shellcheck | PR | every bash script |
| trivy | PR | IaC misconfiguration and image scan, to the Security tab |
| beta | PR (opened, push, reopened) | publish-test-image-oci: pushes `beta/<image>:test-<branch>-<short sha>` and registers it as a nullplatform artifact |
| release | push to `main` | release-please → build and push `vX.Y.Z` and `latest` to ECR Public → nullplatform artifact → GitHub release |
| auto-merge-release | after release | merges the release PR |
| delete-merged-branch | PR merged | deletes the pull request branch, unless another open PR still uses it (new repositories start with "Automatically delete head branches" disabled) |
| dependabot | daily / weekly | base image and shared workflow bumps |

## Image tags

| Image | Moved by | Use it to |
|---|---|---|
| `agent-plugins/services/<name>:vX.Y.Z` | its release, once | pin an exact version |
| `agent-plugins/services/<name>:latest` | each release | follow the last released version |
| `beta/agent-plugins/services/<name>:test-<branch>-<short sha>` | each push to a pull request of this repository | deploy a change to a test scope before merging it |

Beta images live in a separate repository that the beta role can write and the production role cannot, so a beta can never overwrite a released image. Pull requests from this repository can assume the beta role (fork and bot pull requests are skipped), and the tag carries the commit SHA, so two pull requests never overwrite each other by accident. Nothing deletes beta tags: they are ephemeral by convention. Each beta is also registered as its own nullplatform oci_image artifact (the `beta/` repository, under `NP_ARTIFACT_NRN`), separate from the release artifact, so it can be deployed to a test scope from the platform.

## Publishing

After adding the **Public ECR** service to the application, set in this repository:

| Name | Kind | Value |
|---|---|---|
| `AWS_ROLE_ARN_ECR_PUSH` | secret | the publisher role ARN the Public ECR service returns |
| `NP_ARTIFACT_NRN` | variable | the NRN of the organization that owns the artifacts |

`ARTIFACT_NP_API_KEY` comes from the organization. The release checks all three before building and fails with a clear error if one is missing. Beta images assume the role in the organization secret `AWS_BETA_ROLE_ARN` (no role is written in the workflow) and push to the image's `beta/` repository in ECR Public, which the dispatcher creates together with the production one. In this template repository neither workflow runs.
