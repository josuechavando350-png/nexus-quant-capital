# Megapot (Code4rena 2025-11) — hallazgos ANTES de abrir el reporte
Revisión manual parcial (Jackpot.sol, partes de JackpotLPManager). Sin tiempo para GuaranteedMinimumPayoutCalculator ni TicketComboTracker a fondo.

Candidatos (sin PoC):
- M? emergencyRefundTickets calcula el reembolso con el referralFee GLOBAL actual, no con el que estaba vigente al comprar el boleto. Si el owner cambia referralFee a mitad del sorteo, los reembolsos pagan de más (insolvencia para los demás) o de menos (área de preocupación 12 del README).
- L? _payReferrersWinnings: el redondeo del reparto entre referidos deja polvo que nadie puede cobrar.
- Revisado sin hallazgo: cálculo de tier por bits (popCount y bonusball), doble cobro (el boleto se quema antes de pagar), boletos de sorteos futuros.
