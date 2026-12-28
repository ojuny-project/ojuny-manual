# Fleet overview

> Status: draft scope. Nothing is built in either repository.

## What this covers

The planned Ojuny Fleet system: `ojuny-fleet-controller` (OFC), the central
management host, and `ojuny-fleet-manager` (OFM), its web interface. Both
repositories currently contain only a `DRAFT.md`, a README, a license and a
Git ignore file. This page summarizes the scope, relationship, shared limits
and open questions from those drafts.

## Repositories and roles

| Repository | Planned role | Current state |
| --- | --- | --- |
| `ojuny-fleet-controller` | Headless NixOS management host, services, network, deployment engine and integrated `ojuny-endpoint` template | Draft only |
| `ojuny-fleet-manager` | Browser interface for users, groups, endpoints, servers, applications, policies, templates, deployments and logs | Draft only |

OFC owns the host, services, network and deployment engine. OFM is the web GUI
and calls the controller. The model is Entra ID and Intune style: users, groups,
endpoints, policies, applications and deployment from one control plane. It is
an Ojuny-native implementation, not a compatibility layer for Microsoft
products. Central account control is declarative through Nix, not SSO, LDAP or
Kerberos.

Fleet does not manage Ojuny Pro, Console or Home Server installations. It
deploys its own integrated `ojuny-endpoint` template to enrolled machines.

## Planned capabilities

- A controller service that owns the managed configuration tree, policy
  evaluation and deployment queue.
- The integrated `ojuny-endpoint` template for enrolled machines.
- OFM served behind an internal reverse proxy.
- A VPN so endpoints connect out and stay reachable without inbound ports where
  the network allows it.
- Hydra and `nix-serve-ng` as a fleet binary cache served over the VPN.
- NFS shares with device-level and user-level access.
- Centralized incremental backups of endpoint home directories excluding hidden
  state directories, with retention and scope policies.
- Internal DNS and an HTTP(S) proxy for stable service names.
- An optional Git host for the managed flake and endpoint repositories.
- Deployment with deploy-rs for existing targets and `nixos-anywhere` for new
  machines.
- An install-media builder for pre-addressed live ISOs, one per concurrent
  deployment target, without reflashing a USB device for each machine.

Managed configuration is a multi-system flake or one flake per endpoint stored
in Git and edited by OFM. The stable data model covers users, groups, endpoints,
servers, applications, policies and templates. Policies are Nix modules bound
at user, group, device or application level with explicit, testable precedence.
Deployments are reproducible from a commit and the controller records what was
built and pushed.

## Shared limits and non-goals

- Not a drop-in Entra ID or Intune replacement.
- No cloud service; the controller is self-hosted.
- No Windows endpoint management.
- No guarantee that every network permits a port-free VPN.
- No multi-controller high availability in the first scope.
- No automatic policy authoring by AI and no automatic remediation.
- No telemetry sent outside the fleet.
- No built-in support team or certification program.
- OFM is not a general-purpose MDM, has no database as the source of truth, and
  does not edit outside the managed configuration root.
- OFM does not manage multiple tenants; one controller manages one fleet.
- OFM has no SSO, LDAP or Kerberos integration and no automatic merge of
  conflicting changes.

## Open questions

The controller draft lists these open items:

- VPN technology: WireGuard with NAT traversal, Tailscale-style coordination
  or another overlay.
- How controller accounts and roles are declared, reviewed and rotated in Nix.
- Secrets backend: sops, age, Vault or a controller-owned store.
- Single multi-system flake versus one repository per endpoint.
- Backup transport and snapshot mechanism.
- Whether the Git host is mandatory or optional.
- How a controller upgrade is rolled out without losing enrolled endpoints.

The manager draft adds:

- How OFM's fleet pages extend the shared `nix-web-gui` frontend without
  forking it.
- Frontend stack and whether server-side rendering is required.
- How conflicts between two administrators are resolved.
- Whether policies are evaluated on the controller or on the endpoint.
- How live statistics are collected: push agent, SSH or controller poll.
- Whether remote SSH opens a browser terminal or hands off to a local client.

See [Fleet controller](controller.md) and [Fleet manager](manager.md) for the
per-repository plans.

## Sources

- `ojuny-fleet-controller/DRAFT.md`.
- `ojuny-fleet-manager/DRAFT.md`.
- `ojuny-fleet-controller/README.md`.
- `ojuny-fleet-manager/README.md`.
