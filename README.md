# gear-репозитории пакетов AfLinux

Правила Антона (18.12.2026):

- для каждого собираемого нами rpm свой git-репозиторий gear здесь,
  `~/claude-desktop/git/RPM/<пакет>`, по стандартам ALT: `.gear/rules`,
  spec с `%changelog`, тег `<Version>-<Release>` на каждую выложенную сборку
  (`gear-create-tag`);
- в каждом репозитории README.md с подробной инструкцией по обновлению
  пакета (gear, теги, сборка, выкладка);
- всегда использовать системные пакеты ветки вместо встроенных в
  программы библиотек, где это возможно, и проверять это при каждом
  обновлении пакета или ветки ALT; в README каждого пакета раздел «Что
  встроено и почему» (что заменено, что осталось и по какой причине);
- обновление исходников по возможности автоматически: `./update-sources.sh`
  в корне каждого репозитория (ключ `-c`: ещё коммит, тег, сборка и
  выкладка), а в README раздел ручного обновления;
- сборка только в hasher `~/hasher_p11`;
- все rpm хранятся в `~/claude-desktop/repo/x86_64/RPMS.aflinux`, src.rpm в
  `~/claude-desktop/repo/srpm`; сборка образа берёт пакеты оттуда.

## Общий скрипт

```bash
~/claude-desktop/git/RPM/build-gear.sh <пакет> [ветка]
```

Собирает закоммиченное состояние `<пакет>` через `gear --hasher` в
`~/hasher_<ветка>` (по умолчанию p11), кладёт новые rpm и src.rpm в
`~/claude-desktop/repo` (убирая прежние версии тех же пакетов) и
пересобирает индексы `genbasedir`. `COMMIT=1` собирает незакоммиченные
правки (gear --commit), только для проб.

Если в пакете есть `fetch-sources.sh`, перед сборкой он докачивает
недостающие большие исходники (клон с GitHub без них). В конце сборки
`push-github.sh <пакет>` пушит ветки и теги в remote `github`.

`update-alt-fork.sh` (вызывается из `update-sources.sh` клонов gear ALT):
вливает новый тег ALT в ветку `afalina`, переносит наши правки spec,
ставит Release `<релиз ALT>.afalina1`, changelog, коммит и тег.

## Зеркало на GitHub

Решение Антона (18.12.2026): каждый gear-репозиторий дублируется на GitHub
(аккаунт antioff) отдельным репозиторием с тем же именем, remote `github`,
туда идут все ветки и теги. Приватными сделаны только те, что нельзя
выкладывать публично; остальные публичные:

| Репозиторий | Видимость | Почему |
|---|---|---|
| `alterator-browser-qt6` | публичный | форк gear ALT под GPL |
| `installer-alterator-pkg` | публичный | форк gear ALT под GPL |
| `onlyoffice-desktopeditors` | публичный | AGPL; только упаковка, без официального rpm (291 МБ, предел GitHub 100 МБ) |
| `aflinux-gear-tools` | публичный | этот каталог: build-gear.sh, update-alt-fork.sh, push-github.sh, README |
| `ipmiview` | приватный | закрытая программа Supermicro (ключи и шрифт вендора внутри) |
| `afalina-storage-tools` | приватный | arcconf, isdct, sst: закрытые лицензии Microchip, Intel, Solidigm |
| `afalina-virtualbox-extras` | приватный | Oracle Extension Pack под PUEL |
| `branding-aflinux` | приватный | внутренний брендинг AFALINA |

Список приватных и их причины записаны и в `push-github.sh` (переменная
`PRIVATE`), по нему `push-github.sh -c` выбирает видимость при создании.

Пуш идёт сам в конце каждой `build-gear.sh <пакет>` (если у пакета есть
remote `github`; сбой сети сборку не портит, только предупреждение).
После коммита или тега без сборки и после правок в этом каталоге:

```bash
~/claude-desktop/git/RPM/push-github.sh <пакет>   # один пакет
~/claude-desktop/git/RPM/push-github.sh .         # aflinux-gear-tools (этот каталог)
~/claude-desktop/git/RPM/push-github.sh           # всё
```

Новый пакет: создать gear-репозиторий как обычно, при необходимости
дописать его в `PRIVATE` в `push-github.sh` (если выкладывать нельзя), затем
`push-github.sh -c <пакет>` (нужен `gh`, вход `gh auth login`; без gh
создать пустой репозиторий на github.com руками и
`git remote add github git@github.com:antioff/<пакет>.git`).

Файлы больше 100 МБ: перечислить их в `<пакет>/.github-exclude`,
`push-github.sh` выложит копию истории без них
(`~/claude-desktop/git/github-filtered/<пакет>`), а `<пакет>/fetch-sources.sh`
должен уметь скачать их по версии из spec со сверкой sha256 (пример:
onlyoffice-desktopeditors); `build-gear.sh` вызывает его перед сборкой.

## Пакеты

| Пакет | Что это | Обновление исходников (`./update-sources.sh`) |
|---|---|---|
| `ipmiview` | Supermicro IPMIView на системной Java и stunnel | из архива Supermicro, скачанного руками в ~/Загрузки (прямой ссылки нет) |
| `afalina-storage-tools` | Intel isdct, Solidigm sst, Adaptec arcconf в /opt | из архивов в ~/Загрузки (скачиваются руками), изменения по sha256 |
| `afalina-virtualbox-extras` | Oracle Extension Pack и Guest Additions ISO к virtualbox ветки | полностью сам: версия virtualbox в p11, скачивание, сверка SHA256SUMS |
| `alterator-browser-qt6` | клон gear ALT, ветка `afalina`: патч без анимации диалогов (README-AFALINA.md) | сам: новый тег ALT (p11, `-s` sisyphus) + перенос правки |
| `installer-alterator-pkg` | клон gear ALT, ветка `afalina`: ключ X-Alterator-RequiresAny в группах установщика (README-AFALINA.md) | сам: новый тег ALT (p11, `-s` sisyphus) + перенос правки |
| `onlyoffice-desktopeditors` | официальный rpm ONLYOFFICE, перепакованный под ALT | полностью сам: скачивание с сайта, версия, зависимости |
| `branding-aflinux` | брендинг AfLinux (картинки рисует `art/make-images.py`) | не нужно: исходники свои |


Старые каталоги в `mkimage-profiles/afalina/` (diag-vendor, virtualbox-extras,
browser-qt6, ipmiview, onlyoffice) содержат только README со ссылкой сюда;
`afalina/branding-aflinux` и `afalina/branding-src` это ссылки на
`branding-aflinux/` здесь.

## Типовой цикл обновления любого пакета

```bash
cd ~/claude-desktop/git/RPM/<пакет>
# правки spec/исходников; Release +1 (или новая Version и Release alt1)
add_changelog -e "- что изменилось" <пакет>.spec
git add -A
gear-commit            # сообщение коммита из %changelog
gear-create-tag        # тег <Version>-<Release>
~/claude-desktop/git/RPM/build-gear.sh <пакет>
```

Первый килобайт spec должен быть только ASCII (rpmbuild ALT иначе отвечает
«не похож на файл спецификации»): в начале английская шапка, русские
комментарии ниже. В комментариях spec не писать знак процента.
