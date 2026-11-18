# pos-escenarios · QA de POS Mobile con Maestro (staging)

Pruebas automáticas de la app **POS Mobile** de staging (`com.modelorama.POS.pre`) en un teléfono Android, con [Maestro](https://maestro.mobile.dev). Cada escenario de la matriz de QA tiene aquí su test, con el mismo ID. Es el mismo esquema que el repo `pam-v2-escenarios` usa con Playwright para PAMV2.

## Requisitos

| Qué | Para qué | Cómo comprobarlo |
|---|---|---|
| Java 17 o más reciente | Lo necesita Maestro | `java -version` |
| Maestro CLI 2.10 o más reciente | Corre los tests | `maestro --version` |
| adb (Android platform-tools) | Habla con el teléfono | `adb version` |
| Teléfono Android con depuración USB y la app de staging instalada | Ahí corren los tests | `adb devices` lo lista como `device` |
| Usuario de staging de POS Mobile (SAP ID, teléfono y contraseña) | El login de los tests | Entrar a mano una vez a la app |

## Primeros pasos

1. Clonar el repo y entrar a su carpeta.
2. Copiar los accesos de ejemplo y llenarlos con tu usuario de staging:
   ```bash
   cp .env.pos.example .env.pos
   ```
   `DISPOSITIVO` es opcional: si lo dejas vacío, se usa el único teléfono conectado.
3. Conectar el teléfono, desbloquearlo y correr el humo (solo abre la app y no escribe nada):
   ```bash
   ./correr.sh tests/pos/humo.yaml
   ```
   Si sale `1/1 Flow Passed`, el entorno está listo.

## Cómo está organizado

- **`tests/pos/NN-módulo/`**: un yaml por escenario. Los módulos se numeran como la app (01-Login, 02-Home, 03-Venta…) y el nombre del archivo empieza con el ID del escenario, por ejemplo `pos-login-esc-001-entra-con-datos-validos.yaml`.
- **`bloques/pos/`**: pasos que se repiten en muchos tests: `iniciar-sesion`, `navegar-home`, `abrir-caja`, `entrar-a-venta` y `descargar-catalogos`. Se usan con `runFlow: ../../../bloques/pos/iniciar-sesion.yaml`.
- **`correr.sh`**: revisa el teléfono, lee los accesos de `.env.pos`, guarda la versión de la app y corre Maestro.
- **`reportes/<fecha_hora>/`**: lo que deja cada corrida: `reporte.xml` (JUnit), capturas, logcat del teléfono y `version.txt`. No se sube al repo.

## Correr

Un test:

```bash
./correr.sh tests/pos/01-login/pos-login-esc-001-entra-con-datos-validos.yaml
```

Un módulo completo:

```bash
./correr.sh tests/pos/01-login
```

## Reglas

- Los accesos van solo en `.env.pos`, que no se sube. Nunca se escriben en los yaml.
- Solo staging. Prod no se automatiza.
- Nada que cobre en la terminal Clip se automatiza.
- Con datos incorrectos (contraseña, SAP ID, teléfono) se hace un solo intento por corrida, para no bloquear al usuario en Cognito.
- Dos personas no deben correr al mismo tiempo con el mismo usuario: se cierran la sesión una a la otra.
- Algunos tests usan datos fijos de staging que dependen del usuario del `.env.pos`. Por ejemplo, `pos-login-esc-005` usa una tienda que no es del usuario: si corres con otro usuario, confirma antes que esa tienda tampoco sea tuya.
