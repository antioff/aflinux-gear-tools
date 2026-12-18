#!/bin/sh -eu
# Перенести нашу правку пакета ALT (ветка afalina в клоне gears ALT) на
# новую версию пакета из ALT. Общий скрипт для gear-репозиториев-форков
# (alterator-browser-qt6, installer-alterator-pkg); в каждом из них есть
# короткий ./update-sources.sh, который вызывает этот скрипт со своими
# параметрами.
#
# Как устроен форк: репозиторий склонирован с git.altlinux.org/gears/...,
# ветка afalina начинается с тега ALT (например 3.2.8-alt1) и содержит наши
# коммиты: изменения кода/патч, README-AFALINA.md, правку spec (Release
# <релиз ALT>.afalina<N>, комментарии, Patch-строки, запись changelog).
#
# Что делает скрипт:
#  1) git fetch тегов и ветки sisyphus из ALT;
#  2) определяет целевой тег ALT: -t ТЕГ; или -s (новейший тег ветки
#     sisyphus); по умолчанию версия пакета в p11 (apt-cache show ПАКЕТ на
#     этой машине, она на p11);
#  3) если целевая версия не новее той, на которой стоит afalina: сообщает
#     (и какая версия есть в sisyphus) и ничего не меняет;
#  4) git merge целевого тега в ветку afalina (история сохраняется, как
#     принято в gear). Конфликты вне spec: merge отменяется, скрипт пишет,
#     что делать руками;
#  5) spec собирается трёхсторонним слиянием «spec базового тега / наш spec /
#     spec нового тега», при этом строки Version, Release и весь changelog
#     берутся из нового тега, поэтому наши вставки (комментарии, Patch,
#     prep-строки) переносятся без конфликтов, если ALT не менял те же места;
#  6) Release: <релиз ALT>.afalina1, в changelog запись с текстом нашей
#     прежней записи (что именно мы меняем), коммит слияния, тег
#     gear-create-tag;
#  7) с -c ещё сборка и выкладка: ~/claude-desktop/git/RPM/build-gear.sh.
#
# Запуск (обычно через ./update-sources.sh в каталоге пакета):
#   update-alt-fork.sh -d КАТАЛОГ -b ДВОИЧНЫЙ_ПАКЕТ [-s | -t ТЕГ] [-c]
DIR=""
BIN=""
TARGET=""
SIS=0
COMMIT=0
while getopts d:b:t:sc o; do
	case "$o" in
		d) DIR="$OPTARG" ;;
		b) BIN="$OPTARG" ;;
		t) TARGET="$OPTARG" ;;
		s) SIS=1 ;;
		c) COMMIT=1 ;;
		*) echo "usage: $0 -d DIR -b BINPKG [-s | -t TAG] [-c]" >&2; exit 2 ;;
	esac
done
[ -n "$DIR" ] && [ -n "$BIN" ] || { echo "usage: $0 -d DIR -b BINPKG [-s | -t TAG] [-c]" >&2; exit 2; }
GITDIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
cd "$DIR"
PKG="$(basename "$(pwd)")"
# spec из правил gear (строка «spec: ИМЯ»), иначе единственный *.spec
SPEC="$(sed -n 's/^spec:[[:space:]]*//p' .gear-rules .gear/rules 2>/dev/null | head -1)"
[ -n "$SPEC" ] || SPEC="$(ls *.spec | head -1)"

[ "$(git rev-parse --abbrev-ref HEAD)" = afalina ] || { echo "switch to branch afalina first" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "uncommitted changes, commit them first" >&2; exit 1; }

# 1) свежие теги и ветка sisyphus из ALT
git fetch -q --tags origin "+sisyphus:refs/remotes/origin/sisyphus"
# теги версий ALT: N...-altN..., без наших (afalina) и служебных gb-*
SISTAG="$(git describe --tags --abbrev=0 --match '[0-9]*-alt*' --exclude '*afalina*' origin/sisyphus)"
BASE="$(git describe --tags --abbrev=0 --match '[0-9]*-alt*' --exclude '*afalina*' afalina)"

