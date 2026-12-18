# satelite_peru_mibus

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Cómo levantar la aplicación en un Emulador Android (PowerShell)

### Requisitos previos
1. Tener instalado **Flutter SDK**, **Java JDK 17** y **Android SDK** (con un emulador creado desde Android Studio, ej. `Medium_Phone_API_36.1`).
2. En Windows, activar el **Modo de desarrollador** (necesario para los symlinks de plugins de Flutter):
   ```powershell
   start ms-settings:developers
   ```
3. Crear el archivo `.env` en la raíz del proyecto a partir de `.env.example` (mismo formato que `mi-frontend-vue/.env`: `API_BASE_URL=http://localhost:8080` y `WS_BASE_URL=ws://localhost:8080`; en emulador Android la app traduce automáticamente `localhost` a `10.0.2.2` y agrega `/api/v1`).

### Pasos desde la terminal (PowerShell)
1. Ingresar a la carpeta del proyecto:
   ```powershell
   cd "c:\Users\JORGE\Documents\Proyecto Go\mi-api-go\guide-project\optibus-app"
   ```
2. Instalar y vincular dependencias de Flutter:
   ```powershell
   flutter pub get
   ```
3. Listar los emuladores disponibles:
   ```powershell
   flutter emulators
   ```
4. Iniciar el emulador Android (esperar ~15–30 segundos a que encienda):
   ```powershell
   flutter emulators --launch Medium_Phone_API_36.1
   ```
5. Verificar que Flutter detecte el emulador encendido:
   ```powershell
   flutter devices
   ```
   *(Aparecerá un dispositivo similar a `sdk gphone64 x86 64 • emulator-5554 • android-x64`.)*
6. Ejecutar la aplicación en el emulador:
   ```powershell
   flutter run -d emulator-5554
   ```
   - Presiona `r` para **Hot Reload**.
   - Presiona `R` para **Hot Restart**.
   - Presiona `q` para detener la aplicación.

## Cómo levantar la aplicación en un Celular Android físico (Wi-Fi / Depuración inalámbrica)

### 1. En el celular Android (Android 11+)
1. Activar **Opciones de desarrollador** (*Ajustes → Acerca del teléfono → tocar 7 veces en Número de compilación*).
2. Entrar a **Opciones de desarrollador → Depuración inalámbrica** (en la misma red Wi-Fi que la PC) y activarla.
3. En esa pantalla principal verás **Dirección IP y puerto** (ej. `192.168.18.22:37451`) — ese es el puerto **de conexión** que usarás en el paso `connect`.
4. Para vincular por primera vez, tocar el botón **Vincular dispositivo con código de vinculación**: ahí te mostrará una `IP:PUERTO` temporal (distinta a la de afuera) y un **código de 6 dígitos**.

### 2. En PowerShell
1. **Primero vincular (`pair`)** usando la `IP:PUERTO` que aparece dentro de **Vincular dispositivo con código de vinculación**:
   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" pair <IP>:<PUERTO_VINCULACION>
   ```
   *(Al ejecutarlo te pedirá el **código de 6 dígitos** que muestra el celular. Ingrésalo y presiona Enter.)*
2. **Luego conectar (`connect`)** usando la `IP:PUERTO` **de afuera**, la que aparece en la pantalla principal de **Depuración inalámbrica** donde dice **Dirección IP y puerto**:
   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" connect <IP>:<PUERTO_CONEXION>
   ```
3. Verificar el dispositivo conectado en ADB y Flutter:
   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices
   flutter devices
   ```
4. *(Solo si tu `.env` apunta a `localhost:8080`; si apunta a `https://optibus.pe`, omite este paso)* Redirigir el puerto `8080` de `mi-api-go` hacia el celular:
   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" -s <IP>:<PUERTO_CONEXION> reverse tcp:8080 tcp:8080
   ```
5. Ejecutar la aplicación en el celular desde la carpeta del proyecto:
   ```powershell
   cd "c:\Users\JORGE\Documents\Proyecto Go\mi-api-go\guide-project\optibus-app"
   flutter run -d <IP>:<PUERTO_CONEXION>
   ```
   *(Reemplaza `<IP>:<PUERTO_CONEXION>` por el ID exacto que devuelva `flutter devices`.)*

---

<img src="https://github.com/hernanspc/satelite_peru_app_mibus/blob/main/assets/icon/sp-icon.png" alt="Ejemplo de imagen">


library:



change_app_package_name:
flutter pub run change_app_package_name:main com.new.package.name
