#ifndef WEB_SERVER_H
#define WEB_SERVER_H

// Configura las rutas HTTP (/, /api/state, /api/relay) e inicia el servidor en el puerto 80.
void webServerInit();

// Atiende peticiones HTTP entrantes; debe llamarse en cada iteración de loop().
void webServerHandle();

#endif  // WEB_SERVER_H
