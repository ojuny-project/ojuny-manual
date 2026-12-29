# Fleet hardware

> Status: draft scope. Nothing is built in the fleet repositories.

## Planned host requirements

`ojuny-fleet-controller` plans a headless NixOS management host with an
integrated `ojuny-endpoint` template that includes the NixOS system, hardware
data and device-bound policies. No repository contains a hardware module,
generator, facter consumer, profile table, kernel selector or test. Product
scope, shared status, limits and open questions are on the `Fleet overview` and
`Fleet controller` pages in the `fleet` module.

## Limits

No controller or endpoint hardware configuration exists, and endpoint hardware
data is planned scope only. The cluster repository has no hardware
implementation; see the `Cluster` page in the `cluster` module.

## Sources

- [Fleet controller README](https://github.com/ojuny-project/ojuny-fleet-controller)
- [Fleet controller DRAFT](https://github.com/ojuny-project/ojuny-fleet-controller/blob/main/DRAFT.md)
- [Fleet manager README](https://github.com/ojuny-project/ojuny-fleet-manager)
- [Fleet manager DRAFT](https://github.com/ojuny-project/ojuny-fleet-manager/blob/main/DRAFT.md)
- [Cluster README](https://github.com/ojuny-project/ojuny-cluster)
