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
2. Entrar a **Opciones de desarrollador → Depuración inalámbrica** (en la misma red Wi-Fi que la PC).
3. Tocar **Vincular dispositivo con código de vinculación** (anotar la `IP:PUERTO` y el código de 6 dígitos).

### 2. En PowerShell
1. Vincular el celular con ADB (solo la primera vez):
   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" pair <IP>:<PUERTO_VINCULACION>
   ```
   *(Ingresar el código de 6 dígitos que muestra el celular.)*
2. Verificar el ID del dispositivo conectado:
   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices
   ```
3. Redirigir el puerto `8080` de `mi-api-go` hacia el celular *(para que `http://localhost:8080` y `ws://localhost:8080` del `.env` funcionen sin abrir el firewall)*:
   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" -s adb-6HJV65KJG6GUCE45-F1G0KH._adb-tls-connect._tcp reverse tcp:8080 tcp:8080
   ```
4. Ejecutar la aplicación en el celular desde la carpeta del proyecto:
   ```powershell
   cd "c:\Users\JORGE\Documents\Proyecto Go\mi-api-go\guide-project\optibus-app"
   flutter run -d adb-6HJV65KJG6GUCE45-F1G0KH._adb-tls-connect._tcp
   ```
   *(Si el ID del dispositivo cambia al reconectar, reemplázalo por el que devuelva `flutter devices`.)*

---

<img src="https://github.com/hernanspc/satelite_peru_app_mibus/blob/main/assets/icon/sp-icon.png" alt="Ejemplo de imagen">


library:



change_app_package_name:
flutter pub run change_app_package_name:main com.new.package.name
