# Enfoque: permisos

Control de acceso y entradas alternas. Para cada función que mueve, quema o bloquea fondos o posiciones de otra dirección, comprueba que el que llama sea el dueño o esté aprobado. Usa la tabla de entradas: cada efecto (mint, deposit, stake, burn, retiro, bridge) debe tener las mismas restricciones (blacklist, roles, KYC, pausa) por todos los caminos, incluidos composers, routers, callbacks y rutas entre cadenas. Busca llamadas con destino y datos que pone el usuario.
