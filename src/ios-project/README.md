# IPAVault v3.1 — Liquid Glass + SideStore Anisette + Списки IPA_Downloader

Нативное iOS-приложение (SwiftUI) в стиле **Liquid Glass** с иконками приложений, встроенным каталогом популярных и удалённых приложений из `kda2495/IPA_Downloader` (`AppsList.txt` + `AppsListCustom.txt`), автоматической проверкой удаления из App Store (RU / US) и надёжным входом **SideStore Anisette + FairPlay SAP**.

## Что нового (по обновлению IPA_Downloader)

- **Интерфейс Liquid Glass**: полупрозрачные стеклянные карточки (`.ultraThinMaterial`), зеркальные грани, мягкий градиентный фон, плавная адаптация под светлую и тёмную тему и собственная Liquid Glass иконка приложения. Полностью совместимо с **Xcode 16 (`macos-15`)** и iOS 16.4–26.
- **Отдельное меню «Популярные и .txt»**:
  - Встроен актуальный список **714 популярных приложений** (`Sources/Resources/AppsList.txt` из `kda2495/IPA_Downloader`, включая банковские и удалённые приложения) + кнопка обновления напрямую с GitHub.
  - Поддержка пользовательского списка **Свой `.txt`** (`AppsListCustom.txt`): импорт любого `.txt` из «Файлов» или редактирование прямо на iPhone.
  - Поддержка нового формата привязки версий к iOS из обновления `IPA_Downloader`: `Название: AppID | 15-16=ExternalVersionID | 17=ExternalVersionID` с отдельной вкладкой **По iOS**.
- **Автоматическая проверка на удаление и иконки приложений**:
  - Пакетная проверка через iTunes Lookup (`RU` → fallback `US`, по 80 приложений за запрос) определяет статус каждого приложения: **Удалено из App Store**, **Удалено в RU (есть US)** или **В App Store (RU)**.
  - Автоматически подгружает и кэширует реальные иконки приложений (в том числе из `metadata` plist для удалённых приложений), а для полностью недоступных в каталоге рисует фирменные градиентные иконки.
- **Надёжный вход и выгрузка удалённых IPA**:
  - **SideStore Anisette** (`SideStore/anisette-servers` с авто-failover) + локальный **FairPlay SAP / `kbsync`** (`MapleSAP` + `libunicorn.a` + `libWaffleSAP.a`).
  - 4-ступенчатый каскад для удалённых приложений без публичного каталога (`ent/download` → `volumeStoreDownloadProduct` → `redownloadProduct` → `updateProduct`).
  - **0 внешних SPM-зависимостей** — стабильная сборка на `macos-15` без ошибок `PartyUI` / Swift 6.2.

## Как собрать готовый `.ipa` на GitHub Actions

1. Создайте новый пустой репозиторий на GitHub и загрузите туда содержимое архива.
2. Убедитесь, что файл `.github/workflows/build-ipa.yml` попал в репозиторий (вкладка **Actions**).
3. Дождитесь окончания сборки (обычно 4–6 минут на `macos-15`).
4. Скачайте артефакт `IPAVault-SideStoreAnisette-unsigned-ipa`, распакуйте и установите `.ipa` через SideStore, AltStore, LiveContainer, TrollStore или Sideloadly.
