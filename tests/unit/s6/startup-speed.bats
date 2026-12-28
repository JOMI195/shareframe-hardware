# The CPU stays at its lowest speed until wifi and the apps have started, then always gets its full speed back.
load ../../support/common

setup() {
	sf_setup
	export CPUFREQ="$T/cpufreq" RUN_DIR="$T/run" TIMEOUT=3 SETTLE=1
	mkdir -p "$CPUFREQ" "$RUN_DIR"
	echo 700000 > "$CPUFREQ/cpuinfo_min_freq"
	echo 1000000 > "$CPUFREQ/cpuinfo_max_freq"
	echo 1000000 > "$CPUFREQ/scaling_max_freq"
}

speed() { [ "$(cat "$CPUFREQ/scaling_max_freq")" = "$1" ]; }

@test "slow while wifi is connecting, full speed once it has settled" {
	export TIMEOUT=60
	echo connecting > "$RUN_DIR/wifi-mode"
	"$S6/startup-speed" 3>&-
	speed 700000
	sleep 2
	speed 700000
	echo connected > "$RUN_DIR/wifi-mode"
	eventually 5 speed 1000000
}

@test "the hotspot counts as settled" {
	export TIMEOUT=60
	echo ap > "$RUN_DIR/wifi-mode"
	"$S6/startup-speed" 3>&-
	eventually 5 speed 1000000
}

@test "full speed after the timeout when wifi never settles" {
	"$S6/startup-speed" 3>&-
	speed 700000
	eventually 8 speed 1000000
}

@test "a kernel without cpufreq is left alone" {
	rm -r "$CPUFREQ"
	run "$S6/startup-speed"
	assert_success
	assert_file_not_exists "$CPUFREQ/scaling_max_freq"
}
