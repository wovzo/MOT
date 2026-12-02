# Local Development Setup Guide

**Last Updated:** December 2, 2026

---

## 1. Required SDKs & Tools

- **.NET SDK:** `8.0.x` (tested with .NET SDK `9.0.315` targeting `net8.0`)
- **Flutter SDK:** `3.47.1` (`stable` channel) / **Dart:** `3.13.1`
- **Database (Local):** MariaDB `10.11+` or MySQL `8.0.41` on `localhost:3306`
- **Mobile / Web Targets:** Android SDK / Emulator, iOS Simulator (macOS), Chrome / Edge

---

## 2. Environment Variables & Configuration

### Backend (`d:\Project\MOT\backend\MOT.Api`)
In `Development` mode (`ASPNETCORE_ENVIRONMENT=Development`), `Program.cs` falls back to:
- **Database:** `Server=localhost;Port=3306;Database=mindontrack_dev;` (override via `DB_CONNECTION_STRING` env var or `ConnectionStrings:DefaultConnection`)
- **JWT Secret:** Development-only fallback key (override via `JWT_SECRET` env var)
- **Port:** `5000` (override via `PORT` env var)

### Optional MySQL Integration Tests (`MOT.IntegrationTests`)
Set the following environment variables before running `dotnet test MOT.IntegrationTests`:
```powershell
$env:MOT_ENABLE_MYSQL_INTEGRATION_TESTS = "true"
$env:MOT_MYSQL_TEST_CONNECTION_STRING = "Server=localhost;Port=3306;Database=mot_test;Uid=root;Pwd=your_local_password;"
```

---

## 3. Startup Commands

### 3.1 Start Backend API
```powershell
cd d:\Project\MOT\backend
$env:ASPNETCORE_ENVIRONMENT = "Development"
$env:DB_CONNECTION_STRING = "Server=localhost;Port=3306;Database=mindontrack_dev;Uid=root;Pwd=your_local_password;"
dotnet run --project MOT.Api/MOT.Api.csproj
```
- **API Base URL:** `http://localhost:5000/api/`
- **Health Check:** `http://localhost:5000/health`
- **Swagger UI:** `http://localhost:5000/swagger`

### 3.2 Start Flutter Web
```powershell
cd d:\Project\MOT\frontend
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:5000/api/
```
*(Without `--dart-define`, `NetworkClient.resolveBaseUrl()` defaults to `http://localhost:5000/api/` on Web/iOS/Desktop and `http://10.0.2.2:5000/api/` on Android Emulator.)*

### 3.3 Start Flutter Android
```powershell
cd d:\Project\MOT\frontend
flutter run -d android --dart-define=API_BASE_URL=http://10.0.2.2:5000/api/
```
*(For a physical Android device on the same LAN, pass your machine's LAN IP, e.g. `--dart-define=API_BASE_URL=http://192.168.1.100:5000/api/`.)*

---

## 4. Troubleshooting

- **`dotnet build` / `dotnet test` hangs or fails in restricted shells:** Pass `-m:1 --disable-build-servers`.
- **Android Emulator cannot reach `localhost:5000`:** Ensure you use `10.0.2.2:5000` (configured automatically by `NetworkClient.resolveBaseUrl()`) and that `AndroidManifest.xml` includes `android.permission.INTERNET`.
- **Password Reset OTP Emails Locally:** If no local SMTP credentials are set in `Smtp:Username` / `Smtp:Password`, OTP emails will fail unless configured with a local SMTP trap (e.g., MailHog/Papercut) or dev SMTP credentials.
