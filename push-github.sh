#!/bin/sh -eu
# Зеркалирование gear-репозиториев AltLinux на GitHub.
#
# Каждый gear-репозиторий из
# ~/aflinux/git/RPM дублируется на GitHub отдельным репозиторием
# github.com/antioff/<пакет> (второй remote с именем github, в него идут
# все ветки и теги). Приватными делаются только те, что нельзя выкладывать
# публично (закрытые программы вендоров, внутренний брендинг), остальные
# публичные; список приватных ниже в PRIVATE.
#
# Большие файлы. GitHub не принимает файлы больше 100 МБ. Если в репозитории
# есть файл .github-exclude (пути, по одному в строке), на GitHub уходит
# копия истории без этих путей: отдельный клон в
# ~/aflinux/git/github-filtered/<пакет>, из которого git filter-branch
# убирает эти файлы из всех коммитов и тегов. Переписывание детерминировано
# (те же даты и авторы), поэтому при каждом запуске получаются те же хеши;
# пуш этой копии принудительный (+), она целиком производная от локального
# репозитория. Сейчас так выкладывается onlyoffice-desktopeditors
# (официальный rpm 291 МБ не выкладывается, клон с GitHub скачивает его
# сам через fetch-sources.sh при сборке).
#
# Запуск:
#   push-github.sh                 запушить все пакеты, у которых есть remote github
#   push-github.sh ПАКЕТ...        только эти пакеты
#   push-github.sh -c ПАКЕТ...     сначала создать репозиторий на GitHub
#                                  (нужен gh, вход: gh auth login) и remote github
# Вызывается сам из build-gear.sh после каждой сборки; после одного только
# gear-create-tag без сборки запустить руками: push-github.sh ПАКЕТ.
# Сами скрипты из этого каталога (build-gear.sh, update-alt-fork.sh,
# push-github.sh, README.md) лежат в репозитории aflinux-gear-tools, его
# пушит этот же скрипт (имя «.» или aflinux-gear-tools).

GITDIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
OWNER="${GITHUB_OWNER:-antioff}"
FILTERED="${FILTERED:-$HOME/aflinux/git/github-filtered}"

# Приватные репозитории и почему (всё прочее публичное):
#  ipmiview                   закрытая программа Supermicro (внутри ключи и шрифт вендора)
#  aflinux-storage-tools      arcconf (Microchip), isdct (Intel), sst (Solidigm): закрытые лицензии
#  virtualbox-extras          Oracle Extension Pack под лицензией PUEL
#  branding-aflinux           внутренний брендинг AFALINA
#  haspd, usbhasp             драйверы ключей HASP (закрытые)
#  1c-enterprise              платформа 1С:Предприятие (закрытая лицензия)
#  rustdesk-server-pro        RustDesk Server Pro (коммерческая лицензия)
#  aflinux-admin-scripts      внутренние скрипты администрирования
#  ioninja                    IO Ninja (Tibbo), лицензия запрещает распространение
#  broadcom-sas2-tools        sas2flash, sas2ircu, прошивки Broadcom (закрытые)
#  supermicro-tools           IPMICFG, SuperDoctor Supermicro (закрытые)
#  lycheeslicer               Lychee Slicer (Mango3D), закрытая программа
#  claude-desktop             Claude Desktop (Anthropic), закрытая программа
#  vscode                     Visual Studio Code (лицензия Microsoft)
#  microchip-xc8/-xc16/-xc32  компиляторы Microchip MPLAB XC (закрытые)
#  mplab-vscode               правила udev из расширения Microchip (закрытое)
#  kingstvis, kingst-la-firmware  KingstVIS и прошивки из неё (закрытые, Kingst)
#  1c-templates-*             шаблоны конфигураций 1С (закрытые)
#  kyocera-printer-drivers    драйверы Kyocera (лицензия запрещает публикацию)
#  pantum-printer-drivers     драйверы Pantum (закрытые)
#  hp-printer-plugin          плагин HP к hplip (закрытый)
#  printer-firmware           прошивки принтеров и программы для них (закрытые)
#  wizardprog                 внутри программа WizardProg87 (закрытая)
#  xprog-box                  программа ELDB XPROG (закрытая)
#  sterh                      Sterh Chip Studio (Bond), закрытая программа
#  owen-logic                 OWEN Logic (ОВЕН), лицензия запрещает распространять в составе сборников
#  owen_conf-docs             документы ОВЕН (PDF), разрешения распространять нет; не зеркалировать
PRIVATE="ipmiview aflinux-storage-tools virtualbox-extras branding-aflinux haspd usbhasp 1c-enterprise rustdesk-server-pro aflinux-admin-scripts ioninja broadcom-sas2-tools supermicro-tools lycheeslicer claude-desktop vscode microchip-xc8 microchip-xc16 microchip-xc32 mplab-vscode 1c-templates-accounting kingstvis kingst-la-firmware kyocera-printer-drivers pantum-printer-drivers hp-printer-plugin printer-firmware wizardprog sterh xprog-box owen-logic owen-configurator owen-configurator-docs fix32-fw-editor"

