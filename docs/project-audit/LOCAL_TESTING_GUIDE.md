# Local Testing Guide

**Last Updated:** December 2, 2026

---

## 1. Automated Test Commands

### Backend Unit Tests (`MOT.Tests`)
```powershell
cd d:\Project\MOT\backend
dotnet test MOT.Tests/MOT.Tests.csproj --no-restore -m:1 --disable-build-servers
```

### Backend Integration Tests (`MOT.IntegrationTests`)
```powershell
cd d:\Project\MOT\backend
$env:MOT_ENABLE_MYSQL_INTEGRATION_TESTS = "true"
$env:MOT_MYSQL_TEST_CONNECTION_STRING = "Server=localhost;Port=3306;Database=mot_test;Uid=root;Pwd=your_local_password;"
dotnet test MOT.IntegrationTests/MOT.IntegrationTests.csproj -m:1 --disable-build-servers
```

### Frontend Analysis, Tests & Web Build
```powershell
cd d:\Project\MOT\frontend
flutter analyze --no-pub
flutter test --no-pub
flutter build web --no-pub
```

---

## 2. End-to-End Local Verification Checklist

1. **Health & Swagger:** Verify `GET http://localhost:5000/health` returns `200 OK` (`{"status":"healthy"}`).
2. **Auth Flow:** Register a new account, log out, log back in on both Flutter Web and Android.
3. **Subjects & Tasks:** Create a subject with a color tag, create a task, edit/complete a task (`PUT` and `PATCH`), verify XP increments.
4. **Study Timer:** Select a subject, start a session, pause, resume, end session, verify session history and Dashboard daily totals.
5. **Multi-Platform Sync:** Log into the same account on Mobile and Web and verify Dashboard, Subjects, Tasks, and Habits match.
