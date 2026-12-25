# Встроенные и системные библиотеки: что проверено и почему

Общий список по всем пакетам этого каталога. Нужен, чтобы не проверять одно и то
же заново. Перед проверкой библиотеки сначала смотреть сюда.

## Правила

1. Библиотека есть в p11 и подходит: берём её из p11, свой git не нужен.
2. В p11 её нет: свой gear-репозиторий здесь, один на все пакеты, с обычным
   именем пакета ALT (`libИМЯ<номер soname>`, `libИМЯ-devel`).
3. В p11 она есть, но старая: свой git, только если замена системной через
   `apt-get dist-upgrade` ничего не ломает. Кому она нужна, показывает
   `./who-needs.sh ПАКЕТ` (бинарные зависимости, BuildRequires, с ключом `-f`
   ещё поиск имени в файлах, для dlopen). Есть сомнение: оставить встроенной.
4. Не подошла: строка в таблицу ниже с датой, версией p11 и точной причиной
   (сообщение об ошибке, недостающая функция). В README пакета краткая причина и
   ссылка сюда.
5. Перепроверять, когда наступило условие из колонки «Когда проверить снова».

Пометка в колонке «Основание»: **проверено** значит, что собрано, запущено или
сверены функции; **по исходникам** значит, что вывод сделан по коду или версиям,
без пробной сборки.

## Взято из p11

| Библиотека | Пакет | Вместо чего | Основание, дата |
|---|---|---|---|
| libmongoose 7.24 | pgbalancer | встроенные mongoose.c/h | проверено 25.12.2026: REST API и запрос через балансировщик в p11 (варианты 17 и 18; 15 и 16 только собраны) |
| libmodbus 3.1.10 | qmodmaster, mbpoll | изменённая 3.1.4 | проверено 25.12.2026: TCP и монитор шины в окне, RTU тестом через псевдотерминал; настоящий RS-485 нет |
| zipios++ 0.1.5.9 | freecad | копия FreeCAD | проверено 25.12.2026: одинаковое чтение целых и обрезанных zip, отличия копии только для Windows и оформления кода. В `zipios++-devel` нет внутреннего `backbuffer.h`, spec берёт его из исходников FreeCAD |
| OpenAL 1.22.2 | 1c-enterprise | 1.24.3 | проверено 25.12.2026: `audio.so` загружается, устройство открывается, тонкий клиент запускается. Нет только необязательного ALC_SOFT_system_events (сообщение о смене звукового устройства) |
| libatomic, libopenjp2, tcmalloc, nghttp2, libpq | 1c-enterprise | копии 1С | проверено 22.12.2026, README пакета |
| zstd, HarfBuzz | uvtools | копии .NET | проверено 22.12.2026, README пакета |
| ZeroMQ 4.3.4, libffi, zlib, expat, minizip, Qwt 6.2.0 (Qt 6) | openmodelica | копии OpenModelica | проверено 25.12.2026: гидроудар, система отопления, окна OMEdit, OMNotebook, OMShell в чистой p11 |
| загрузчик Vulkan | lycheeslicer, claude-desktop | libvulkan.so.1 | проверено, README пакетов |

## Свой git

| Библиотека | Каталог | Кому нужна | Почему не p11 |
|---|---|---|---|
| libkdtree++ 0.7.5 | `libkdtree++` | freecad | в p11 0.7.0, в C++23 не компилируется: `allocator_type has no member named 'destroy'`. В p11 её берёт при сборке только freecad, другим программам не нужна, поэтому замена безопасна |
| libE57Format 3.3.0 | `libE57Format` | freecad | в p11 и Sisyphus нет |
| OndselSolver 1.0.1 | `libOndselSolver` | freecad | в p11 только внутри `freecad`, отдельного пакета нет |

## Осталось встроенным