CREATE=0
if [ "${1:-}" = -c ]; then CREATE=1; shift; fi

# каталог пакета и имя репозитория на GitHub
pkgdir() { if [ "$1" = . ] || [ "$1" = aflinux-gear-tools ]; then echo "$GITDIR"; else echo "$GITDIR/$1"; fi; }
ghname() { if [ "$1" = . ] || [ "$1" = aflinux-gear-tools ]; then echo aflinux-gear-tools
	# «+» в именах GitHub не допускает: libkdtree++ -> libkdtreepp
	else echo "$1" | sed 's/+/p/g'; fi; }

# создать репозиторий на GitHub (если его нет) и remote github
create()
{
	d="$(pkgdir "$1")"; n="$(ghname "$1")"
	vis=--public
	case " $PRIVATE " in *" $n "*) vis=--private ;; esac
	if ! gh repo view "$OWNER/$n" >/dev/null 2>&1; then
		# описание: первая строка Summary из spec или заголовок README
		# spec бывает и в корне, и в .gear/; управляющие символы (\r из
		# README upstream) GitHub в описании не принимает
		desc="$(sed -n 's/^Summary: *//p' "$d"/*.spec "$d"/.gear/*.spec 2>/dev/null | head -1)"
		[ -n "$desc" ] || desc="$(sed -n 's/^# *//p' "$d/README.md" | head -1)"
		desc="$(printf '%s' "$desc" | tr -d '[:cntrl:]')"
		gh repo create "$OWNER/$n" $vis --description "AltLinux gear: $desc"
	fi
	git -C "$d" remote get-url github >/dev/null 2>&1 ||
		git -C "$d" remote add github "git@github.com:$OWNER/$n.git"
}

# Пушить отдельно ветки, потом теги порциями по 50: GitHub отвергает
# («remote rejected ... (failed)») один пуш веток вместе с сотнями тегов
# (клоны gear ALT несут их по 100-300). Если порция не прошла, её теги
# пушатся по одному: GitHub проверяет объекты (fsck) и отвергает битые
# старые теги ALT, например before-main-window в alterator-browser-qt6
# (строка tagger без даты); такие теги пропускаются с предупреждением.
# $1 репозиторий git, $2 куда, $3 префикс «+» для принудительного пуша
# (копия без больших файлов).
pushrefs()
{
	git -C "$1" push -q "$2" "$3refs/heads/*:refs/heads/*"
	git -C "$1" for-each-ref --format='%(refname)' refs/tags |
		xargs -r -n 50 echo |
		while read -r refs; do
			specs=""
			for r in $refs; do specs="$specs $3$r:$r"; done
			git -C "$1" push -q "$2" $specs 2>/dev/null && continue
			for r in $refs; do
				git -C "$1" push -q "$2" "$3$r:$r" 2>/dev/null ||
					echo "push-github: WARNING: GitHub rejected ${r#refs/tags/} (git fsck), skipped" >&2
			done
		done
}

# запушить один репозиторий
push()
{
	d="$(pkgdir "$1")"; n="$(ghname "$1")"
	url="$(git -C "$d" remote get-url github 2>/dev/null)" || {
		echo "push-github: $n has no remote github, skipped (push-github.sh -c $n)" >&2
		return 0
	}
	if [ -f "$d/.github-exclude" ]; then
		# копия истории без больших файлов
		f="$FILTERED/$n"
		if [ ! -d "$f" ]; then
			mkdir -p "$FILTERED"
			git clone -q --mirror "$d" "$f"
		else
			# вернуть все ветки и теги к исходным (перед новым переписыванием)
			git -C "$f" fetch -q --prune --force origin '+refs/heads/*:refs/heads/*' '+refs/tags/*:refs/tags/*'
		fi
		rm -rf "$f/refs/original" "$f/filter-branch"
		paths="$(grep -v '^#' "$d/.github-exclude" | grep . | tr '\n' ' ')"
		# убрать пути из каждого коммита; теги переписать под новые коммиты
		FILTER_BRANCH_SQUELCH_WARNING=1 git -C "$f" filter-branch -f \
			--index-filter "git rm -q --cached --ignore-unmatch -- $paths" \
			--tag-name-filter cat -- --all >/dev/null
		git -C "$f" for-each-ref --format='%(refname)' refs/original | xargs -r -n1 git -C "$f" update-ref -d
		pushrefs "$f" "$url" +
		echo "push-github: $n -> $url (without: $paths)"
	else
		pushrefs "$d" github ""
		echo "push-github: $n -> $url"
	fi
}

if [ $# = 0 ]; then
	# все пакеты с remote github и сами скрипты
	set -- .
	for d in "$GITDIR"/*/; do
		[ -d "$d/.git" ] && set -- "$@" "$(basename "$d")"
	done
fi
for p in "$@"; do
	[ "$CREATE" = 1 ] && create "$p"
	push "$p"
done
