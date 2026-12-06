# Lista de chequeo: proxies

Se activa con: `Initializable|initializer|UUPSUpgradeable|_authorizeUpgrade|TransparentUpgradeableProxy|upgradeTo|reinitializer`

- [ ] Implementación sin _disableInitializers en el constructor.
- [ ] initialize sin protección o que se puede llamar dos veces / adelantar.
- [ ] Orden de herencia y huecos de storage entre versiones; ERC-7201.
- [ ] _authorizeUpgrade sin control de acceso.
