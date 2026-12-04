# Расписание уроков (iOS)

SwiftUI + WKWebView + WidgetKit. Проект генерируется XcodeGen, собирается в неподписанный `Schedule.ipa` через GitHub Actions.

1. Загрузите всё содержимое этой папки в корень репозитория GitHub (включая `.github/workflows/build.yml`).
2. Вкладка **Actions** → **Build unsigned IPA** → дождитесь зелёной галочки (или нажмите **Run workflow**).
3. Внутри запуска скачайте артефакт **Schedule-ipa** (zip) → распакуйте → `Schedule.ipa`.
4. Установите через AltStore / SideStore.
