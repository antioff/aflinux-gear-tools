#!/bin/sh -eu
# Собрать пакет из gear-репозитория в ~/claude-desktop/git/RPM/<ПАКЕТ> в
# hasher и выложить результат в локальный репозиторий AfLinux.
#
# Правила Антона (18.12.2026):
#  - для каждого собираемого rpm свой git-репозиторий gear в
#    ~/claude-desktop/git/RPM/<пакет> (стандарты ALT: .gear/rules, spec,
#    %changelog, теги gear-create-tag);
#  - пакеты собираются в hasher ~/hasher_p11;
#  - все rpm хранятся в ~/claude-desktop/repo (x86_64/RPMS.aflinux, оттуда
#    их берёт сборка образа), src.rpm в ~/claude-desktop/repo/srpm.
#
# Запуск: build-gear.sh ПАКЕТ [ВЕТКА]
#   ПАКЕТ  имя каталога в ~/claude-desktop/git/RPM (например ipmiview)
#   ВЕТКА  ветка ALT для apt.conf и каталога hasher (по умолчанию p11)
# Переменные: HSH_NUMBER=N собрать в ~/hasher_<ветка>_N (см. ниже);
# COMMIT=1 собрать незакоммиченное состояние (gear --commit),
# для пробной сборки; в репозиторий кладётся только то, что собрано из тега
# или коммита, поэтому для выкладки сначала git commit и gear-create-tag.
#
# Несколько вариантов из одного репозитория (specsubst). Если есть файл
# .gear/variants, собирается каждый вариант из него: строка
#   ИМЯ  ПЕРЕМЕННАЯ=ЗНАЧЕНИЕ  [APT]
# например «postgresql18 pgver=postgresql18» или
# «postgrespro-1c-18 pgver=postgrespro-1c-18 p11-pgpro» (APT: имя
# apt.conf, ~/apt/apt.conf.<APT>.<arch>; по умолчанию ветка). Для каждого
# варианта на HEAD ставится тег ИМЯ-<Version>-<Release> (gear-create-tag -s)
# и собирается он. Тег с тем же именем на другом коммите: ошибка, поднимите
# Release. VARIANTS="имя ..." собрать только эти варианты. COMMIT=1 здесь
# не работает (specsubst берётся только из тега).
PKG="${1:?usage: build-gear.sh PACKAGE [BRANCH]}"
BRANCH="${2:-p11}"
ARCH=x86_64

# где лежат gear-репозитории, локальный репозиторий rpm и apt.conf ветки
GITDIR="$(cd "$(dirname "$0")" && pwd)"
REPO="${REPO:-$HOME/claude-desktop/repo}"
APTCONF="${APTCONF:-$HOME/apt/apt.conf.$BRANCH.$ARCH}"
# Номер пары пользователей hasher (hasher-useradd --number=N): две сборки
# одновременно идут только с разными номерами, у каждого свой каталог.
# HSH_NUMBER=1 build-gear.sh ... собирает в ~/hasher_p11_1 с --number=1
# (пара пользователей a_zamilov_a1/a_zamilov_b1), не мешая сборке в ~/hasher_p11.
# Номер передаётся hsh всегда (--number=0 по умолчанию): без него при двух
# парах hsh выбирает пару случайно и падает на chgrp, если сеанс ещё не
# состоит в группе новой пары (до перелогина).
HSH_NUMBER="${HSH_NUMBER:-0}"
# рабочий каталог hasher: ~/hasher_p11 для p11 (~/hasher_p11_N для HSH_NUMBER=N)
SUFFIX=""
[ "$HSH_NUMBER" = 0 ] || SUFFIX="_$HSH_NUMBER"
WORK="${WORK:-$HOME/hasher_$BRANCH$SUFFIX}"
RPMS="$REPO/$ARCH/RPMS.aflinux"
SRPMS="$REPO/srpm"

cd "$GITDIR/$PKG"
# --commit: собрать рабочее дерево с временным коммитом (только для проб)
GEAROPT=""
[ "${COMMIT:-0}" = 1 ] && GEAROPT="--commit"