| Библиотека | Пакет | У нас | В p11 | Почему системная не подошла | Основание, дата | Когда проверить снова |
|---|---|---|---|---|---|---|
| CEF | lycheeslicer | 156.0.31 | libcef156 156.0.15 | Все 243 функции есть, программа запускается, страницы загружаются, но интерфейс не стартует: `The JavaScript application could not start (cause: 'timeout')`. Со встроенной та же проверка доходит до сообщения программы о WebGL2 (на виртуальном экране нет видеокарты). Причина внутри закрытой программы не найдена | проверено 25.12.2026, Xvfb: с системной 4 запуска из 4 неудачные, со встроенной 5 из 5 удачные | в p11 вышла libcef156 156.0.31 или новее, либо новая версия Lychee |
| onnxruntime | lycheeslicer | 1.29.0 | нет | Пакет Sisyphus 1.29.0 в p11 не собрать: нет `libdnnl-devel`, `pkgconfig(libcpuinfo)`, `libsafeint-cpp-devel`, `cmake(date)`. Четыре новые библиотеки ради одной программы | проверено по индексу p11 25.12.2026, сборка не запускалась | onnxruntime появился в p11 или понадобился второму пакету |
| libSkiaSharp | uvtools | 3.119.4 | нет | Пакет Sisyphus 3.119.4 в p11 не собрать: нет `pkgconfig(dng-sdk)`, `pkgconfig(piex)`, `pkgconfig(wuffs)` | проверено 25.12.2026: `E: Невозможно найти пакет pkgconfig(dng-sdk)` | эти пакеты появились в p11 или понадобилась второму пакету |
| libstdc++, libgcc_s | lycheeslicer | GCC 14 | 13.2 | Нет `CXXABI_1.3.15` | проверено 20.12.2026 | в p11 GCC 14 |
| .NET 6 Desktop, .NET Framework 4.8 | owen-logic | 6.0.20, 4.8 | dotnet 8–11 для Linux, wine-mono 11.3 | Программа Windows: нужны WPF и Windows Forms. На Mono падает преобразователь проектов `.owl` (`CultureInfo.s_userDefaultCulture not found`) | проверено 25.12.2026 | новая версия OWEN Logic или Mono |
| Clipper2 | freecad | 2.0.1 | 1.5.4 | FreeCAD требует 2.0. Новая с тем же именем пакета убрала бы `libClipper2.so.1`, она нужна libmanifold3 и libpdf4qtlibcore1, при сборке ещё blender, manifold и pdf4qt | зависимости проверены 25.12.2026 | в p11 Clipper2 2.x |
| PyCXX | freecad | 7.1.11, изменена | 7.1.8 | Копия изменена: в `ExtensionOldType.hxx` добавлена обработка `__dict__`, в системной её нет. Своя версия заменила бы ту, с которой собирается pysvn | по исходникам 25.12.2026 | FreeCAD перешёл на чистую PyCXX |
| KDL | freecad | копия | есть | Ключ внешней библиотеки в CMake закомментирован | по исходникам 25.12.2026 | новая версия FreeCAD |
| SMESH, FastSignals | freecad | изменены | нет | Копии сильно изменены, ключа внешней библиотеки нет | по исходникам 25.12.2026 | новая версия FreeCAD |
| WildMagic4, lru-cache | freecad | копии | нет | Ключа внешней библиотеки нет, другим пакетам не нужны | по исходникам 25.12.2026 | новая версия FreeCAD |
| Clipper 6.4.2 (libarea) | freecad | с `use_xyz` | libpolyclipping | Системная собрана без `use_xyz`, другой ABI | по исходникам 25.12.2026 | не нужно |
| CMinpack | openmodelica | 1.3.11, изменена | 1.3.8 | У `hybrj_` в копии добавлен аргумент `userData`, в системной его нет: модель `Modelica.Fluid.Examples.HeatingSystem` падает в `libcminpack.so.1(hybrj_)`, хотя простые модели считаются | проверено 25.12.2026: собрано и запущено | OpenModelica перешла на обычную CMinpack |
| METIS | openmodelica | 5.1.0 | 5.1.0 | Версия та же, но расчётная библиотека на Rust собирается только со статической `libmetis.a`, в p11 есть лишь разделяемая | по исходникам 25.12.2026 | новая версия OpenModelica |
| MUMPS | openmodelica | 5.8.1 | 5.3.5 | Нужна статическая библиотека (Ipopt внутри расчётной библиотеки). В p11 только разделяемые, собранные с OpenBLAS, а OpenModelica берёт BLAS через FlexiBLAS: в одном процессе было бы две разные BLAS | по исходникам и зависимостям пакета 25.12.2026 | новая версия OpenModelica |
| Boehm GC | openmodelica | копия под именем `libomcgc` | 8.2.6 | Копия переименована и собрана с большой кучей (`large_config`), имя библиотеки записано в сборку моделей, ключа системной нет | по исходникам 25.12.2026 | новая версия OpenModelica |
| SUNDIALS, FMI Library, Ipopt, lis, ColPack, ryu, Cdaskr | openmodelica | копии | нет | В p11 нет, нужны только openmodelica, внутрь его библиотек вошли статически | проверено по индексу p11 25.12.2026 | понадобятся второму пакету |
| SuiteSparse (KLU, AMD, COLAMD, BTF) | openmodelica | 7.12.2 | 7.8.2 | SUNDIALS и библиотека на Rust берут статические файлы своей сборки, ключа системной нет | по исходникам 25.12.2026 | новая версия OpenModelica |
| oneTBB, PRIMME, simdjson, open62541 | openmodelica | 2023.0, 3.2.3, 4.4.2, 0.2 | 2022.1, 1.1, 3.9.1, 1.4.14 | Версии сильно разные, ключа системной нет; системные PRIMME и simdjson старше, у open62541 другой API | по исходникам 25.12.2026 | новая версия OpenModelica |
| ANTLR 3 и 4, xerces, libzip, pugixml, asio | openmodelica | копии | есть | Ключа системной нет, у ANTLR 3 копия изменена (`omantlr3`); остальные внутри OMSimulator | по исходникам 25.12.2026 | новая версия OpenModelica |
| libdxfrw | librecad | своя ветка | 0.6.3 (2016) | LibreCAD развивает свою копию, API upstream другой | по исходникам 25.12.2026 | новая версия LibreCAD |
| jwwlib | librecad | копия | нет | Отдельно нигде не выпускается | по исходникам 25.12.2026 | не нужно |
| AngelScript | simulide | 2.35.1 с JIT | 2.38.0 | JIT берёт внутренние заголовки своей версии | по исходникам 25.12.2026 | новая версия SimulIDE |
| QsLog | qmodmaster | копия | нет | Несколько файлов, нужна одному пакету | проверено по индексу 25.12.2026 | понадобилась второму пакету |
| SingleApplication | qelectrotech | 3.6.0 | другие | В p11 QtSingleApplication и KDSingleApplication с другим API | по исходникам | новая версия QElectroTech |
| парсер SQL | pgpool-II, pgbalancer | часть программы | нет | Код PostgreSQL внутри pgpool, отдельно не поставляется | по исходникам | не нужно |
| libssh | 1c-enterprise | изменена 1С | 0.11.5 | Нет `ssh_disconnect_with_message` | проверено 22.12.2026 | новая версия 1С |
| libxdiff | 1c-enterprise | копия 1С | другая | Другой набор функций | сверены функции | новая версия 1С |
| wxWidgets, ICU 46, ImageMagick 7 Q8 | 1c-enterprise | сборка 1С | другие сборки | wxWidgets одним файлом, у ICU номер версии в именах функций, ImageMagick с другой глубиной цвета | по исходникам, функции не сверялись поимённо | новая версия 1С |
| CEF | onlyoffice-desktopeditors | 109 | 156 | Другая версия API | по версиям | новая версия ONLYOFFICE |
| ICU | onlyoffice-desktopeditors | 74 | 74 | Нет 8 внутренних функций libstdc++, с которыми собраны программы ONLYOFFICE | сверены функции 25.12.2026 | новая версия ONLYOFFICE |
| lz4 | uvtools | 1.11.1 | 1.9.4 | Нет 9 функций, в Sisyphus тоже 1.9.4 | проверено 22.12.2026 | в p11 lz4 1.10 или новее |
| Emgu CV (libcvextern) | uvtools | сборка .NET | нет | Обёртка со своим C API, системный opencv её не заменяет | по исходникам | не нужно |
| .NET | uvtools | 11.0.1 | 11.0.0 rc.1 | Программа собрана под 11.0.1 | по версиям 22.12.2026 | в p11 .NET 11.0.1 |
| Electron, FFmpeg | claude-desktop | 45.7 | 42.10, 7.1 | Пустое окно; нет `av_dynamic_hdr_smpte2094_app5_to_t35` | проверено 22.12.2026 | в p11 Electron 45 |
| Flutter | rustdesk, kyocera-printer-drivers | часть программы | нет | Движок привязан к сборке программы | по исходникам | не нужно |
| Python 3.14 | ioninja | 3.14 | 3.12 | Программа собрана под 3.14 | проверено 20.12.2026 | в p11 Python 3.14 |
| jar-файлы | ghidra | разные | старее или нет | Полный список в README ghidra | проверено 22.12.2026 | новая версия Ghidra |
| исходники Go и Rust (vendor) | разные | по lock-файлам | не применяется | Статическая сборка с точными версиями, так принято и в ALT | правило | не нужно |

