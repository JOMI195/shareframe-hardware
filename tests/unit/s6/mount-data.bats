# Mounting /data: it holds the owner's Wi-Fi, settings and event log, so it is only formatted
# when it cannot be mounted after repeated full repairs.
load ../../support/common

setup() {
	sf_setup
	export MNT="$T/data" DEV="$T/p6" RETRY_DELAY=0 CONSOLE=/dev/null
	mkdir -p "$MNT"
	stub mkfs.f2fs
	stub mount
	stub umount
	stub shareframe-event
	stub fsck.f2fs
}

mount_data() { "$S6/mount-data"; }

@test "errors the check has corrected are no reason to format" {
	stub fsck.f2fs 'exit 1'
	mount_data
	refute_called mkfs.f2fs
	refute_called shareframe-event
}

@test "a failed quick check gets a full repair, and what mounts is kept" {
	stub fsck.f2fs '[ "$1" = -a ] && exit 8; exit 4'
	mount_data
	assert_called 'fsck.f2fs -f -y'
	refute_called mkfs.f2fs
}

@test "a mount that works on a later try is kept" {
	stub mount "echo x >> '$T/tries'; [ \$(wc -l < '$T/tries') -ge 3 ]"
	mount_data
	refute_called mkfs.f2fs
}

@test "only a partition that never mounts is formatted, and the event log says so" {
	stub mount "[ -f '$T/formatted' ]"
	stub mkfs.f2fs "touch '$T/formatted'"
	mount_data
	assert_equal "$(grep -c '^fsck.f2fs -f -y' "$CALLS")" 3
	assert_called 'shareframe-event data'
}

@test "a factory reset formats on purpose and reports no damage" {
	touch "$MNT/.factory-reset"
	mount_data
	assert_called mkfs.f2fs
	refute_called shareframe-event
}

@test "the question the repair tool asks despite -y is answered with no" {
	stub fsck.f2fs "read -r answer; echo \"\$answer\" >> '$T/answers'; [ \"\$answer\" = n ]"
	mount_data
	assert_equal "$(sort -u "$T/answers")" n
	refute_called mkfs.f2fs
}

@test "a repair that never ends is stopped, and what mounts is kept" {
	assert_exists /opt/busybox/bin/timeout   # the image has no other one
	export FSCK_LIMIT=1
	stub fsck.f2fs 'exec sleep 60'
	run -0 timeout 20 "$S6/mount-data"
	refute_called mkfs.f2fs
}
