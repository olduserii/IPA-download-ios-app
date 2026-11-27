import buildIpaYml from './ios-project/github-workflows/build-ipa.yml?raw';
import projectYml from './ios-project/project.yml?raw';
import patchMapleSapPy from './ios-project/patches/patch_maplesap.py?raw';
import generateAppIconSwift from './ios-project/patches/generate_app_icon.swift?raw';
import readmeMd from './ios-project/README.md?raw';
import bridgingHeaderH from './ios-project/Sources/Bridge/SAP-Bridging-Header.h?raw';
import nativeStoreEngineSwift from './ios-project/Sources/Bridge/NativeStoreEngine.swift?raw';
import sideStoreAnisetteSwift from './ios-project/Sources/Services/SideStoreAnisette.swift?raw';
import appCatalogServiceSwift from './ios-project/Sources/Services/AppCatalogService.swift?raw';
import appsListTxt from './ios-project/Sources/Resources/AppsList.txt?raw';
import vaultModelsSwift from './ios-project/Sources/Models/VaultModels.swift?raw';
import vaultControllerSwift from './ios-project/Sources/ViewModels/VaultController.swift?raw';
import appEntrySwift from './ios-project/Sources/IPAVaultApp.swift?raw';
import contentViewSwift from './ios-project/Sources/Views/ContentView.swift?raw';
import liquidGlassStyleSwift from './ios-project/Sources/Views/LiquidGlassStyle.swift?raw';
import popularAppsViewSwift from './ios-project/Sources/Views/PopularAppsView.swift?raw';
import deletedExtractorViewSwift from './ios-project/Sources/Views/DeletedExtractorView.swift?raw';
import catalogSearchViewSwift from './ios-project/Sources/Views/CatalogSearchView.swift?raw';
import downloadsLibraryViewSwift from './ios-project/Sources/Views/DownloadsLibraryView.swift?raw';
import accountAnisetteViewSwift from './ios-project/Sources/Views/AccountAnisetteView.swift?raw';

export interface ProjectFile {
  path: string;
  group: string;
  language: 'swift' | 'yaml' | 'python' | 'markdown' | 'c' | 'text';
  summary: string;
  content: string;
  lines: number;
  bytes: number;
}

function makeFile(
  path: string,
  group: string,
  language: ProjectFile['language'],
  summary: string,
  content: string
): ProjectFile {
  return {
    path,
    group,
    language,
    summary,
    content,
    lines: content.split('\n').length,
    bytes: new TextEncoder().encode(content).length,
  };
}

