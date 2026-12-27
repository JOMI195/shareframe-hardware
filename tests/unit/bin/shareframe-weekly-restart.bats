# The weekly restart at night: named as such, and never into an update.
load ../../support/common

setup() {
	sf_setup
	export PROC="$T/proc" CMDLINE="$T/cmdline" PENDING_FILE="$T/pending" RUN_DIR="$T/run"
	mkdir -p "$PROC"
	echo '500000.00 1.00' > "$PROC/uptime"
	echo 'rauc.slot=A' > "$CMDLINE"
	stub reboot
	stub shareframe-event
	quiet_stub pidof 'exit 1'
}

@test "restarts and says why" {
	shareframe-weekly-restart
	assert_called reboot
	assert_equal "$(cat "$RUN_DIR/restart-reason")" weekly
}

@test "an update on trial or being installed puts it off, with an event" {
	echo A > "$PENDING_FILE"
	shareframe-weekly-restart
	assert_called 'shareframe-event restart weekly restart skipped: booted slot A is not confirmed yet'
	rm "$PENDING_FILE"
	quiet_stub pidof '[ "$1" = rauc ]'
	shareframe-weekly-restart
	assert_called 'shareframe-event restart weekly restart skipped: an update is being installed'
	refute_called reboot
}

@test "a board that started within the last day is left alone" {
	echo '86399.00 1.00' > "$PROC/uptime"
	shareframe-weekly-restart
	refute_called reboot
}

@test "cron runs it once a week at night, and nothing else restarts the board" {
	run grep -v '^#' "$OVERLAY/etc/cron/crontabs/root"
	assert_line '0 4 * * 0 shareframe-weekly-restart'
	refute_output --partial 'bin/reboot'
}
