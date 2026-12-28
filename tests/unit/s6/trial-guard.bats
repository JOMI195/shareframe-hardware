# A trial boot that never reaches the commit gate goes back to the committed slot on its own,
# without anything from /data: a partition that does not open must not strand the frame.
load ../../support/common

setup() {
	sf_setup
	export CMDLINE="$T/cmdline" BACKEND="$STUBS/backend" RUN_DIR="$T/run" DEADLINE=2 KMSG="$T/kmsg"
	mkdir -p "$RUN_DIR"
	stub reboot
	quiet_stub sleep 'exec /usr/bin/sleep 0.2'
	quiet_stub backend '[ "$1" = get-primary ] && echo A'
}

boot_from() { printf 'console=ttyS1,115200 rauc.slot=%s\n' "$1" > "$CMDLINE"; }

@test "a trial boot whose commit gate never starts is restarted" {
	boot_from B
	"$S6/trial-guard" 3>&-
	eventually 5 called 'reboot -f'
	grep -q trial-guard "$KMSG"
}

@test "once the commit gate runs, it decides alone" {
	boot_from B
	: > "$RUN_DIR/commit-gate"
	"$S6/trial-guard" 3>&-
	/usr/bin/sleep 2
	refute_called reboot
}

@test "a boot of the committed slot is never restarted" {
	boot_from A
	"$S6/trial-guard" 3>&-
	/usr/bin/sleep 2
	refute_called reboot
}

@test "boot settings that cannot be read restart nothing" {
	boot_from B
	quiet_stub backend 'exit 1'
	"$S6/trial-guard" 3>&-
	/usr/bin/sleep 2
	refute_called reboot
}
