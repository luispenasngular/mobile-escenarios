# pos-escenarios · QA de las apps móviles con Maestro (staging)

Pruebas automáticas de dos apps de staging en un teléfono Android, con [Maestro](https://maestro.mobile.dev):

| App | Paquete | Tests | Bloques | Accesos |
|---|---|---|---|---|
| **POS Mobile** | `com.modelorama.POS.pre` | `tests/pos/` | `bloques/pos/` | `.env.pos` |
| **Botella Abierta** | `com.modelorama.openbottle.pre` | `tests/ba/` | `bloques/ba/` | `.env.ba-<perfil>` |

Cada escenario de la matriz de QA tiene aquí su test, con el mismo ID. En Botella Abierta la tabla de escenarios de cada módulo está en el vault del backlog, en `Manual IA/BA-QA/NN-módulo/Escenarios - <Módulo>.md`; la de POS Mobile está en el vault del backlog. Es el mismo esquema que el repo `pam-v2-escenarios` usa con Playwright para PAMV2.

## Requisitos

| Qué | Para qué | Cómo comprobarlo |
|---|---|---|
| Java 17 o más reciente | Lo necesita Maestro | `java -version` |
| Maestro CLI 2.10 o más reciente | Corre los tests | `maestro --version` |
| adb (Android platform-tools) | Habla con el teléfono | `adb version` |
| Teléfono Android con depuración USB y la app de staging instalada | Ahí corren los tests | `adb devices` lo lista como `device` |
| Usuarios de staging | El login de los tests | Entrar a mano una vez a la app |

Usuarios: en POS Mobile, SAP ID, teléfono y contraseña. En Botella Abierta, teléfono y contraseña de cada perfil que vayas a usar.

## Primeros pasos

1. Clonar el repo y entrar a su carpeta.
2. Copiar los accesos de ejemplo y llenarlos con tus usuarios de staging:
   ```bash
   cp .env.pos.example .env.pos
   ```
   ```bash
   cp .env.ba.example .env.ba-empresario
   ```
   En Botella Abierta hay un archivo por perfil: `.env.ba-empresario`, `.env.ba-restaurantero`, `.env.ba-restaurantero-2`… `DISPOSITIVO` es opcional: si lo dejas vacío, se usa el único teléfono conectado.
3. Conectar el teléfono, desbloquearlo y correr el humo de la app (solo la abre y no escribe nada):
   ```bash
   ./correr.sh tests/pos/humo.yaml
   ```
   ```bash
   ./correr.sh tests/ba/humo.yaml
   ```
   Si sale `1/1 Flow Passed`, el entorno está listo.

## Cómo está organizado

- **`tests/<app>/NN-módulo/`**: un yaml por escenario. Los módulos se numeran como la app y el nombre del archivo empieza con el ID del escenario, por ejemplo `pos-login-esc-001-entra-con-datos-validos.yaml` o `ba-login-esc-001-….yaml`.
  - POS Mobile: 01-login, 02-home, 03-venta…
  - Dentro de un módulo, una subcarpeta por funcionalidad, igual que las secciones de su tabla de escenarios. Por ejemplo, POS 01-login: `entrar-con-datos-validos/`, `datos-incorrectos/`, `campos-del-formulario/`, `recordar-datos/`. El ID no cambia al mover un test de subcarpeta.
  - Botella Abierta: 01-login, 02-ordenes-asignadas (empresario) y 03-pedido (restaurantero).
- **`bloques/<app>/`**: pasos que se repiten en muchos tests. Se usan con una ruta relativa al test: `runFlow: ../../../bloques/<app>/iniciar-sesion.yaml` si el test está en la carpeta del módulo, o `../../../../bloques/…` si está en una subcarpeta de funcionalidad.
  - POS Mobile: `iniciar-sesion`, `navegar-home`, `abrir-caja`, `entrar-a-venta` y `descargar-catalogos`.
  - Botella Abierta: `iniciar-sesion` y `cerrar-sesion` (sirven para empresario y restaurantero).
- **`correr.sh`**: según la carpeta del test sabe qué app es. Revisa el teléfono, lee los accesos, guarda la versión de la app (y en BA el perfil) y corre Maestro.
- **`reportes/<fecha_hora>/`**: lo que deja cada corrida: `reporte.xml` (JUnit), capturas, logcat del teléfono y `version.txt`. No se sube al repo.

## Correr

POS Mobile, un test o un módulo completo:

```bash
./correr.sh tests/pos/01-login/entrar-con-datos-validos/pos-login-esc-001-entra-con-datos-validos.yaml
```

Solo una funcionalidad del módulo:

```bash
./correr.sh tests/pos/01-login/datos-incorrectos
```

```bash
./correr.sh tests/pos/01-login
```

Botella Abierta usa el perfil `empresario` si no dices otro:

```bash
./correr.sh tests/ba/01-login
```

```bash
./correr.sh tests/ba/01-login --perfil restaurantero
```

En Botella Abierta, `correr.sh` también pasa los accesos de todos los perfiles como `<PERFIL>_USERNAME` y `<PERFIL>_PASSWORD` (por ejemplo `RESTAURANTERO_USERNAME`), para los tests que entran con otro perfil.

## Reglas

- Los accesos van solo en `.env.pos` y `.env.ba-<perfil>`, que no se suben. Nunca se escriben en los yaml.
- Solo staging. Prod no se automatiza.
- Nada que cobre en la terminal Clip se automatiza.
- Con datos incorrectos (contraseña, SAP ID, teléfono) se hace un solo intento por corrida, para no bloquear al usuario en Cognito.
- Dos personas no deben correr al mismo tiempo con el mismo usuario: se cierran la sesión una a la otra.
- Algunos tests usan datos fijos de staging que dependen del usuario del `.env`. Por ejemplo, `pos-login-esc-005` usa una tienda que no es del usuario: si corres con otro usuario, confirma antes que esa tienda tampoco sea tuya.
