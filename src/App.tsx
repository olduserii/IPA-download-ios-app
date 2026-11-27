import { useMemo, useState } from 'react';
import JSZip from 'jszip';
import {
  Check,
  Copy,
  Download,
  FileCode2,
  FileText,
  FolderOpen,
  Search,
} from 'lucide-react';
import {
  IOS_PROJECT_FILES,
  ProjectFile,
  TOTAL_BYTES,
  TOTAL_LINES,
} from './projectFiles';

type ActiveSection = 'files' | 'guide' | 'architecture';

function formatBytes(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  return `${(bytes / 1024).toFixed(1)} KB`;
}

const GIT_PUSH_SNIPPET = `unzip IPAVault-SideStoreAnisette.zip -d IPAVault
cd IPAVault
git init -b main
git add .
git commit -m "IPAVault: SideStore Anisette + native ipatool + deleted apps"
git remote add origin https://github.com/ВАШ_ЛОГИН/IPAVault.git
git push -u origin main --force`;

export default function App() {
  const [section, setSection] = useState<ActiveSection>('files');
  const [selectedPath, setSelectedPath] = useState<string>(IOS_PROJECT_FILES[0].path);
  const [searchQuery, setSearchQuery] = useState('');
  const [copiedKey, setCopiedKey] = useState<string | null>(null);
  const [isZipping, setIsZipping] = useState(false);

  const selectedFile: ProjectFile = useMemo(
    () => IOS_PROJECT_FILES.find((f) => f.path === selectedPath) ?? IOS_PROJECT_FILES[0],
    [selectedPath]
  );

  const filteredFiles = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return IOS_PROJECT_FILES;
    return IOS_PROJECT_FILES.filter(
      (f) =>
        f.path.toLowerCase().includes(q) ||
        f.summary.toLowerCase().includes(q) ||
        f.group.toLowerCase().includes(q)
    );
  }, [searchQuery]);

  const groupedFiles = useMemo(() => {
    const groups = new Map<string, ProjectFile[]>();
    for (const file of filteredFiles) {
      const existing = groups.get(file.group) ?? [];
      existing.push(file);
      groups.set(file.group, existing);
    }
    return Array.from(groups.entries());
  }, [filteredFiles]);

  const handleCopy = async (text: string, key: string) => {
    try {
      await navigator.clipboard.writeText(text);
      setCopiedKey(key);
      window.setTimeout(() => {
        setCopiedKey((prev) => (prev === key ? null : prev));
      }, 1800);
    } catch {
      const textarea = document.createElement('textarea');
      textarea.value = text;
      textarea.style.position = 'fixed';
      textarea.style.opacity = '0';
      document.body.appendChild(textarea);
      textarea.select();
      document.execCommand('copy');
      document.body.removeChild(textarea);
      setCopiedKey(key);
      window.setTimeout(() => {
        setCopiedKey((prev) => (prev === key ? null : prev));
      }, 1800);
    }
  };

  const handleDownloadSingleFile = (file: ProjectFile) => {
    const blob = new Blob([file.content], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = file.path.split('/').pop() ?? 'file.txt';
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
    URL.revokeObjectURL(url);
  };

  const handleDownloadZip = async () => {
    if (isZipping) return;
    setIsZipping(true);
    try {
      const zip = new JSZip();
      for (const file of IOS_PROJECT_FILES) {
        zip.file(file.path, file.content);
      }
      const blob = await zip.generateAsync({ type: 'blob' });
      const url = URL.createObjectURL(blob);
      const link = document.createElement('a');
      link.href = url;
      link.download = 'IPAVault-SideStoreAnisette.zip';
      document.body.appendChild(link);
      link.click();
      document.body.removeChild(link);
      URL.revokeObjectURL(url);
    } finally {
      setIsZipping(false);
    }
  };

  const codeLines = useMemo(() => selectedFile.content.split('\n'), [selectedFile]);

  return (
    <div className="min-h-screen flex flex-col bg-zinc-50 text-zinc-950">
      {/* Top Bar Contract: 3 zones separated by gap-8 */}
      <header className="sticky top-0 z-20 bg-white/95 backdrop-blur border-b border-zinc-200">
        <div className="max-w-[1440px] mx-auto px-6 h-16 flex items-center justify-between gap-8">
          <a
            href="#top"
            onClick={(e) => {
              e.preventDefault();
              setSection('files');
            }}
            className="text-lg font-bold tracking-tight text-zinc-950 whitespace-nowrap shrink-0"
          >
            IPAVault
          </a>

          <nav className="flex items-center gap-6 overflow-x-auto" aria-label="Разделы">
            <button
              type="button"
              onClick={() => setSection('files')}
              className={`py-5 text-sm font-medium border-b-2 transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                section === 'files'
                  ? 'border-blue-600 text-zinc-950'
                  : 'border-transparent text-zinc-500 hover:text-zinc-900'
              }`}
            >
              Файлы проекта
            </button>
            <button
              type="button"
              onClick={() => setSection('guide')}
              className={`py-5 text-sm font-medium border-b-2 transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                section === 'guide'
                  ? 'border-blue-600 text-zinc-950'
                  : 'border-transparent text-zinc-500 hover:text-zinc-900'
              }`}
            >
              Инструкция сборки
            </button>
            <button
              type="button"
              onClick={() => setSection('architecture')}
              className={`py-5 text-sm font-medium border-b-2 transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                section === 'architecture'
                  ? 'border-blue-600 text-zinc-950'
                  : 'border-transparent text-zinc-500 hover:text-zinc-900'
              }`}
            >
              Архитектура
            </button>
          </nav>

          <div className="shrink-0">
            <button
              type="button"
              onClick={handleDownloadZip}
              disabled={isZipping}
              className="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 active:bg-blue-800 disabled:opacity-60 transition-colors whitespace-nowrap shrink-0 cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-600"
            >
              <Download className="w-4 h-4 shrink-0" aria-hidden="true" />
              <span>{isZipping ? 'Упаковка…' : 'Скачать ZIP'}</span>
            </button>
          </div>
        </div>
      </header>

      {/* Main Content */}
      <main id="top" className="flex-1 max-w-[1440px] w-full mx-auto px-6 py-8">
        <section className="pb-6 mb-8 border-b border-zinc-200 flex flex-col lg:flex-row lg:items-end lg:justify-between gap-4">
          <div className="space-y-2 max-w-3xl">
            <h1 className="text-2xl sm:text-3xl font-bold tracking-tight text-zinc-950 text-balance">
              IPAVault v3.1: Liquid Glass, меню популярных .txt и SideStore Anisette
            </h1>
            <p className="text-sm sm:text-base text-zinc-600 leading-relaxed">
              Нативный SwiftUI-проект в стиле <strong>Liquid Glass</strong> с иконками приложений, встроенным списком <strong>714 популярных приложений</strong> из обновления <code className="font-mono text-zinc-900">kda2495/IPA_Downloader</code> (<code className="font-mono text-zinc-900">AppsList.txt</code> + <code className="font-mono text-zinc-900">AppsListCustom.txt</code> с версиями под iOS), автопроверкой удаления в RU/US и надёжным входом <strong>SideStore Anisette + FairPlay SAP</strong> (0 внешних SPM, сборка на <code className="font-mono text-zinc-900">macos-15</code>).
            </p>
          </div>

          <div className="flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-zinc-500 font-mono tabular-nums shrink-0">
            <span>iOS 16.4+</span>
            <span aria-hidden="true">·</span>
            <span>macos-15 / Xcode 16</span>
            <span aria-hidden="true">·</span>
            <span>0 внешних SPM</span>
            <span aria-hidden="true">·</span>
            <span>{IOS_PROJECT_FILES.length} файлов</span>
            <span aria-hidden="true">·</span>
            <span>{TOTAL_LINES} строк</span>
            <span aria-hidden="true">·</span>
            <span>{formatBytes(TOTAL_BYTES)}</span>
          </div>
        </section>

        {section === 'files' && (
          <section className="grid grid-cols-1 lg:grid-cols-[305px_minmax(0,1fr)] gap-6 items-start">
            <aside className="bg-white border border-zinc-200 rounded-xl overflow-hidden">
              <div className="p-3 border-b border-zinc-200">
                <label className="relative block">
                  <Search
                    className="w-4 h-4 text-zinc-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none"
                    aria-hidden="true"
                  />
                  <input
                    type="search"
                    value={searchQuery}
                    onChange={(e) => setSearchQuery(e.target.value)}
                    placeholder="Фильтр файлов…"
                    aria-label="Фильтр файлов проекта"
                    className="w-full pl-9 pr-3 py-2 text-sm bg-zinc-50 border border-zinc-200 rounded-lg text-zinc-900 placeholder:text-zinc-400 focus:outline-none focus:border-blue-600 focus:bg-white transition-colors"
                  />
                </label>
              </div>

              <div className="divide-y divide-zinc-100 max-h-[680px] overflow-y-auto">
                {groupedFiles.length === 0 ? (
                  <div className="p-6 text-sm text-zinc-500 text-center">
                    Файлы по запросу не найдены.
                  </div>
                ) : (
                  groupedFiles.map(([groupName, files]) => (
                    <div key={groupName} className="p-2">
                      <div className="px-2.5 py-1.5 text-xs font-medium text-zinc-500 flex items-center gap-1.5">
                        <FolderOpen className="w-3.5 h-3.5 text-zinc-400 shrink-0" aria-hidden="true" />
                        <span className="truncate">{groupName}</span>
                      </div>
                      <ul className="space-y-0.5 mt-0.5">
                        {files.map((file) => {
                          const active = file.path === selectedFile.path;
                          const shortName = file.path.split('/').pop() ?? file.path;
                          return (
                            <li key={file.path}>
                              <button
                                type="button"
                                onClick={() => setSelectedPath(file.path)}
                                className={`w-full text-left px-2.5 py-2 rounded-lg text-sm flex items-center justify-between gap-2 transition-colors cursor-pointer ${
                                  active
                                    ? 'bg-blue-50 text-blue-700 font-medium'
                                    : 'text-zinc-700 hover:bg-zinc-100 hover:text-zinc-950'
                                }`}
                              >
                                <span className="flex items-center gap-2 min-w-0">
                                  {file.language === 'swift' || file.language === 'python' || file.language === 'c' ? (
                                    <FileCode2
                                      className={`w-4 h-4 shrink-0 ${
                                        active ? 'text-blue-600' : 'text-zinc-400'
                                      }`}
                                      aria-hidden="true"
                                    />
                                  ) : (
                                    <FileText
                                      className={`w-4 h-4 shrink-0 ${
                                        active ? 'text-blue-600' : 'text-zinc-400'
                                      }`}
                                      aria-hidden="true"
                                    />
                                  )}
                                  <span className="truncate font-mono text-xs">{shortName}</span>
                                </span>
                                <span className="text-[11px] font-mono tabular-nums text-zinc-400 shrink-0">
                                  {file.lines}
                                </span>
                              </button>
                            </li>
                          );
                        })}
                      </ul>
                    </div>
                  ))
                )}
              </div>
            </aside>

            <div className="bg-white border border-zinc-200 rounded-xl overflow-hidden min-w-0">
              <div className="px-5 py-4 border-b border-zinc-200 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                <div className="min-w-0 space-y-1">
                  <div className="font-mono text-sm font-medium text-zinc-950 truncate">
                    {selectedFile.path}
                  </div>
                  <p className="text-xs text-zinc-500 leading-relaxed">
                    {selectedFile.summary}
                  </p>
                </div>

                <div className="flex items-center gap-2 shrink-0">
                  <button
                    type="button"
                    onClick={() => handleCopy(selectedFile.content, selectedFile.path)}
                    className="inline-flex items-center gap-1.5 px-3 py-2 text-xs font-medium text-zinc-700 bg-zinc-100 hover:bg-zinc-200 rounded-lg transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                  >
                    {copiedKey === selectedFile.path ? (
                      <>
                        <Check className="w-3.5 h-3.5 text-emerald-600" aria-hidden="true" />
                        <span>Скопировано</span>
                      </>
                    ) : (
                      <>
                        <Copy className="w-3.5 h-3.5" aria-hidden="true" />
                        <span>Копировать</span>
                      </>
                    )}
                  </button>
                  <button
                    type="button"
                    onClick={() => handleDownloadSingleFile(selectedFile)}
                    className="inline-flex items-center gap-1.5 px-3 py-2 text-xs font-medium text-zinc-700 border border-zinc-200 hover:bg-zinc-50 rounded-lg transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                  >
                    <Download className="w-3.5 h-3.5" aria-hidden="true" />
                    <span>Скачать файл</span>
                  </button>
                </div>
              </div>

              <div className="overflow-x-auto max-h-[680px] overflow-y-auto bg-zinc-950 text-zinc-100">
                <table className="w-full border-collapse text-xs font-mono leading-relaxed">
                  <tbody>
                    {codeLines.map((line, idx) => (
                      <tr key={idx} className="hover:bg-zinc-900/70">
                        <td className="select-none text-right pr-4 pl-4 py-0.5 text-zinc-500 tabular-nums w-12 align-top border-r border-zinc-800/80">
                          {idx + 1}
                        </td>
                        <td className="pl-4 pr-6 py-0.5 whitespace-pre text-zinc-100">
                          {line || ' '}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </section>
        )}

        {section === 'guide' && (
          <section className="max-w-4xl space-y-10">
            <div className="bg-white border border-zinc-200 rounded-xl p-6 sm:p-8 space-y-8">
              <div className="space-y-1">
                <h2 className="text-xl font-bold text-zinc-950">
                  Сборка IPAVault на стандартном macos-15 (Xcode 16)
                </h2>
                <p className="text-sm text-zinc-600">
                  Проект не скачивает ни одного внешнего SPM-пакета — всё собирается локально из исходников с 100% предсказуемым результатом.
                </p>
              </div>

              <ol className="space-y-6 divide-y divide-zinc-100">
                <li className="pt-2 space-y-2">
                  <h3 className="text-base font-semibold text-zinc-950">
                    01. Синхронизируйте проект напрямую с GitHub (или скачайте ZIP)
                  </h3>
                  <p className="text-sm text-zinc-600 leading-relaxed">
                    Файл <code className="text-zinc-900 bg-zinc-100 px-1.5 py-0.5 rounded">.github/workflows/build-ipa.yml</code> уже лежит прямо в корне проекта — при прямой синхронизации с GitHub workflow запускается сам, автоматически находит <code className="text-zinc-900 bg-zinc-100 px-1.5 py-0.5 rounded">src/ios-project</code> и сам подтягивает свежий <code className="text-zinc-900 bg-zinc-100 px-1.5 py-0.5 rounded">AppsList.txt</code>, <code className="text-zinc-900 bg-zinc-100 px-1.5 py-0.5 rounded">MapleSyrup</code> и нативные скрипты. Также доступен архив со всеми {IOS_PROJECT_FILES.length} файлами по кнопке «Скачать ZIP».
                  </p>
                </li>

                <li className="pt-6 space-y-3">
                  <h3 className="text-base font-semibold text-zinc-950">
                    02. Загрузите файлы в репозиторий GitHub (ветка main)
                  </h3>
                  <div className="bg-zinc-950 text-zinc-100 rounded-lg overflow-hidden">
                    <div className="px-4 py-2 border-b border-zinc-800 flex items-center justify-between">
                      <span className="text-xs font-mono text-zinc-400">Терминал / Git Bash</span>
                      <button
                        type="button"
                        onClick={() => handleCopy(GIT_PUSH_SNIPPET, 'git-push')}
                        className="inline-flex items-center gap-1.5 text-xs text-zinc-300 hover:text-white cursor-pointer"
                      >
                        {copiedKey === 'git-push' ? (
                          <>
                            <Check className="w-3.5 h-3.5 text-emerald-400" aria-hidden="true" />
                            <span>Скопировано</span>
                          </>
                        ) : (
                          <>
                            <Copy className="w-3.5 h-3.5" aria-hidden="true" />
                            <span>Копировать</span>
                          </>
                        )}
                      </button>
                    </div>
                    <pre className="p-4 text-xs font-mono overflow-x-auto leading-relaxed">
                      {GIT_PUSH_SNIPPET}
                    </pre>
                  </div>
                </li>

                <li className="pt-6 space-y-2">
                  <h3 className="text-base font-semibold text-zinc-950">
                    03. Скачайте готовый неподписанный IPA из Actions
                  </h3>
                  <p className="text-sm text-zinc-600 leading-relaxed">
                    Откройте <strong>Actions → Build IPAVault (Liquid Glass + SideStore Anisette + IPA_Downloader Lists)</strong>. Через 4–6 минут в разделе <strong>Artifacts</strong> появится <strong>IPAVault-SideStoreAnisette-unsigned-ipa</strong> с готовой Liquid Glass иконкой и встроенным <code className="text-zinc-900 bg-zinc-100 px-1.5 py-0.5 rounded">AppsList.txt</code>.
                  </p>
                </li>

                <li className="pt-6 space-y-2">
                  <h3 className="text-base font-semibold text-zinc-950">
                    04. Проверьте популярные приложения, Anisette и выгрузите IPA
                  </h3>
                  <p className="text-sm text-zinc-600 leading-relaxed">
                    На вкладке <strong>Популярные</strong> сразу доступен список из 714 приложений с иконками и пакетной проверкой статуса (Удалено / Нет в RU / В App Store), а также импорт своего <code className="text-zinc-900 bg-zinc-100 px-1.5 py-0.5 rounded">.txt</code> с привязкой версий к iOS. Войдите в Apple ID на вкладке <strong>Аккаунт</strong> (SideStore Anisette + 2FA) и нажмите на любое приложение — откроются все исторические версии для скачивания.
                  </p>
                </li>
              </ol>
            </div>
          </section>
        )}

        {section === 'architecture' && (
          <section className="max-w-5xl space-y-8">
            <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              <div className="bg-white border border-zinc-200 rounded-xl p-6 space-y-2">
                <h2 className="text-base font-semibold text-zinc-950">
                  01. Меню популярных и .txt + проверка удаления
                </h2>
                <p className="text-sm text-zinc-600 leading-relaxed">
                  Модуль <code className="font-mono text-xs text-zinc-900">AppCatalogService.swift</code> встраивает <code className="font-mono text-xs text-zinc-900">AppsList.txt</code> (714 приложений из <code className="font-mono text-xs text-zinc-900">kda2495/IPA_Downloader</code>), синхронизирует обновления с GitHub, поддерживает пользовательский <code className="font-mono text-xs text-zinc-900">.txt</code> (включая новый синтаксис <code className="font-mono text-xs text-zinc-900">| 15-16=VersionID</code>) и пачками по 80 ID проверяет статус в RU и US App Store с кэшированием иконок.
                </p>
              </div>

              <div className="bg-white border border-zinc-200 rounded-xl p-6 space-y-2">
                <h2 className="text-base font-semibold text-zinc-950">
                  02. Интерфейс Liquid Glass и иконки (Xcode 16)
                </h2>
                <p className="text-sm text-zinc-600 leading-relaxed">
                  Дизайн-система <code className="font-mono text-xs text-zinc-900">LiquidGlassStyle.swift</code> реализует многослойное матовое стекло с зеркальными бликами, ambient-градиентами и быстрым кэшем иконок <code className="font-mono text-xs text-zinc-900">AppIconView</code> (включая извлечение иконок из Apple <code className="font-mono text-xs text-zinc-900">metadata</code> plist для удалённых приложений) без несовместимых SDK-символов Xcode 26.
                </p>
              </div>

              <div className="bg-white border border-zinc-200 rounded-xl p-6 space-y-2">
                <h2 className="text-base font-semibold text-zinc-950">
                  03. SideStore Anisette + FairPlay SAP (0 внешних SPM)
                </h2>
                <p className="text-sm text-zinc-600 leading-relaxed">
                  <code className="font-mono text-xs text-zinc-900">SideStoreAnisette.swift</code> автоматически перебирает официальные серверы <code className="font-mono text-xs text-zinc-900">SideStore/anisette-servers</code> и передаёт <code className="font-mono text-xs text-zinc-900">X-Apple-AMD</code> / <code className="font-mono text-xs text-zinc-900">X-Apple-AMD-M</code> вместе с нативной подписью <code className="font-mono text-xs text-zinc-900">libunicorn.a</code> + <code className="font-mono text-xs text-zinc-900">libWaffleSAP.a</code> + локальный <code className="font-mono text-xs text-zinc-900">MapleSAP</code>.
                </p>
              </div>

              <div className="bg-white border border-zinc-200 rounded-xl p-6 space-y-2">
                <h2 className="text-base font-semibold text-zinc-950">
                  04. 4-ступенчатый каскад удалённых IPA и экспорт
                </h2>
                <p className="text-sm text-zinc-600 leading-relaxed">
                  <code className="font-mono text-xs text-zinc-900">StoreSession.inspectDeleted(appID:)</code> проходит <code className="font-mono text-xs text-zinc-900">ent/download (kbsync) → p&#123;pod&#125;-buy volumeStoreDownloadProduct → redownloadProduct → updateProduct</code>, собирает IPA с <code className="font-mono text-xs text-zinc-900">SINF</code> + <code className="font-mono text-xs text-zinc-900">iTunesMetadata.plist</code> и сохраняет в <code className="font-mono text-xs text-zinc-900">Documents/Downloads</code> для экспорта через Share Sheet.
                </p>
              </div>
            </div>
          </section>
        )}
      </main>
    </div>
  );
}
