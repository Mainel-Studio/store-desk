# Store Desk en Windows

El destino es Windows x64. GitHub Actions compila con Visual Studio 2022 y la revisión de Flutter 3.50.0 registrada en el proyecto. El flujo manual genera artefactos descargables en GitHub Actions.

## Compilar y abrir sin identidad de tienda

En **Actions → Store Desk Windows → Run workflow**, deja desmarcado `package_msix`. Descarga y extrae **StoreDesk-Windows-x64**. Abre `store_desk.exe` desde la carpeta extraída para que tenga acceso a sus DLL y a `data`. En una máquina limpia, instala el [redistribuible de Visual C++ x64](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist) si falta el runtime.

También se puede compilar desde un checkout en Windows x64 con Flutter, Visual Studio 2022 con **Desktop development with C++**, y Windows SDK. Desde la raíz, estos comandos resuelven las dependencias fijadas y generan el ejecutable en `build/windows/x64/runner/Release`.

```powershell
flutter pub get --enforce-lockfile
flutter build windows --release --no-pub
```

Para comprobar el ejecutable, abre Ajustes → Cuentas y verifica que el estado sin conexiones carga. Prueba la apertura y cancelación de los selectores de claves y CSV. Comprueba que el tema persiste al reiniciar y que la interfaz funciona en claro y oscuro al reducir la ventana a 1024 × 700 píxeles lógicos. En un perfil de prueba, guarda y borra una credencial de prueba y verifica ambos estados tras reiniciar. Evita acciones de aplicación contra tiendas reales durante esta comprobación.

Windows protege las credenciales con DPAPI, el cifrado ligado a la cuenta de Windows. Los datos locales usan la carpeta que devuelve `path_provider`. La versión empaquetada puede usar almacenamiento aislado por Windows. Los auxiliares CLI y MCP siguen siendo de macOS.

## Generar el MSIX para Microsoft Store

En Partner Center abre el producto reservado **Store Desk → Product management → Product identity**. Copia literalmente estos tres valores. En GitHub, créalos como **Repository secrets** en **Settings → Secrets and variables → Actions → Secrets**.

| Repository secret | Campo de Partner Center |
| --- | --- |
| `MSIX_PACKAGE_NAME` | **Package/Identity/Name** |
| `MSIX_PUBLISHER` | **Package/Identity/Publisher** (la cadena completa, incluido `CN=`) |
| `MSIX_PUBLISHER_DISPLAY_NAME` | **Package/Properties/PublisherDisplayName** |

Marca `package_msix` al lanzar el flujo. Deja `package_version` vacío para usar la versión de `pubspec.yaml`: `1.0.0+1` pasa a `1.0.0.0`, porque Microsoft Store reserva la cuarta parte y exige 0. Escribe una versión de cuatro partes terminada en cero solo si necesitas otra. La versión debe ser mayor que la última enviada a la tienda. El ejecutable `store_desk.exe` ya toma su versión de `pubspec.yaml` al compilar. El flujo aplica la identidad al manifiesto mediante XML y ejecuta MakeAppx, la herramienta de empaquetado del Windows SDK. Descarga **StoreDesk-MSIX-x64** para obtener `StoreDesk-x64.msix`.

En Windows puedes ejecutar el mismo empaquetado desde PowerShell. Define las tres variables de entorno con los valores reales y ejecuta este comando después de compilar Release. Sin `-PackageVersion`, el script toma la versión de `pubspec.yaml`. El paquete se guarda en `build/windows/x64/msix`.

```powershell
./windows/packaging/build-msix.ps1
```

MakeAppx valida el manifiesto durante el empaquetado. Para inspeccionar el resultado, el siguiente comando lo extrae en `msix-inspect`. Usa el ejecutable MakeAppx del Windows SDK en tu PATH. Compara `Identity` y `PublisherDisplayName` del manifiesto extraído con Partner Center.

```powershell
MakeAppx.exe unpack /p build/windows/x64/msix/StoreDesk-x64.msix /d msix-inspect
```

El MSIX se genera sin firma para el flujo de Microsoft Store. Microsoft aplica su firma durante la distribución. Para la prueba de arranque sin un certificado de desarrollo, usa el artefacto Release extraído. El flujo termina al guardar los artefactos en GitHub Actions. [Lista de comprobación de Microsoft para MSIX](https://learn.microsoft.com/en-us/windows/apps/publish/store-readiness-checklist).