export const IOS_PROJECT_FILES: ProjectFile[] = [
  makeFile(
    '.github/workflows/build-ipa.yml',
    'Сборка (0 внешних SPM)',
    'yaml',
    'GitHub Actions workflow на macos-15 (Xcode 16): компилирует libunicorn.a + libWaffleSAP.a, патчит MapleSAP, генерирует Liquid Glass AppIcon и собирает IPAVault-SideStoreAnisette-unsigned.ipa.',
    buildIpaYml
  ),
  makeFile(
    'project.yml',
    'Сборка (0 внешних SPM)',
    'yaml',
    'Спецификация XcodeGen (iOS 16.4, Swift 5.0): подключает Sources/Resources/AppsList.txt, Assets.xcassets (AppIcon), локальный MapleSAP и 0 внешних SPM-зависимостей.',
    projectYml
  ),
  makeFile(
    'patches/patch_maplesap.py',
    'Сборка (0 внешних SPM)',
    'python',
    'Патч локального MapleSAP: добавляет StoreParsing.downloadDirect и 4-ступенчатый каскад inspectDeleted для удалённых приложений без публичного каталога.',
    patchMapleSapPy
  ),
  makeFile(
    'patches/generate_app_icon.swift',
    'Сборка (0 внешних SPM)',
    'swift',
    'Автогенератор 1024×1024 иконки приложения в стиле Liquid Glass (CoreGraphics, без внешних зависимостей) прямо на этапе сборки CI.',
    generateAppIconSwift
  ),
  makeFile(
    'README.md',
    'Сборка (0 внешних SPM)',
    'markdown',
    'Инструкция по сборке на macos-15, работе с меню популярных/.txt приложений, Liquid Glass и SideStore Anisette.',
    readmeMd
  ),
  makeFile(
    'Sources/Resources/AppsList.txt',
    'Списки .txt и проверка удаления',
    'text',
    'Актуальный список 714 популярных и удалённых приложений из kda2495/IPA_Downloader (Files/AppsList.txt), встроенный в приложение + синхронизация с GitHub.',
    appsListTxt
  ),
  makeFile(
    'Sources/Services/AppCatalogService.swift',
    'Списки .txt и проверка удаления',
    'swift',
    'Загрузка AppsList.txt / AppsListCustom.txt, кэширование иконок и быстрая пакетная проверка удаления в App Store (RU → US по 80 ID за запрос).',
    appCatalogServiceSwift
  ),
  makeFile(
    'Sources/Services/SideStoreAnisette.swift',
    'SideStore Anisette и нативный SAP',
    'swift',
    'Клиент официальных серверов SideStore/anisette-servers с авто-failover, живым тестом задержки и AnisetteAuthenticatedTransport (X-Apple-AMD / X-Apple-AMD-M).',
    sideStoreAnisetteSwift
  ),
  makeFile(
    'Sources/Bridge/SAP-Bridging-Header.h',
    'SideStore Anisette и нативный SAP',
    'c',
    'C-заголовок моста к нативным функциям libWaffleSAP.a (FairPlay SAP, kbsync и сборщик IPA/SINF).',
    bridgingHeaderH
  ),
  makeFile(
    'Sources/Bridge/NativeStoreEngine.swift',
    'SideStore Anisette и нативный SAP',
    'swift',
    'Чистый Swift 5.9/Xcode 16 мост для NativeSAPGuest, NativeKBSyncGenerator, NativePackage (WafflePrepareIPA) и потокового CDNDownload.',
    nativeStoreEngineSwift
  ),
  makeFile(
    'Sources/Models/VaultModels.swift',
    'Модели и контроллер',
    'swift',
    'Модели статусов удаления, парсер форматов .txt из IPA_Downloader (включая привязку версий к iOS | 15-16=VersionID), извлечение иконок и MinOS из plist.',
    vaultModelsSwift
  ),
  makeFile(
    'Sources/ViewModels/VaultController.swift',
    'Модели и контроллер',
    'swift',
    'Главный контроллер: проверка списков .txt на удаление, загрузка иконок, синхронизация с GitHub, SideStore Anisette failover, вход Apple ID + 2FA и выгрузка IPA.',
    vaultControllerSwift
  ),
  makeFile(
    'Sources/IPAVaultApp.swift',
    'Интерфейс Liquid Glass (SwiftUI)',
    'swift',
    'Точка входа нативного SwiftUI-приложения без сторонних UI-пакетов.',
    appEntrySwift
  ),
  makeFile(
    'Sources/Views/LiquidGlassStyle.swift',
    'Интерфейс Liquid Glass (SwiftUI)',
    'swift',
    'Дизайн-система Liquid Glass для Xcode 16 / iOS 16.4+: полупрозрачные стеклянные карточки с зеркальной гранью, ambient-фон, чипы и кэшируемые иконки AppIconView.',
    liquidGlassStyleSwift
  ),
  makeFile(
    'Sources/Views/ContentView.swift',
    'Интерфейс Liquid Glass (SwiftUI)',
    'swift',
    'Корневая панель с 5 вкладками: Популярные (.txt), Удалённые, Поиск, Файлы IPA и Аккаунт.',
    contentViewSwift
  ),
  makeFile(
    'Sources/Views/PopularAppsView.swift',
    'Интерфейс Liquid Glass (SwiftUI)',
    'swift',
    'Отдельное меню популярных и .txt приложений: статистика удалённых/RU/Store, фильтры, иконки, импорт и редактор AppsListCustom.txt, режим версий по iOS.',
    popularAppsViewSwift
  ),
  makeFile(
    'Sources/Views/DeletedExtractorView.swift',
    'Интерфейс Liquid Glass (SwiftUI)',
    'swift',
    'Прямой поиск удалённых приложений по App ID в стиле Liquid Glass с иконкой, проверкой статуса ID, списком исторических версий и экспортом IPA.',
    deletedExtractorViewSwift
  ),
  makeFile(
    'Sources/Views/CatalogSearchView.swift',
    'Интерфейс Liquid Glass (SwiftUI)',
    'swift',
    'Поиск в App Store (витрины RU и US) в стиле Liquid Glass с иконками, версиями iOS и переносом в 1 нажатие.',
    catalogSearchViewSwift
  ),
  makeFile(
    'Sources/Views/DownloadsLibraryView.swift',
    'Интерфейс Liquid Glass (SwiftUI)',
    'swift',
    'Библиотека готовых IPA в стиле Liquid Glass с иконками приложений, Min iOS, размером и ShareLink-экспортом.',
    downloadsLibraryViewSwift
  ),
  makeFile(
    'Sources/Views/AccountAnisetteView.swift',
    'Интерфейс Liquid Glass (SwiftUI)',
    'swift',
    'Карточки Liquid Glass для SideStore Anisette, входа Apple ID + 2FA и журнала диагностики.',
    accountAnisetteViewSwift
  ),
];

export const TOTAL_LINES = IOS_PROJECT_FILES.reduce((acc, f) => acc + f.lines, 0);
export const TOTAL_BYTES = IOS_PROJECT_FILES.reduce((acc, f) => acc + f.bytes, 0);
