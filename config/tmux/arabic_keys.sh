#!/bin/sh
latin='q w e r t y u i o p [ ] a s d f g h j k l z x c v b n m , . / ? T Y I O P G H J K B N'
arabic='ض ص ث ق ف غ ع ه خ ح ج د ش س ي ب ل ا ت ن م ئ ء ؤ ر ﻻ ى ة و ز ظ ؟ ﻹ إ ÷ × ؛ ﻷ أ ـ ، ﻵ آ'
for table in prefix copy-mode-vi; do
	tmux list-keys -T "$table"
done | awk -v latin="$latin" -v arabic="$arabic" '
	BEGIN { n = split(latin, l, " "); split(arabic, a, " "); for (i = 1; i <= n; i++) twin[l[i]] = a[i] }
	match($0, /-T +[^ ]+ +/) {
		start = RSTART + RLENGTH
		rest = substr($0, start)
		key = rest
		sub(/ .*/, "", key)
		if (key in twin) print substr($0, 1, start - 1) twin[key] substr(rest, length(key) + 1)
	}' | tmux source-file -
