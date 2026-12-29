# Fleet overview

> Status: draft scope. Nothing is built in either repository.

## What this covers

The planned Ojuny Fleet system: `ojuny-fleet-controller` (OFC), the central
management host, and `ojuny-fleet-manager` (OFM), its web interface. Both
repositories currently contain only a `DRAFT.md`, a README, a license and a
Git ignore file. This page covers their relationship, roles and shared status;
controller scope belongs to [Fleet controller](controller.md) and manager scope
belongs to [Fleet manager](manager.md).

## Repositories and roles

| Repository | Planned role | Current state |
| --- | --- | --- |
| `ojuny-fleet-controller` | Headless NixOS management host, services, network, deployment engine and integrated `ojuny-endpoint` template | Draft only |
| `ojuny-fleet-manager` | Browser interface for users, groups, endpoints, servers, applications, policies, templates, deployments and logs | Draft only |

OFC owns the host, services, network and deployment engine. OFM is the web GUI
and calls the controller. The model is Entra ID and Intune style: users, groups,
endpoints, policies, applications and deployment from one control plane. It is
an Ojuny-native implementation, not a compatibility layer for Microsoft
products. Central account control is declarative through Nix rather than an
external identity provider.

Fleet does not manage Ojuny Pro, Console or Home Server installations. It
deploys its own integrated `ojuny-endpoint` template to enrolled machines.

## Shared status and limits

- Neither repository has a flake, module, script, service, test or install
  route to evaluate.
- No cloud service; the controller is self-hosted.
- Not a drop-in Entra ID or Intune replacement.
- No Windows endpoint management.
- No guarantee that every network permits a port-free VPN.
- No multi-controller high availability in the first scope.
- No public multi-tenant service; one controller manages one fleet.
- No automatic policy authoring by AI and no automatic remediation.
- No telemetry sent outside the fleet.
- No built-in support team or certification program.

Controller scope, planned capabilities, open questions and controller limits
are on [Fleet controller](controller.md). Manager pages, editing model,
deployment actions, open questions and manager limits are on
[Fleet manager](manager.md).

## Sources

- `ojuny-fleet-controller/DRAFT.md`.
- `ojuny-fleet-manager/DRAFT.md`.
- `ojuny-fleet-controller/README.md`.
- `ojuny-fleet-manager/README.md`.
