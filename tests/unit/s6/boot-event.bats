# The boot record: clean or unclean, the count of unclean resets, the last reset's pstore.
load ../../support/common

setup() {
	sf_setup
	export DATA_DIR="$T/data" RUN_DIR="$T/run" PSTORE="$T/pstore" PROC="$T/proc" RELEASE="$T/release"
	export CMDLINE="$T/cmdline" PENDING_FILE="$T/pending"
	mkdir -p "$DATA_DIR" "$PSTORE" "$PROC"
	echo "pstore $PSTORE pstore rw 0 0" > "$PROC/mounts"
	echo VERSION=1.4.0 > "$RELEASE"
	echo 'rauc.slot=A' > "$CMDLINE"
	echo 5 > "$DATA_DIR/boot_count"
	stub shareframe-event
	stub mount
	quiet_stub dmesg ''
}

boot() { "$S6/boot-event"; }

@test "a clean shutdown before: a clean boot, the marker consumed" {
	: > "$DATA_DIR/clean-shutdown"
	boot
	assert_called 'shareframe-event boot version=1.4.0 slot=A boot_count=5 unclean=0'
	assert_file_not_exists "$DATA_DIR/clean-shutdown"
	assert_file_not_exists "$RUN_DIR/unclean-boot"
}

@test "no marker: unclean, counted, and the pstore of the reset kept" {
	echo 'Kernel panic - not syncing' > "$PSTORE/dmesg-ramoops-0"
	echo 'paint start' > "$PSTORE/pmsg-ramoops-0"
	boot
	assert_file_exists "$RUN_DIR/unclean-boot"
	assert_equal "$(cat "$DATA_DIR/unclean_resets")" 1
	assert_equal "$(cat "$DATA_DIR/last-reset/dmesg-ramoops-0")" 'Kernel panic - not syncing'
	assert_called 'shareframe-event boot version=1.4.0 slot=A boot_count=5 unclean=1 pstore=2'
	assert_file_not_exists "$PSTORE/dmesg-ramoops-0"
}

@test "the very first boot has no marker yet and is not unclean" {
	echo 1 > "$DATA_DIR/boot_count"
	boot
	assert_file_not_exists "$RUN_DIR/unclean-boot"
}

@test "a garbled counter starts over" {
	echo garbage > "$DATA_DIR/unclean_resets"
	boot
	assert_equal "$(cat "$DATA_DIR/unclean_resets")" 1
}

@test "an unclean boot is on the card before the next power cut can take it" {
	echo 2 > "$DATA_DIR/unclean_resets"
	sync_records "$DATA_DIR/unclean_resets"
	"$S6/boot-event" >/dev/null 2>&1
	synced 3
}

@test "the chip's reset status is recorded after a clean and an unclean stop" {
	quiet_stub dmesg 'echo "[    1.2] bcm2835-wdt bcm2835-wdt: reset status 0x00001020"'
	: > "$DATA_DIR/clean-shutdown"
	boot
	assert_called 'shareframe-event boot version=1.4.0 slot=A boot_count=5 unclean=0 reason=unknown rsts=0x00001020'
	boot
	assert_called 'shareframe-event boot version=1.4.0 slot=A boot_count=5 unclean=1 pstore=0 reason=watchdog rsts=0x00001020'
}

reason() { # the reason in the last boot event
	boot
	sed -n 's/^shareframe-event boot .* reason=\([a-z-]*\).*/\1/p' "$CALLS" | tail -n 1
}

@test "an orderly stop hands its reason to the next boot" {
	echo weekly > "$DATA_DIR/clean-shutdown"
	assert_equal "$(reason)" weekly
	: > "$DATA_DIR/clean-shutdown"
	assert_equal "$(reason)" unknown
}

@test "an unclean stop is a kernel crash, the watchdog or the power" {
	echo 'Kernel panic - not syncing' > "$PSTORE/dmesg-ramoops-0"
	assert_equal "$(reason)" kernel-crash
	quiet_stub dmesg 'echo "bcm2835-wdt bcm2835-wdt: reset status 0x00001020"'
	assert_equal "$(reason)" watchdog
	quiet_stub dmesg 'echo "bcm2835-wdt bcm2835-wdt: reset status 0x00001000"'
	echo log > "$PSTORE/console-ramoops-0"
	assert_equal "$(reason)" power-loss
}

@test "without the reset status a kept console tells a reset from lost power" {
	echo log > "$PSTORE/console-ramoops-0"
	assert_equal "$(reason)" watchdog
	assert_equal "$(reason)" power-loss
}

@test "the first boot says so" {
	echo 1 > "$DATA_DIR/boot_count"
	assert_equal "$(reason)" first-boot
}