## Кому в p11 нужны заменяемые библиотеки

Список на 25.12.2026, обновить: `./who-needs.sh ИМЯ`.

| Библиотека | Для работы | Для сборки |
|---|---|---|
| libkdtree++-devel | никому | freecad |
| freecad-devel (заменён libOndselSolver-devel) | никому | никому |
| libE57Format3, libOndselSolver1 | в p11 таких имён нет, заменять нечего | |

Кому нужны библиотеки, которые мы берём из p11 или оставили встроенными (их
пакеты в p11 мы не заменяем):

| Библиотека p11 | Для работы | Для сборки |
|---|---|---|
| libClipper2 | libmanifold3, libpdf4qtlibcore1 | blender, manifold, pdf4qt |
| python3-module-pycxx-devel | никому | pysvn |
| zipios++ | enigma | |
| libmodbus5 | libzbxmodbus, linuxcnc, mbpoll, modbus-utils, octave-instrument-control | |
| libcef156 | jetbrains-jcef | |
| libpolyclipping | CuraEngine, fritzing, librepcb, openorienteering-mapper, openscad, pynest2d, pyUvula | |

## Проверка dist-upgrade

25.12.2026, тестовая p11 (hasher) с пакетами freecad 1.1.4, freecad-devel,
libkdtree++-devel 0.7.0, zipios++, enigma, pdf4qt, libmanifold3, libClipper2-devel,
libzbxmodbus, modbus-utils, libmongoose-devel, libcef156, 1c-enterprise alt3.
Подключены наши новые пакеты, выполнен настоящий `apt-get dist-upgrade`:

- обновлены freecad, libkdtree++-devel, 1c-enterprise; `freecad-devel` заменён на
  `libOndselSolver-devel`; больше ничего не удалено;
- неудовлетворённых зависимостей нет (`rpm -Va`);
- запускаются pdf4qt, enigma, тонкий клиент 1С, freecad.

`apt-get -s dist-upgrade` при установленном `freecad-devel` пишет `Conf Broken
libOndselSolver-devel`. Это только симуляция, настоящее обновление проходит.

Не ставились blender, linuxcnc и остальные программы из таблицы выше: их
библиотеки не меняются.
