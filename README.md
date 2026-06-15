# FIDO Device Onboarding: End-to-end Demonstration

[FIDO Device Onboarding (FDO)](https://fidoalliance.org/specs/FDO/FIDO-Device-Onboard-PS-v1.1-20220419/FIDO-Device-Onboard-PS-v1.1-20220419.html) is a protocol specification that allows to manufacturer and provision devices the same way in the factory and to have zero-touch deployment, while still enabling deployment-specific device configuration.
There are multiple official reference implementations: Server-side in Java ([pri-fidoiot](https://github.com/fido-device-onboard/pri-fidoiot)), client-side in C ([client-sdk-fidoiot](https://github.com/fido-device-onboard/client-sdk-fidoiot)), and the full stack in Go ([go-fdo-server](https://github.com/fido-device-onboard/go-fdo-server), [go-fdo-client](https://github.com/fido-device-onboard/go-fdo-client)).

This repository contains Nix code to test and evaluate the Go FDO components.
The [quick-start guide](https://github.com/fido-device-onboard/go-fdo-server/blob/main/docs/user-guide/quick-start.md) was the base for the development of this repository.

## In this repository

### Nix derivations for go-fdo-server and go-fdo-client

[./packages](./packages) contains derivations for the two Go binaries.
The derivations are completety default Go-package derivations.

### NixOS module for FDO entities

The `fdo` module under [./module/fdo-module.nix](./module/fdo-module.nix) allows to configure a NixOS machine to take on a role in the FDO infrastructure.
The following enumeration lists the roles and the required parameters for this role.

- manufacturer server
  - port to listen on
  - private key identifying the manufacturer server
  - private key for device-key signing
  - public key of the above (I'm not sure why the manufacturer server needs)
  - public key of the owner server (to "sell" ownership vouchers)
  - how to reach the rendezvous server (this information is programmed onto device during initialization)
- rendezvous server
  - port to listen on
  - public key of the device-key-signing key
- owner server
  - port to listen on
  - private key identifying the owner
  - public key of the device-key-signing key
  - how to reach the owner server (this information is programmed into the rendezvous server when registering an ownership voucher)
  - a file to load to the device during onboarding
- client/device
  - path where to store the device credential
  - how to reach the manufacturer server

For the three servers, the module configures a systemd service that runs `go-fdo-server` with the desired configuration.
For the client, the module configures a systemd service whose behavior depends on the device state:
- very first boot in the factory, credential file does not exist: start device initialization (reaching out to manufacturer service)
- second boot (first boot at the deployment location), credential file exists: start device onboarding (reaching out to rendezvous server)
- every boot after: The service still tries device onboarding, but `go-fdo-client` recognizes the device is already onboarded

### VM-based end-to-end test

The test under [./checks/fdo-check.nix](./checks/fdo-check.nix) defines four VMs, one for each role.
The test should run as follows.

- start the three servers
- wait until all services are ready
- boot the device ("in the factory"), which should start initialization with the manufacturer service
- recognize finished initialization when credential file appears
- shut down device ("and send off to deployment")
- transfer ownership voucher from manufacturer to the owner, which automatically registers the voucher at the rendezvous server
- boot the device ("at the deployment location"), which finds its existing credential and thus starts onboarding by reaching out to the rendezvous server
- verify successful onboard by checking whether the onboard-payload file exists on the device
