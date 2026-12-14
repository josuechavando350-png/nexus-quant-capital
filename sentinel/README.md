# NQC Sentinel

Motor defensivo de ciberseguridad. Versión 0.1.0: el núcleo, probado, sobre el
que se construye lo demás. Solo biblioteca estándar de Python (3.10+), sin
dependencias, así que corre igual en un servidor, en GitHub Actions o en Termux.

Es estrictamente defensivo: observa y reporta. No explota, no adivina
contraseñas, no hace fuzzing y no modifica nada en el objetivo.

## Qué hace hoy

**Postura externa de un dominio** (`posture`). Lo mismo que ve cualquier
navegador o servidor de correo, unas diez peticiones por auditoría:

- Certificado HTTPS: validez, nombre, vencimiento; TLS obsoleto negociado o aceptado.
- Cabeceras: HSTS, CSP (y sus debilidades), clickjacking, nosniff,
  Referrer-Policy, Permissions-Policy, versiones expuestas, CORS con credenciales.
- Cookies sin `Secure`, `HttpOnly` o `SameSite`.
- HTTP sin redirección a HTTPS; `security.txt`.
- Suplantación de correo: SPF y DMARC. Emisión de certificados: CAA.

**Higiene de un repositorio** (`code`):

- Secretos en archivos: llaves privadas, llaves de wallet, tokens de AWS, GitHub,
  Stripe, Slack, Google y proveedores de IA, credenciales en URLs y genéricas.
  La evidencia siempre va censurada; el secreto nunca se copia al reporte.
- Workflows de GitHub Actions: acciones sin fijar a un commit,
  `pull_request_target` con checkout del PR, inyección de comandos con
  `${{ github.event... }}`, permisos amplios, `curl | bash`.

**Evidencia.** Cada reporte lleva calificación (A–F, 0–100), una huella
SHA-256 determinista y puede registrarse en una bitácora encadenada por hash:
editar, borrar o reordenar un registro pasado rompe la verificación.

## Candados

- **Alcance obligatorio.** `posture` no toca la red si el dominio no está en un
  archivo de alcance con quién autorizó y hasta cuándo. Sin IPs ni URLs.
- **Solo direcciones públicas.** Si el dominio resuelve a una dirección interna
  o de loopback, la auditoría se niega (evita que se use para sondear redes internas).
- **El certificado no se omite.** Si no valida, se reporta como crítico y no se
  leen cabeceras por esa conexión.
- Respuestas DNS validadas (id de transacción, pregunta, límites, bucles de compresión).

## Uso

```
cd sentinel

# Postura de un dominio autorizado
cp scope.example.json scope.json   # editar con el dominio y la autorización real
python3 -m nqc_sentinel posture midominio.com --scope scope.json --out salida/ --ledger bitacora.jsonl

# Repositorio (código 1 si hay algo alto o crítico: sirve como candado de CI)
python3 -m nqc_sentinel code /ruta/al/repo --fail-on high

# Verificar la bitácora
python3 -m nqc_sentinel ledger-verify bitacora.jsonl
```

Hallazgos aceptados en `code`: comentario `sentinel:allow` en la línea, o
`--baseline archivo` con las huellas completas (una por línea).

## Pruebas

```
cd sentinel
PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tests -t .
```

71 pruebas, sin internet. Incluyen servidores TLS y HTTP reales en localhost,
respuestas DNS truncadas en cada byte y 3,000 respuestas DNS corrompidas al azar.

## Límites conocidos

- Aún no se ha corrido `posture` contra un dominio real en internet: los
  analizadores y la orquestación están probados con datos simulados y la capa
  de red contra servidores locales. La primera corrida real debe ser sobre un
  dominio propio.
- La prueba de TLS 1.0/1.1 depende del OpenSSL del equipo; si no puede
  ofrecerlos, el reporte lo dice en vez de suponer.
- El conteo de consultas SPF no sigue los `include` anidados.
- DKIM no se revisa (requiere conocer el selector). Tampoco DNSSEC ni MTA-STS.
- SPF y DMARC se consultan en el nombre dado (sin `www`); no se usa la lista
  pública de sufijos para hallar el dominio organizacional.
- `code` revisa los archivos actuales, no el historial de git, y lee los
  workflows por líneas, sin un parser YAML completo.
- La bitácora prueba consistencia interna; para probar que no fue reemplazada
  entera hay que anclar su último hash en un lugar externo.
- Una calificación alta significa que estas revisiones pasaron, no que el
  sistema sea invulnerable.

## Relación con el resto del repositorio

Vive aislado en `sentinel/`: no importa ni modifica código de Census,
Protocol/Fork o `migration/`, no agrega workflows activos, no usa secretos y no
despliega nada. `migration/verify_isolation.py` todavía no reconoce este
directorio (ni los documentos SUPERHUNTER que ya están en la raíz), así que
sigue reportando `unreviewed root file`; ajustar esa lista es una decisión de
revisión aparte y no se tocó aquí.