# метка времени: всё, что hasher положит в свой repo после неё, это наша сборка
# (в ~/hasher_p11/repo лежат и старые пакеты, их трогать не надо)
MARK="$(mktemp)"
trap 'rm -f "$MARK" "$MARK.idx"' EXIT
mkdir -p "$WORK"
# Недостающие большие исходники (их нет в зеркале на GitHub, см.
# push-github.sh): если в репозитории есть fetch-sources.sh, он их скачивает
# и кладёт в индекс git (код 10), тогда сборка идёт с gear --commit, а после
# неё файлы убираются из индекса обратно (коммитить их не нужно).
FETCHED=""
if [ -x ./fetch-sources.sh ]; then
	# что уже было в индексе до скачивания (это не трогаем)
	git diff --cached --name-only | sort > "$MARK.idx"
	rc=0; ./fetch-sources.sh || rc=$?
	case "$rc" in
		0) ;;
		10) GEAROPT="--commit"
		    FETCHED="$(git diff --cached --name-only | sort | comm -23 - "$MARK.idx")" ;;
		*) echo "fetch-sources.sh failed ($rc)" >&2; exit 1 ;;
	esac
fi
if [ -f .gear/variants ]; then
	[ -z "$GEAROPT" ] || { echo "COMMIT=1 and fetch-sources.sh are not supported with .gear/variants" >&2; exit 1; }
	VR="$(sed -n 's/^Version:[[:space:]]*//p' ./*.spec | head -1)-$(sed -n 's/^Release:[[:space:]]*//p' ./*.spec | head -1)"
	HEAD="$(git rev-parse HEAD)"
	grep -v '^[[:space:]]*#' .gear/variants | grep . | while read -r name subst apt; do
		if [ -n "${VARIANTS:-}" ]; then
			case " $VARIANTS " in *" $name "*) ;; *) continue ;; esac
		fi
		tag="$name-$VR"
		if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
			[ "$(git rev-parse "$tag^{commit}")" = "$HEAD" ] ||
				{ echo "tag $tag is on another commit: bump Release in the spec" >&2; exit 1; }
		else
			gear-create-tag -n "$tag" -s "$subst"
		fi
		echo "== $PKG: $name ($subst)"
		# stdin от /dev/null: иначе hsh съедает остальные строки .gear/variants
		gear -t "$tag" --hasher -- hsh --number="$HSH_NUMBER" --apt-config="$HOME/apt/apt.conf.${apt:-$BRANCH}.$ARCH" \
			--target="$ARCH" --no-sisyphus-check "$WORK" </dev/null
	done
else
	gear $GEAROPT --hasher -- hsh --number="$HSH_NUMBER" --apt-config="$APTCONF" --target="$ARCH" \
		--no-sisyphus-check "$WORK"
fi
[ -z "$FETCHED" ] || git reset -q -- $FETCHED

# новые rpm и src.rpm из hasher
NEW_RPMS="$(find "$WORK/repo/$ARCH/RPMS.hasher" -name '*.rpm' -newer "$MARK")"
NEW_SRPM="$(find "$WORK/repo/SRPMS.hasher" -name '*.src.rpm' -newer "$MARK")"
[ -n "$NEW_RPMS" ] || { echo "no new rpm in $WORK/repo" >&2; exit 1; }

mkdir -p "$RPMS" "$SRPMS" "$REPO/$ARCH/base"
# прежние сборки этих же пакетов убрать (по имени пакета, любая версия)
for f in $NEW_RPMS; do
	n="$(rpm -qp --qf '%{NAME}' "$f")"
	for old in "$RPMS"/"$n"-*.rpm; do
		[ -e "$old" ] || continue
		[ "$(rpm -qp --qf '%{NAME}' "$old")" = "$n" ] && rm -f "$old"
	done
done
# (по имени нового src.rpm: у вариантов .gear/variants оно не совпадает с ПАКЕТ)
for f in $NEW_SRPM; do
	n="$(rpm -qp --qf '%{NAME}' "$f")"
	for old in "$SRPMS"/"$n"-*.src.rpm; do
		[ -e "$old" ] || continue
		[ "$(rpm -qp --qf '%{NAME}' "$old")" = "$n" ] && rm -f "$old"
	done
done
# новые в репозиторий
cp -v $NEW_RPMS "$RPMS/"
cp -v $NEW_SRPM "$SRPMS/"
# индексы apt (pkglist, release); --bloat: полный список файлов в индексе
genbasedir --bloat --topdir="$REPO" "$ARCH" aflinux
echo "done: $PKG -> $RPMS ($(ls "$RPMS" | wc -l) rpm), $SRPMS"

# Зеркало на GitHub (решение Антона 18.12.2026): после каждой сборки
# запушить ветки и теги в remote github, если он есть. Ошибка сети не
# портит сборку: только предупреждение, повторить можно руками
# push-github.sh ПАКЕТ.
if git remote get-url github >/dev/null 2>&1; then
	"$GITDIR/push-github.sh" "$PKG" || echo "WARNING: push to GitHub failed, run $GITDIR/push-github.sh $PKG" >&2
fi
