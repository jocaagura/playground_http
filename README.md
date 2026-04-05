# HTTP Playground con Flutter + Jocaagura Domain

Pequeña aplicación de ejemplo construida con Flutter para probar un backend local en Dart, pensada como apoyo para un tutorial de `dartServer` con `shelf`.

La app permite:

- Especificar una URL manualmente
- Seleccionar el método HTTP (`GET` o `POST`)
- Enviar headers en formato JSON
- Enviar body en formato JSON
- Visualizar la respuesta raw de la solicitud
- Consultar un historial en memoria de solicitudes anteriores

## Objetivo

Este proyecto sirve como cliente de pruebas para un backend local, por ejemplo un servidor en `shelf` corriendo en:

```txt
http://localhost:8080/echo
````

La idea es poder inspeccionar rápidamente solicitudes y respuestas mientras se construye un servidor HTTP en Dart.

---

## Características

* UI simple para pruebas manuales
* Integración con el flujo:
  `Service -> Gateway -> Repository -> UseCase -> Facade -> Bloc`
* Gateway local desacoplado de la librería base
* Servicio HTTP real usando `dart:io`
* Historial en memoria para reintentar o inspeccionar solicitudes previas

---

## Estructura general

```txt
lib/
├─ main.dart
└─ infrastructure/
   ├─ gateways/
   │  └─ my_gateway_http_impl.dart
   └─ services/
      └─ real_http_request_service.dart
```

### Archivos principales

#### `main.dart`

Contiene la interfaz visual del playground:

* URL
* método HTTP
* headers
* body
* respuesta raw
* historial

#### `my_gateway_http_impl.dart`

Implementación local de `GatewayHttpRequest` adaptada al contrato actual de `ServiceHttpRequest`.

#### `real_http_request_service.dart`

Implementación real de transporte HTTP usando `dart:io`.

---

## Requisitos

* Flutter instalado
* Dart SDK compatible con tu versión de Flutter
* Un backend local en ejecución, por ejemplo con `shelf`

---

## Cómo ejecutar

### 1. Levanta tu servidor local

Por ejemplo, si tu backend corre en el puerto `8080`:

```txt
http://localhost:8080/echo
```

### 2. Ejecuta la app Flutter

```bash
flutter pub get
flutter run
```

---

## Uso

### GET

1. Selecciona `GET`
2. Escribe la URL
3. Agrega headers si lo necesitas
4. Presiona **Enviar**

### POST

1. Selecciona `POST`
2. Escribe la URL
3. Agrega headers en JSON
4. Agrega body en JSON
5. Presiona **Enviar**

---

## Formato de headers

Los headers deben enviarse como un objeto JSON.

Ejemplo:

```json
{
  "Content-Type": "application/json",
  "X-Debug": "true"
}
```

---

## Formato del body

El body debe ser un objeto JSON.

Ejemplo válido:

```json
{
  "message": "hola backend",
  "source": "flutter_playground"
}
```

Ejemplo no válido para esta versión:

```json
[
  "a",
  "b"
]
```

---

## Ejemplo de prueba

### URL

```txt
http://localhost:8080/echo
```

### Headers

```json
{
  "Content-Type": "application/json"
}
```

### Body

```json
{
  "hello": "world"
}
```

---

## Respuesta esperada

La aplicación mostrará una salida raw con información como:

* método
* uri
* request headers
* request body
* metadata
* statusCode
* reasonPhrase
* response headers
* response body
* response raw body

---

## Limitaciones actuales

Esta primera versión:

* solo soporta `GET` y `POST` en la UI
* guarda historial solo en memoria
* está pensada para pruebas locales
* usa `dart:io`, por lo que no está orientada a Flutter Web

---

## Próximas mejoras sugeridas

* Soporte UI para `PUT` y `DELETE`
* Persistencia local del historial
* Botón para repetir request
* Botón para copiar respuesta
* Visualización del tiempo de respuesta
* Indicadores visuales por `statusCode`

---

## Nota sobre Flutter Web

Esta implementación usa `dart:io` para el transporte HTTP, por lo que está orientada a escritorio o móvil.

Si deseas usar una versión web, tendrás que considerar:

* restricciones del navegador
* CORS
* una implementación de transporte distinta

---

## Caso de uso educativo

Este proyecto fue planteado como apoyo para un tutorial de construcción de backend local en Dart con `shelf`, permitiendo:

* probar endpoints rápidamente
* inspeccionar respuestas del servidor
* validar headers y payloads
* visualizar el flujo completo entre frontend y backend

---

## Licencia

Este proyecto se distribuye bajo la licencia MIT. Revisa el archivo [LICENSE](LICENSE).
