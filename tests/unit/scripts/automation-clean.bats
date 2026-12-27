# ./automation.sh clean: stored builds and signed releases survive every mode.
load ../../support/common

setup() {
	host_setup
	cp "$SRC/automation.sh" "$T/"
	mkdir -p "$T/artifacts/builds/fleet-1.0.0/releases" "$T/build/buildroot/output/build" "$T/build/toolchain"
	echo signed > "$T/artifacts/builds/fleet-1.0.0/releases/fleet.raucb"
	stub make
	cd "$T" || return 1
}

@test "no clean mode touches the stored builds" {
	for mode in --linux --buildroot --toolchain ''; do
		mkdir -p build/buildroot
		run ./automation.sh clean $mode
		assert_success
		assert_file_exists "$T/artifacts/builds/fleet-1.0.0/releases/fleet.raucb"
	done
}

@test "clean --linux keeps the rest of the Buildroot output" {
	run ./automation.sh clean --linux
	assert_success
	assert_called 'make -C build/buildroot linux-dirclean'
	assert_dir_exists "$T/build/buildroot/output/build"
}
