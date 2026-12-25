#!/bin/sh -eu
# Кому нужна библиотека: обратные зависимости пакета в p11 и в нашем
# репозитории. Нужна перед тем, как выкладывать у себя библиотеку новее
# системной (она заменит системную через apt-get dist-upgrade), см.
# SYSTEM-LIBS.md.
#
# Запуск: who-needs.sh [-f] ПАКЕТ|SONAME...
#   ПАКЕТ   двоичный пакет (libClipper2) или soname (libClipper2.so.1)
#   -f      ещё искать soname в файлах /usr/bin, /usr/lib64, /opt этой машины
#           (загрузка через dlopen в зависимостях rpm не видна); долго
#
# Источники: индексы apt этой машины (x86_64, noarch, i586, наш репозиторий,
# сначала обновить: apt-get update от root) и srclist p11 с зеркала
# (BuildRequires, хранится в ~/.cache/who-needs, обновляется раз в сутки).
# «=» в выводе: зависимость от точной версии, такой пакет обновление сломает.
FILES=0
[ "${1:-}" != -f ] || { FILES=1; shift; }
[ $# -gt 0 ] || { sed -n '2,17s/^# \{0,1\}//p' "$0"; exit 2; }
L=/var/lib/apt/lists
C="$HOME/.cache/who-needs"
M=https://mirror.yandex.ru/altlinux/p11/branch/x86_64/base/srclist.classic.xz
mkdir -p "$C"
Q='[%{NAME}\t%{REQUIRENAME}\t%{REQUIREFLAGS:depflags}\t%{REQUIREVERSION}\n]'
P='[%{NAME}\t%{PROVIDENAME}\n]'
for f in "$L"/*_base_pkglist.*; do
	pkglist-query "$Q" "$f"
done | sort -u > "$C/req"
for f in "$L"/*_base_pkglist.*; do
	pkglist-query "$P" "$f"
done | sort -u > "$C/prov"
if [ -z "$(find "$C/src" -mtime -1 -size +0 2>/dev/null)" ]; then
	curl -fsSL -m 100 "$M" | xz -d > "$C/srclist"
	pkglist-query "$Q" "$C/srclist" | sort -u > "$C/src"
	rm -f "$C/srclist"
fi
for n; do
	# имя -> пакет и всё, что он предоставляет
	awk -F'\t' -v n="$n" '
		{ k=$2; sub(/\(\)\(64bit\)$/, "", k) }
		$1 == n || k == n { print $1 }' "$C/prov" | sort -u > "$C/pkgs"
	[ -s "$C/pkgs" ] || { echo "== $n: в p11 и у нас нет"; continue; }
	awk -F'\t' 'NR == FNR { p[$1]; next } $1 in p { print $2 }' "$C/pkgs" "$C/prov" |
		grep -v '^/' | sort -u > "$C/names"
	# для сборки программы просят -devel: его имена добавить к искомым
	awk -F'\t' 'NR == FNR { p[$1]; next } ($2 in p) && $1 ~ /-devel/ { print $1 }' \
		"$C/pkgs" "$C/req" | sort -u > "$C/devel"
	awk -F'\t' 'NR == FNR { p[$1]; next } $1 in p { print $2 }' "$C/devel" "$C/prov" |
		sort -u - "$C/names" > "$C/names.src"
	echo "== $n: пакеты $(tr '\n' ' ' < "$C/pkgs")"
	for t in req src; do
		N="$C/names"
		if [ $t = req ]; then echo "  нужна для работы:"
		else echo "  нужна для сборки (исходные пакеты):"; N="$C/names.src"; fi
		awk -F'\t' 'FILENAME == ARGV[1] { n[$1]; next } FILENAME == ARGV[2] { p[$1]; next }
			($2 in n) && !($1 in p) { print "    " $1 "\t" $2 " " $3 " " $4 }' \
			"$N" "$C/pkgs" "$C/$t" | sort -u
	done
	if [ $FILES = 1 ]; then
		echo "  имя встречается в файлах (возможен dlopen):"
		sed -n 's/^\(lib.*\.so\)[.0-9]*.*/\1/p' "$C/names" | sort -u > "$C/so"
		[ ! -s "$C/so" ] || grep -rlFf "$C/so" /usr/bin /usr/sbin /usr/lib64 /usr/libexec /opt 2>/dev/null |
			while read -r f; do echo "    $f ($(rpm -qf --qf '%{NAME}' "$f" 2>/dev/null || echo '?'))"; done
	fi
done
