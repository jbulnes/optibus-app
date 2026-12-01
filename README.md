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

---

<img src="https://github.com/hernanspc/satelite_peru_app_mibus/blob/main/assets/icon/sp-icon.png" alt="Ejemplo de imagen">


library:



change_app_package_name:
flutter pub run change_app_package_name:main com.new.package.name
