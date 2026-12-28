# Gate before the display: the first refresh does not coincide with the wifi join, but never waits long for it.
load ../../support/common

setup() {
	sf_setup
	export RUN_DIR="$T/run" TIMEOUT=3
	mkdir -p "$RUN_DIR"
	stub sleep 'exit 0'
}

@test "joined or on the hotspot: through at once" {
	for mode in connected ap; do
		echo "$mode" > "$RUN_DIR/wifi-mode"
		"$S6/wait-wifi-settled"
	done
	refute_called sleep
}

@test "still connecting, or no wifi at all: through after the timeout" {
	"$S6/wait-wifi-settled"
	assert_equal "$(grep -c '^sleep' "$CALLS")" 3
	echo connecting > "$RUN_DIR/wifi-mode"
	"$S6/wait-wifi-settled"
	assert_equal "$(grep -c '^sleep' "$CALLS")" 6
}
