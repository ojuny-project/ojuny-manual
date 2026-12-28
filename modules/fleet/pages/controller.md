# Fleet controller

> Status: draft scope. Nothing is built.

## What this covers

`ojuny-fleet-controller` (OFC), the planned central management server for an
Ojuny fleet. The repository currently contains only `DRAFT.md`, `README.md`, a
license and a Git ignore file. All sections below describe planned scope from
the draft, not implemented behavior.

## Planned repository contents

The draft outlines:

```text
ojuny-fleet-controller/
  flake.nix                  server host and service modules
  flake.lock
  modules/
    fleet/                   controller service and data paths
    ofm/                     web interface service
    vpn/                     endpoint connectivity
    cache/                   Hydra and nix-serve-ng
    storage/                 NFS and backup targets
    dns/                     internal DNS and reverse proxy
    deploy/                  deploy-rs and nixos-anywhere orchestration
    endpoint/                integrated ojuny-endpoint template
    auth/                    Nix-declared accounts and roles
    audit/                   action and access logs
    images/                  install media generation
  docs/                      architecture, network, security, operations
  tests/                     VM and service checks
```

None of these modules, docs or tests exist in the repository yet.

## Planned host and services

- A controller service owning the managed configuration tree, policy
  evaluation and deployment queue.
- The integrated `ojuny-endpoint` template enrolled machines run, as part of
  this repository's managed configuration rather than an external product.
- `ojuny-fleet-manager` served behind the internal reverse proxy.
- A VPN so endpoints remain reachable without inbound ports where the network
  allows it.
- Hydra and `nix-serve-ng` as the fleet binary cache, served over the VPN.
- NFS shares with device-level and user-level access.
- Centralized incremental backup of endpoint home directories excluding hidden
  state directories, with retention and scope policies.
- Internal DNS and an HTTP(S) proxy for stable service names.
- An optional Git host for the managed flake and endpoint repositories.
- A deployment engine using deploy-rs to build and push, and `nixos-anywhere`
  to provision new machines.
- An install-media builder producing pre-addressed live ISOs, one per
  concurrent deployment target, without reflashing the USB device for each
  machine.

## Planned managed configuration

- One multi-system flake, or one flake per endpoint, stored in Git and edited
  by OFM.
- A stable data model for users, groups, endpoints, servers, applications,
  policies and templates.
- Policies as Nix modules bound at user, group, device or application level,
  with explicit and testable precedence.
- Endpoint configuration including the NixOS system, hardware data and
  device-bound policies.
- Server configuration using the same model with a server-oriented default
  structure, including container support.
- Reproducible deployments from a commit, with the controller recording what
  was built and what was pushed.

## Planned network model

- Endpoints connect out to the controller over the VPN.
- The controller deploys over the VPN address, so an endpoint does not need a
  public address.
- The design prefers a closed-port setup with no port forwarding. If the VPN
  technology requires a forwarded port, the requirement is documented per
  deployment.
- Internal DNS resolves controller services for enrolled endpoints.
- The reverse proxy terminates TLS with a controller-generated CA that enrolled
  endpoints trust.
- Firewall defaults deny inbound traffic except documented service ports.

## Planned authentication and audit

- Accounts, groups and roles are declared in Nix and deployed with the
  controller configuration. There is no SSO, LDAP or Kerberos dependency.
- Roles cover administrator, operator, auditor and read-only users.
- Every write, build, deployment and login is audited.
- Secrets for VPN, cache signing and deployment are stored outside the Nix
  store and never written to the managed repository.
- Recovery access is documented and tested.

## Planned documentation and tests

Documentation is planned for the network diagram and required ports,
enrollment (joining, trusting the CA, receiving the first configuration),
deployment (build, push, rollback, failed-deploy handling), backup and restore
including full controller restore, certificate/VPN/cache-key rotation, capacity
and sizing for a small fleet, and the security model and trust boundary
between controller and endpoints.

Planned tests:

- The server flake evaluates and builds.
- Each service starts in a VM and answers on its expected address.
- An endpoint enrolls, pulls a configuration and receives a deployment.
- A failed deployment leaves the endpoint on its previous generation.
- The cache serves a path Hydra built.
- Backup and restore round-trip a home directory.
- A controller restart preserves the deployment queue and audit log.
- The generated install ISO targets the correct controller address.

## Limits and non-goals

- Not a drop-in Entra ID or Intune replacement.
- No cloud service; the controller is self-hosted.
- No Windows endpoint management.
- No guarantee that every network permits a port-free VPN.
- No multi-controller high availability in the first scope.
- No automatic policy authoring by AI and no automatic remediation.
- No telemetry sent outside the fleet.
- No built-in support team or certification program.
- Fleet does not manage Ojuny Pro, Console or Home Server installations; it
  deploys its own `ojuny-endpoint` template.
- The repository is not implemented: there is no flake, module, script, test
  or install route to evaluate.

## Open questions

- VPN technology: WireGuard with NAT traversal, Tailscale-style coordination
  or another overlay.
- How controller accounts and roles are declared, reviewed and rotated in Nix.
- Secrets backend: sops, age, Vault or a controller-owned store.
- Single multi-system flake versus one repository per endpoint.
- Backup transport and snapshot mechanism.
- Whether the Git host is mandatory or optional.
- How a controller upgrade is rolled out without losing enrolled endpoints.

## Sources

- `ojuny-fleet-controller/DRAFT.md`.
- `ojuny-fleet-controller/README.md`.
