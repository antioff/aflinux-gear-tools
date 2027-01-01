# gear-репозитории пакетов AltLinux

Правила:

- для каждого собираемого нами rpm свой git-репозиторий gear здесь,
  `~/aflinux/git/RPM/<пакет>`, по стандартам ALT: `.gear/rules`,
  spec с `%changelog`, тег `<Version>-<Release>` на каждую выложенную сборку
  (`gear-create-tag`);
- в каждом репозитории README.md с подробной инструкцией по обновлению
  пакета (gear, теги, сборка, выкладка);
- в том же файле, сразу после вступления, раздел «Описание программы» о самой
  программе (состав в разделе [«Описание программы» в
  README](#описание-программы-в-readme)). В клонах gear ALT и форках, где
  README.md принадлежит upstream, всё наше пишется в README-AFALINA.md;
- всегда использовать системные пакеты ветки вместо встроенных в
  программы библиотек, где это возможно, и проверять это при каждом
  обновлении пакета или ветки ALT; в README каждого пакета раздел «Что
  встроено и почему» (что заменено, что осталось и по какой причине);
- правило по умолчанию для каждого пакета, нового и обновляемого:
  1. упаковать самим, в своём gear-репозитории;
  2. проверить каждую встроенную библиотеку. Сначала посмотреть
     [SYSTEM-LIBS.md](SYSTEM-LIBS.md): там записано, что уже проверено и почему не
     подошло. Soname и все функции, которые берёт программа, есть в библиотеке
     p11 -> заменить (сборка с системной или ссылка), нет -> оставить и записать
     причину в SYSTEM-LIBS.md. Библиотеки нет в p11 -> свой git здесь, один на все
     пакеты. В p11 старее -> свой git, только если обновление через
     `apt-get dist-upgrade` ничего не ломает (кому она нужна:
     `./who-needs.sh ИМЯ`);
  3. сравнить с рецептом epm (`/etc/eepm/play.d`, `repack.d`, `pack.d`) и
     взять из него лучшее;
  4. поставить пакет в чистый chroot p11 (`hsh --initroot-only`,
     `hsh-install`) и запустить программу. Зависимость по пути на
     библиотеку (`/usr/lib64/libX.so.N`) apt p11 может не разрешить: нужны имена
     пакетов, а путь убирает `%filter_from_requires`;
- имена команд: программа с окном запускается командой с именем пакета
  (`wizardprog`), её консольная версия командой с окончанием `-cli`
  (`wizardprog-cli`). Имя, которое дали авторы (`minipro`, `freecadcmd`),
  остаётся рядом ссылкой, если на него опираются чужие скрипты и описания;
- обновление исходников по возможности автоматически: `./update-sources.sh`
  в корне каждого репозитория (ключ `-c`: ещё коммит, тег, сборка и
  выкладка), а в README раздел ручного обновления;
- сборка только в hasher `~/hasher_p11`;
- все rpm хранятся в `~/aflinux/repo/x86_64/RPMS.aflinux`, src.rpm в
  `~/aflinux/repo/srpm`; сборка образа берёт пакеты оттуда.

## «Описание программы» в README

Раздел обязателен для каждого пакета, образец: `usbhasp/README.md`. Подразделы
всегда одни и те же и в этом порядке:

| Подраздел | Что писать |
|---|---|
| Что это и для чего | простыми словами: задача программы, когда она нужна, из каких частей состоит |
| Установка | команда apt, дополнительные пакеты, группы пользователя |
| Настройка | файлы настроек, службы, порты, главные параметры и значения по умолчанию |
| Как пользоваться | порядок работы по шагам |
| Примеры | готовые команды для обычных задач |
| Быстрые команды | таблица или блок: проверить, запустить, посмотреть журнал, перезапустить |
| Что проверено | что сверено с пакетом или запущено, а что не проверялось |

Правила:

- команды, ключи, пути, порты и службы брать из пакета (`rpm -qpl`, `--help`,
  man, юниты, исходник), а не по памяти; непроверенное так и отмечать;
- команды без `su` и `sudo`, вместо этого пометка «от root»;
- опасные команды (стирание, прошивка, сброс) помечать до команды;
- никаких паролей, ключей, лицензий, имён и внутренних адресов: вместо них
  `ПАРОЛЬ`, `IP`, `СЕРВЕР`. Часть зеркал публичные;
- уже описанное ниже в том же README не повторять, а дать ссылку;
- при новой версии программы проверить, что раздел ей соответствует.

## Общий скрипт

```bash
~/aflinux/git/RPM/build-gear.sh <пакет> [ветка]
```

Собирает закоммиченное состояние `<пакет>` через `gear --hasher` в
`~/hasher_<ветка>` (по умолчанию p11), кладёт новые rpm и src.rpm в
`~/aflinux/repo` (убирая прежние версии тех же пакетов) и
пересобирает индексы `genbasedir`. `COMMIT=1` собирает незакоммиченные
правки (gear --commit), только для проб.

Если в пакете есть `fetch-sources.sh`, перед сборкой он докачивает
недостающие большие исходники (клон с GitHub без них). В конце сборки
`push-github.sh <пакет>` пушит ветки и теги в remote `github`.

Несколько пакетов из одного репозитория: файл `.gear/variants` (строки
`ИМЯ ПЕРЕМЕННАЯ=ЗНАЧЕНИЕ [APT]`, specsubst). Тогда `build-gear.sh` для
каждого варианта ставит на HEAD тег `ИМЯ-<Version>-<Release>`
(`gear-create-tag -s`) и собирает его; APT: имя `~/apt/apt.conf.<APT>.x86_64`
(например `p11-pgpro`: p11 + репозиторий Postgres Pro 1C 18).
`VARIANTS="имя ..."` собирает только эти варианты. Так устроены
`pgbalancer`, `pgraft`, `pgpool-II-postgrespro`.

Номер пары пользователей hasher: `HSH_NUMBER` (по умолчанию 0, каталог
`~/hasher_p11`; 1: `~/hasher_p11_1`). hsh всегда получает `--number`: без
него при двух парах он выбирает пару случайно.

`update-alt-fork.sh` (вызывается из `update-sources.sh` клонов gear ALT):
вливает новый тег ALT в ветку `afalina`, переносит наши правки spec,
ставит Release `<релиз ALT>.afalina1`, changelog, коммит и тег.

## Зеркало на GitHub

Каждый gear-репозиторий дублируется на GitHub
отдельным репозиторием с тем же именем, remote `github`,
туда идут все ветки и теги. Приватными сделаны только те, что нельзя
выкладывать публично; остальные публичные:

| Репозиторий | Видимость | Почему |
|---|---|---|
| `alterator-browser-qt6` | публичный | форк gear ALT под GPL |
| `installer-alterator-pkg` | публичный | форк gear ALT под GPL |
| `onlyoffice-desktopeditors` | публичный | AGPL; только упаковка, без официального rpm (291 МБ, предел GitHub 100 МБ) |
| `aflinux-gear-tools` | публичный | этот каталог: build-gear.sh, update-alt-fork.sh, push-github.sh, README |
| `ipmiview` | приватный | закрытая программа Supermicro (ключи и шрифт вендора внутри) |
| `aflinux-storage-tools` | приватный | arcconf, isdct, sst: закрытые лицензии Microchip, Intel, Solidigm |
| `virtualbox-extras` | приватный | Oracle Extension Pack под PUEL |
| `branding-aflinux` | приватный | внутренний брендинг AFALINA |
| `libusb_vhci` | публичный | библиотека под BSD-3-Clause |
| `usb-vhci` | публичный | форк gear ALT под GPL: модули ядра для 6.12 и 6.18 |
| `pgsql-1c-init` | публичный | свой скрипт под GPL |
| `rustdesk-server` | публичный | форк gear ALT под AGPL |
| `vcpkg` | публичный | форк gear ALT под MIT |
| `rustdesk` | публичный | AGPL; без официального rpm (больше 100 МБ не нужен в зеркале, докачивается) |
| `haspd` | приватный | драйвер HASP Etersoft с закрытыми бинарниками Aladdin/SafeNet |
| `usbhasp` | приватный | эмулятор ключей защиты, лицензия не указана |
| `aflinux-admin-scripts` | приватный | внутренние скрипты администрирования |
| `1c-enterprise` | приватный | закрытая платформа 1С (дистрибутивы в git не хранятся) |
| `rustdesk-server-pro` | приватный | закрытый RustDesk Server Pro (архив релиза в зеркало не идёт) |
| `pgbalancer` | публичный | MIT; пул соединений PostgreSQL (pgElephant) |
| `pgraft` | публичный | MIT; расширение Raft для PostgreSQL (pgElephant) |
| `pgpool-II-postgrespro` | публичный | BSD; pgpool-II для postgresqlNN-1C и Postgres Pro 1C |
| `claude-desktop` | приватный | закрытый Claude Desktop (Anthropic); официальный .deb в зеркало не идёт |
| `kyocera-printer-drivers` | приватный | драйверы Kyocera: лицензия запрещает публикацию; rpm Kyocera в зеркало не идёт |
| `pantum-printer-drivers` | приватный | закрытые драйверы Pantum; rpm Pantum в зеркало не идёт |
| `hp-printer-plugin` | приватный | закрытый плагин HP к hplip; сам плагин в зеркало не идёт |
| `epson-printer-drivers` | публичный | свои PPD под GPL |
| `ghidra` | публичный | Apache-2.0; официальный архив (570 МБ) в зеркало не идёт, докачивается |
| `dpich` | публичный | Apache-2.0; проверка блокировок DPI |
| `librecad` | публичный | форк gear ALT под GPLv2 |
| `freecad` | публичный | LGPL-2.1; архив релиза (101 МБ) в зеркало не идёт, докачивается |
| `simulide` | публичный | форк исходников SimulIDE под AGPLv3 |
| `epanet` | публичный | MIT; расчёт сетей труб |
| `acronis` | публичный | MIT; образы дисков в формате .tib над untib, файлов Acronis внутри нет |
| `iodd-trim` | публичный | MIT; своя программа, файлов IODD внутри нет |
| `fix32-fw-editor` | приватный | внутри библиотека прошивок FIS и EC329 с судов (файлы изготовителя); решение Антона 01.01.2027 |
| `openmodelica` | публичный | AGPL-3.0; архивы исходников меньше 100 МБ, лежат в зеркале |
| `printer-firmware` | приватный | закрытые прошивки и программы Kyocera, HP, Pantum; официальные файлы в зеркало не идут |
| `wizardprog` | приватный | сейчас всё под GPL, но в истории (тег afalina2) закрытая программа WizardProg87 |
| `xprog-box` | приватный | закрытая программа ELDB XPROG |
| `sterh` | приватный | закрытая программа Sterh Chip Studio (Bond) |
| `owen-logic` | приватный | закрытая программа ОВЕН, лицензия запрещает распространение в сборниках |

Список приватных и их причины записаны и в `push-github.sh` (переменная
`PRIVATE`), по нему `push-github.sh -c` выбирает видимость при создании.

Пуш идёт сам в конце каждой `build-gear.sh <пакет>` (если у пакета есть
remote `github`; сбой сети сборку не портит, только предупреждение).
После коммита или тега без сборки и после правок в этом каталоге:

```bash
~/aflinux/git/RPM/push-github.sh <пакет>   # один пакет
~/aflinux/git/RPM/push-github.sh .         # aflinux-gear-tools (этот каталог)
~/aflinux/git/RPM/push-github.sh           # всё
```

Новый пакет: создать gear-репозиторий как обычно, с разделом «Описание
программы» в README, при необходимости
дописать его в `PRIVATE` в `push-github.sh` (если выкладывать нельзя), затем
`push-github.sh -c <пакет>` (нужен `gh`, вход `gh auth login`; без gh
создать пустой репозиторий на github.com руками и
`git remote add github git@github.com:antioff/<пакет>.git`).

Файлы больше 100 МБ: перечислить их в `<пакет>/.github-exclude`,
`push-github.sh` выложит копию истории без них
(`~/aflinux/git/github-filtered/<пакет>`), а `<пакет>/fetch-sources.sh`
должен уметь скачать их по версии из spec со сверкой sha256 (пример:
onlyoffice-desktopeditors); `build-gear.sh` вызывает его перед сборкой.

## Пакеты

| Пакет | Что это | Обновление исходников (`./update-sources.sh`) |
|---|---|---|
| `ipmiview` | Supermicro IPMIView на системной Java и stunnel | из архива Supermicro, скачанного руками в ~/Загрузки (прямой ссылки нет) |
| `aflinux-storage-tools` | Intel isdct, Solidigm sst, Adaptec arcconf в /opt | из архивов в ~/Загрузки (скачиваются руками), изменения по sha256 |
| `virtualbox-extras` | Oracle Extension Pack и Guest Additions ISO к virtualbox ветки | полностью сам: версия virtualbox в p11, скачивание, сверка SHA256SUMS |
| `alterator-browser-qt6` | клон gear ALT, ветка `afalina`: патч без анимации диалогов (README-AFALINA.md) | сам: новый тег ALT (p11, `-s` sisyphus) + перенос правки |
| `installer-alterator-pkg` | клон gear ALT, ветка `afalina`: ключ X-Alterator-RequiresAny в группах установщика (README-AFALINA.md) | сам: новый тег ALT (p11, `-s` sisyphus) + перенос правки |
| `onlyoffice-desktopeditors` | официальный rpm ONLYOFFICE, перепакованный под ALT | полностью сам: скачивание с сайта, версия, зависимости |
| `branding-aflinux` | брендинг AltLinux (картинки рисует `art/make-images.py`) | не нужно: исходники свои |
| `libusb_vhci` | библиотека для модуля usb-vhci (github voregnev), патч errno | сам: последний коммит upstream, проверка патчей |
| `usb-vhci` | клон gear ALT, ветка `afalina`: драйвер VHCI, правки под ядра 6.x, готовые модули `kernel-modules-usb-vhci-6.12/-6.18` | сам: версии ядер 6.12 и 6.18 в p11, пересборка под каждое новое ядро |
| `usbhasp` | эмулятор USB-ключей HASP (github warlomak) через USB/IP и штатный модуль vhci-hcd, служба; дампы ключей не входят. Прежний вариант на модуле usb-vhci: `usbhasp-vhci`, только ветка `vhci_version` | сам: последний коммит upstream |
| `haspd` | драйвер HASP Etersoft (src.rpm Etersoft как есть) | сам: новая версия на updates.etersoft.ru |
| `pgsql-1c-init` | первичная настройка PostgreSQL для 1С под память и диски машины | сам: новые postgresqlNN-1C в p11 (проверка руками, `-a`) |
| `aflinux-admin-scripts` | setup-bash, server-inventory, pve-change-vmid и др. | не нужно: скрипты свои (проверка синтаксиса, Release+1) |
| `rustdesk-server` | клон gear ALT, ветка `afalina`: свежий 1.1.16, HTTP через системный OpenSSL (README-AFALINA.md) | сам: релиз upstream, перенос на тег ALT |
| `rustdesk-server-pro` | официальный RustDesk Server Pro (вариант -nativetls), перепакован | полностью сам: последний релиз на GitHub |
| `rustdesk` | официальный rpm клиента RustDesk, перепакован, пока в Sisyphus старее сайта | полностью сам: релиз на сайте, сверка с Sisyphus |
| `vcpkg` | клон gear ALT, ветка `afalina`: свежий vcpkg для p11 | сам: новый тег ALT Sisyphus |
| `1c-enterprise` | платформа 1С:Предприятие 8 (rpm 1С перепакованы, зависимости из p11) | из архивов 1С в ~/Загрузки (скачиваются руками с releases.1c.ru), версия и зависимости сами |
| `pgbalancer` | балансировщик/пул PostgreSQL с REST API; варианты postgresql17, postgresql18, postgresql18-1C, postgrespro-1c-18 (`.gear/variants`) | сам: тег апстрима на GitHub |
| `pgraft` | расширение Raft для PostgreSQL (Go, vendor); те же 4 варианта | сам: тег апстрима на GitHub + go mod vendor |
| `pgpool-II-postgrespro` | pgpool-II для postgresql17-1C, postgresql18-1C, postgrespro-1c-18 (для обычных postgresqlNN есть пакеты p11) | сам: версия на pgpool.net |
| `claude-desktop` | официальный .deb Claude Desktop (Anthropic), перепакован под ALT (Epoch 100, системные Vulkan и virtiofsd) | полностью сам: подписанный apt-индекс Anthropic, сверка SHA256, зависимости |
| `kyocera-printer-drivers` | PPD и фильтры CUPS Kyocera (ECOSYS, TASKalfa, FS), сканирование через sane-airscan | сам: новый архив на сервере Kyocera |
| `pantum-printer-drivers` | PPD, фильтры CUPS и модули SANE Pantum (сборка производителя для ALT) | сам: поиск архива «ALT 64bit» на eu.pantum.com |
| `hp-printer-plugin` | закрытый плагин HP; версия равна hplip в p11, пересобирать при каждом обновлении hplip | сам: версия hplip в p11, проверка подписи; если сайт HP отказывает, файл из браузера |
| `epson-printer-drivers` | PPD матричных Epson LX-300, LX-350, LQ-300 | не нужно: исходники свои |
| `ghidra` | Ghidra (NSA): дизассемблер, декомпилятор, отладчик; официальная сборка на системных JDK 25 и библиотеках Java; на ISO не кладётся | полностью сам: релиз на GitHub, сверка SHA256, сравнение библиотек с p11 |
| `acronis` | образы дисков: снять в .tib, записать, копировать диск на диск, спасти через ddrescue, сделать машину VirtualBox, достать файлы из .tib и .tibx | сам: новый выпуск untib, `go mod vendor`; пакет для p8 i586 собирает `build-p8.sh` в репозитории пакета |
| `iodd-trim` | TRIM для SSD во внешних боксах iODD и других: окно и `iodd-trim-cli` | не нужно: исходники свои |
| `fix32-fw-editor` | FIX32-fw-editor: файлы настроек FIS (CM01) и программы EC329 (`.DNL`), правка, загрузка в устройства по COM, монитор, библиотека с судов; окно и `fix32-fw-editor-cli`; до 0.1 назывался `ec329-dnl` | не нужно: исходники свои |
| `dpich` | DPI-CH: проверка, что блокирует провайдер (DPI, DNS, «белые списки»); служба и таймер с отчётом JSON | полностью сам: новый тег upstream, `go mod vendor`, `node_modules` по package-lock.json |
| `printer-firmware` | прошивки принтеров, утилиты для них, инструкции на русском | сам: файлы Kyocera и Pantum; новые прошивки HP и дампы вручную |
| `wizardprog` | программа minipro (пакет wizardprog), клон gear ALT, ветка `afalina`: программаторы TL866A/CS и WizardProg-87i, 0.7.4 для p11, со своим окном `wizardprog` на PyQt6, консольная команда `wizardprog-cli` (README-AFALINA.md) | сам: новый тег ALT Sisyphus (`-s`) |
| `xprog-box` | ELDB XPROG 5.5.5 для программатора XPROG-box: программа Windows в Wine, порт через ftdi_sio | заморожен (решение Антона 2026-12-26): не проверять и не обновлять, только вручную или по его команде |
| `sterh` | Sterh Chip Studio 6.27 для программатора Стерх ST-007: программа Windows в Wine, USB через свою обёртку на libusb | не нужно: 6.27 последняя версия |
| `owen-logic` | OWEN Logic 3.4.380, среда программирования реле ОВЕН ПР: программа Windows в Wine. В образы ISO не включать (лицензия) |
| `librecad` | клон gear ALT, ветка `afalina`: LibreCAD 2.2.1.6 из Sisyphus для p11 (README-AFALINA.md) | сам: новый тег ALT Sisyphus |
| `freecad` | FreeCAD 26.3 из архива разработчиков (в p11 и Sisyphus 1.1.4), spec на основе ALT | полностью сам: релиз на GitHub, сверка SHA256, патчи, сравнение с Sisyphus |
| `simulide` | клон исходников SimulIDE 1.1.0-SR2 с исправлениями, ветка `afalina`, свой spec (README-AFALINA.md) | сам: новые коммиты ветки 1.1.0 на GitHub |
| `epanet` | клон исходников EPANET 2.3.5 (OpenWaterAnalytics), ветка `afalina`, свой spec (README-AFALINA.md): программа и библиотека | сам: новый тег upstream |
| `openmodelica` | OpenModelica 1.28.0 (Modelica, гидроудар) из архива разработчиков, свой spec на cmake и Qt 6 | полностью сам: релиз на GitHub, сверка SHA256, архивы без лишнего, крейты Rust |


Старые каталоги в `mkimage-profiles/afalina/` (diag-vendor, virtualbox-extras,
browser-qt6, ipmiview, onlyoffice) содержат только README со ссылкой сюда;
`afalina/branding-aflinux` и `afalina/branding-src` это ссылки на
`branding-aflinux/` здесь.

## Типовой цикл обновления любого пакета

```bash
cd ~/aflinux/git/RPM/<пакет>
# правки spec/исходников; Release +1 (или новая Version и Release alt1)
# изменились ключи, пути или настройки: поправить «Описание программы» в README
add_changelog -e "- что изменилось" <пакет>.spec
git add -A
gear-commit            # сообщение коммита из %changelog
gear-create-tag        # тег <Version>-<Release>
~/aflinux/git/RPM/build-gear.sh <пакет>
```

Первый килобайт spec должен быть только ASCII (rpmbuild ALT иначе отвечает
«не похож на файл спецификации»): в начале английская шапка, русские
комментарии ниже. В комментариях spec не писать знак процента.
