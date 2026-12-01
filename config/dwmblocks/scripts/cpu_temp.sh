#!/bin/sh
for h in "${HWMON:-/sys/class/hwmon}"/hwmon*; do
	read -r name 2>/dev/null < "$h/name" || continue
	case "$name" in
	k10temp|coretemp)
		read -r t < "$h/temp1_input" || exit 0
		t=$((t / 1000))
		if [ "$t" -ge 85 ]; then printf '\003%s°C\001\n' "$t"; else echo "$t°C"; fi
		exit 0
		;;
	esac
done
