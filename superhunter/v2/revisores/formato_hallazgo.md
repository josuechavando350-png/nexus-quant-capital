# Formato de hallazgo (compatible con superhunter/v2/marcador)

Cada revisor devuelve SOLO JSON:
{"hallazgos": [{"id": "N-01", "sev": "H|M|L", "titulo": "...", "clase": "permisos|dueno|bloqueo|contabilidad|oraculo|integracion|cadenas|inicializacion|reentrada|economia|especificacion|bordes|gas|azar|firmas|adelanto",
  "archivos": ["X.sol"], "funciones": ["f"], "causa": "...", "impacto": "...", "pasos": ["..."], "poc": false}]}
Sin hallazgo, devuelve {"hallazgos": []}. No inventes funciones que no existen; cita archivo y función reales.
