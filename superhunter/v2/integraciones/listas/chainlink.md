# Lista de chequeo: chainlink

Se activa con: `AggregatorV3Interface|latestRoundData|AggregatorV2V3|priceFeed|SequencerUptime`

- [ ] Cada feed tiene su propio heartbeat: no usar un solo umbral de staleness para todos (USDC/USD 24 h, ETH/USD 1 h).
- [ ] Revisar answer <= 0, updatedAt == 0, answeredInRound < roundId y startedAt.
- [ ] minAnswer/maxAnswer: en un desplome el feed se queda en el piso y el protocolo valúa de más.
- [ ] En L2: revisar el Sequencer Uptime Feed y el periodo de gracia tras reiniciar.
- [ ] Decimales del feed (8 vs 18) y de los tokens al convertir; feeds compuestos (X/ETH * ETH/USD).
- [ ] latestRoundData puede revertir (feed retirado): ¿try/catch o se traba todo el protocolo?
