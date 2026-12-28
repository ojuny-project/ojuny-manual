# Fleet hardware

> Status: draft scope. Nothing is built in the fleet repositories.

## What this covers

The planned hardware role of the fleet projects: `ojuny-fleet-controller`,
`ojuny-fleet-manager` and `ojuny-cluster`. The controller and manager DRAFTs
both state that nothing is built and describe intended scope only. The cluster
repository has only a README that calls it "cluster server setup for ojuny".

## Planned scope

- The fleet controller DRAFT is the template flake for a headless management
  server. It plans an integrated `ojuny-endpoint` template whose endpoint
  configuration includes the NixOS system, hardware data and device-bound
  policies. It also plans pre-addressed live install ISOs and deployments over
  a VPN.
- The fleet manager DRAFT describes a web interface whose Endpoints and
  Servers pages would edit the NixOS declaration, hardware data and
  device-bound policies for each machine, with deploy and live statistics
  actions.
- Fleet is described as managing its own `ojuny-endpoint` template, not Ojuny
  Pro, Console or Home Server installs.
- No repository contains a flake, hardware module, hardware generator, facter
  consumer, profile table, kernel selector or test at this commit.

## Limits

There is no implemented hardware layer to use. Endpoint hardware data, install
media, deployment and the `ojuny-endpoint` template are all planned scope. The
fleet manager and controller DRAFTs leave open questions about the VPN,
secrets backend, single or per-endpoint flake layout and backup transport.

## Sources

- [Fleet controller README](https://github.com/ojuny-project/ojuny-fleet-controller)
- [Fleet controller DRAFT](https://github.com/ojuny-project/ojuny-fleet-controller/blob/main/DRAFT.md)
- [Fleet manager README](https://github.com/ojuny-project/ojuny-fleet-manager)
- [Fleet manager DRAFT](https://github.com/ojuny-project/ojuny-fleet-manager/blob/main/DRAFT.md)
- [Cluster README](https://github.com/ojuny-project/ojuny-cluster)
