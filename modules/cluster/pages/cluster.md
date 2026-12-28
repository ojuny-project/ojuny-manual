# Cluster

> Status: draft scope. Nothing is implemented.

## What this covers

The `ojuny-cluster` repository. Its README is the only product file beyond
the license and Git ignore file.

## Current state

The repository README says only:

```text
ojuny-cluster
cluster server setup for ojuny
```

The repository has one initial commit and contains no flake, modules, scripts,
tests or design document. No cluster topology, node enrollment, storage,
networking, high availability, deployment or recovery behavior is specified in
the repository.

## Limits

- No cluster server setup exists to install or configure.
- No supported NixOS module, flake output or command surface is defined.
- No relationship to `ojuny-modular-server`, `ojuny-home-server-template` or
  the Fleet repositories is specified in the repository.
- Treat the repository as a name reservation and scope stub.

## Sources

- `ojuny-cluster/README.md`.
- Initial commit of `ojuny-cluster`.
