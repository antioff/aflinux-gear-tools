#!/bin/sh -eu
# Обновить пакет, который собирается прямо из git upstream, до нового тега
# upstream. Общий скрипт для таких gear-репозиториев (stressapptest,
# openSeaChest, mbpoll, avrdude, pymcuprog и др.); в каждом из них есть
# короткий ./update-sources.sh, который вызывает этот скрипт со своими
# параметрами.
#
# Как устроен такой репозиторий: клон upstream (remote upstream), ветка
# afalina начинается с тега upstream и содержит наши файлы: .gear/rules,
# .gear/<пакет>.spec, README-AFALINA.md, update-sources.sh. Правило gear
# «tar: <префикс>@version@:.» упаковывает дерево upstream по тегу, наших
# файлов в архиве нет.
#
# Что делает скрипт:
#  1) git fetch тегов из remote upstream;
#  2) находит новейший тег вида <префикс><версия> (версия из цифр и точек,
#     без rc/beta), или берёт тег из -t;
#  3) если он не новее Version в spec: сообщает и ничего не меняет;
#  4) git merge этого тега в ветку afalina (история сохраняется);
#  5) Version = новая версия, Release alt1, запись в changelog,
#     .gear/tags (gear-store-tags -a), коммит и тег gear-create-tag;
#  6) с -c ещё сборка и выкладка: ~/aflinux/git/RPM/build-gear.sh.
#
# Запуск (обычно через ./update-sources.sh в каталоге пакета):
#   update-upstream-git.sh -d КАТАЛОГ [-p ПРЕФИКС] [-t ТЕГ] [-c]
#   ПРЕФИКС  начало тегов upstream перед версией (по умолчанию «v»;
#            пустая строка -p '' для тегов вида 1.2.3)
DIR=""
PREFIX=v
TARGET=""
COMMIT=0
while getopts d:p:t:c o; do
	case "$o" in
		d) DIR="$OPTARG" ;;
		p) PREFIX="$OPTARG" ;;
		t) TARGET="$OPTARG" ;;
		c) COMMIT=1 ;;
		*) echo "usage: $0 -d DIR [-p PREFIX] [-t TAG] [-c]" >&2; exit 2 ;;
	esac
done
[ -n "$DIR" ] || { echo "usage: $0 -d DIR [-p PREFIX] [-t TAG] [-c]" >&2; exit 2; }
GITDIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
cd "$DIR"
PKG="$(basename "$(pwd)")"
SPEC="$(sed -n 's/^spec:[[:space:]]*//p' .gear/rules | head -1)"
[ -n "$SPEC" ] || SPEC="$(ls .gear/*.spec | head -1)"

[ "$(git rev-parse --abbrev-ref HEAD)" = afalina ] || { echo "switch to branch afalina first" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "uncommitted changes, commit them first" >&2; exit 1; }

# 1) теги upstream (подмодули, если есть, обновляет update-sources.sh пакета)
git fetch -q --tags upstream

# 2) целевой тег: новейший «ПРЕФИКС + цифры и точки»
if [ -z "$TARGET" ]; then
	TARGET="$(git tag -l "$PREFIX[0-9]*" | grep -E "^$PREFIX[0-9]+(\.[0-9]+)*\$" | sort -V | tail -1)"
	[ -n "$TARGET" ] || { echo "no tags $PREFIX<version> in upstream" >&2; exit 1; }
fi
NEW="${TARGET#"$PREFIX"}"
OLD="$(sed -n 's/^Version:[[:space:]]*//p' "$SPEC" | head -1)"
echo "$PKG: spec $OLD, upstream $NEW ($TARGET)"

# 3) не новее: ничего не делать
if [ "$(rpmvercmp "$NEW" "$OLD")" -le 0 ]; then
	echo "already up to date"
	exit 0
fi

# 4) слияние тега upstream
if ! git merge --no-ff --no-commit "$TARGET" >/dev/null 2>&1; then
	echo "merge conflict, resolve by hand (git status), then commit and gear-create-tag" >&2
	exit 1
fi

# 5) Version, Release, changelog
sed -i "0,/^Version:.*/s//Version: $NEW/; 0,/^Release:.*/s//Release: alt1/" "$SPEC"
add_changelog -e "- New version $NEW (upstream tag $TARGET)." "$SPEC"
# gear берёт теги для правила tar только из .gear/tags (gear-store-tags)
gear-store-tags -a
git add "$SPEC" .gear/tags
git commit -q -m "$NEW-alt1" -m "merge upstream $TARGET into afalina"
gear-create-tag
echo "updated: $OLD -> $NEW, tag $NEW-alt1"

# 6) сборка
if [ "$COMMIT" = 1 ]; then
	"$GITDIR/build-gear.sh" "$PKG"
else
	echo "next: ~/aflinux/git/RPM/build-gear.sh $PKG"
fi