# 2) целевой тег
if [ -z "$TARGET" ]; then
	if [ "$SIS" = 1 ]; then
		TARGET="$SISTAG"
	else
		# Version вида 3.2.7-alt1:p11+406458.100.1.1@... -> 3.2.7-alt1
		TARGET="$(apt-cache show "$BIN" | sed -n 's/^Version: \([^:]*\).*/\1/p' | sort -V | tail -1)"
		[ -n "$TARGET" ] || { echo "apt-cache knows no $BIN" >&2; exit 1; }
		# в p11 бывает эпоха (1:...): тег её не содержит
		TARGET="${TARGET#*:}"
	fi
fi
git rev-parse -q --verify "refs/tags/$TARGET" >/dev/null || { echo "no tag $TARGET in $PKG (ALT gear)" >&2; exit 1; }
echo "afalina is based on $BASE, target $TARGET, newest in sisyphus $SISTAG"

# 3) не новее: ничего не делать
if [ "$(rpmvercmp "$TARGET" "$BASE")" -le 0 ]; then
	echo "already up to date (newer in sisyphus: run with -s or -t $SISTAG)"
	exit 0
fi

T="$(mktemp -d "${TMPDIR:-/tmp}/alt-fork.XXXXXX")"
trap 'rm -rf "$T"' EXIT
# три варианта spec до слияния
git show "$BASE:$SPEC" > "$T/base"
cp "$SPEC" "$T/ours"
git show "$TARGET:$SPEC" > "$T/target"
# текст нашей последней записи changelog (строки «- ...» под первой «* ...»)
# (строку «- rebuild of ALT ...» от прошлого запуска скрипта не повторять)
OURLOG="$(sed -n '/^%changelog/,$p' "$T/ours" | sed -n '2,/^$/p' | sed '1d;/^$/d;/^- rebuild of ALT /d')"

# 4) слияние тега ALT
if ! git merge --no-ff --no-commit "$TARGET" >/dev/null 2>&1; then
	BAD="$(git diff --name-only --diff-filter=U | grep -vx "$SPEC" || true)"
	if [ -n "$BAD" ]; then
		git merge --abort
		echo "conflicts outside the spec, nothing changed:" >&2
		echo "$BAD" >&2
		echo "do it by hand: git merge $TARGET, resolve, see README-AFALINA.md" >&2
		exit 1
	fi
fi

# 5) spec: Version, Release и changelog из нового тега во всех трёх вариантах
python3 -I - "$T/target" "$T/base" "$T/ours" <<'PYEOF'
import re, sys
tgt = open(sys.argv[1]).read()
def parts(s):
    i = s.find('\n%changelog')
    return (s[:i], s[i:]) if i >= 0 else (s, '')
thead, tlog = parts(tgt)
tver = re.search(r'^Version:.*$', thead, re.M).group(0)
trel = re.search(r'^Release:.*$', thead, re.M).group(0)
for p in sys.argv[2:]:
    head, _ = parts(open(p).read())
    head = re.sub(r'^Version:.*$', lambda m: tver, head, count=1, flags=re.M)
    head = re.sub(r'^Release:.*$', lambda m: trel, head, count=1, flags=re.M)
    open(p, 'w').write(head + tlog)
PYEOF
cp "$T/ours" "$T/merged"
if ! git merge-file -L afalina -L "$BASE" -L "$TARGET" "$T/merged" "$T/base" "$T/target"; then
	cp "$T/merged" "$SPEC"
	echo "spec conflict: merge is in progress, $SPEC has conflict markers." >&2
	echo "resolve, set Release to <ALT release>.afalina1, add_changelog, git add, git commit, gear-create-tag" >&2
	exit 1
fi
cp "$T/merged" "$SPEC"

# 6) Release и changelog
REL="$(sed -n 's/^Release:[[:space:]]*//p' "$SPEC" | head -1)"
sed -i "0,/^Release:.*/s//Release: $REL.afalina1/" "$SPEC"
add_changelog -e "- rebuild of ALT $TARGET with the AFALINA changes (README-AFALINA.md):
$OURLOG" "$SPEC"
git add "$SPEC"
VR="$(rpm -q --specfile --qf '%{VERSION}-%{RELEASE}\n' "$SPEC" 2>/dev/null | head -1)"
git commit -q -m "$VR" -m "merge ALT $TARGET into afalina
$OURLOG"
gear-create-tag
echo "updated: $BASE -> $TARGET, tag $VR"

# 7) сборка
if [ "$COMMIT" = 1 ]; then
	"$GITDIR/build-gear.sh" "$PKG"
else
	echo "next: ~/claude-desktop/git/RPM/build-gear.sh $PKG"
fi
