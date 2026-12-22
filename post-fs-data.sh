#!/system/bin/sh
# Bind the updated files over every copy in the tzdata APEX: etc/tz, etc/icu and,
# on newer Android, etc/tz/versioned/N. This runs after the APEXes are mounted and
# before zygote starts, and works for both flattened and packaged APEXes.
MODDIR=${0%/*}

find /apex/com.android.tzdata/etc -type f 2>/dev/null | while read -r target; do
    src="$MODDIR/data/${target##*/}"
    if [ -f "$src" ]; then
        mount -o bind "$src" "$target" || log -t tzroller "failed to mount over $target"
    fi
done
